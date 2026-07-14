import '../api/api_client.dart';
import '../api/endpoints/lcd_devices_api.dart';
import '../models/device/app_mode.dart';
import '../models/device/lcd_device.dart';
import '../services/app_mode_service.dart';
import '../services/auth_session_service.dart';
import '../services/menu_sync_service.dart';
import '../services/sync_manager.dart';
import '../utils/reference_key.dart';
import '../widgets/dbHelper.dart';

/// LCD device CRUD: local SQLite always; cloud API when Primary + owner JWT.
class LcdDevicesService {
  LcdDevicesService._();

  static final LcdDevicesService instance = LcdDevicesService._();

  final DbHelper _db = DbHelper();
  final LcdDevicesApi _api = LcdDevicesApi(ApiClient.instance);
  final MenuSyncService _menu = MenuSyncService.instance;

  bool get canUseCloud {
    if (!SyncManager.instance.canSync) return false;
    if (AppModeService.instance.appMode != AppMode.primary) return false;
    return AuthSessionService.instance.activeKind != AuthTokenKind.device;
  }

  Future<List<LcdDevice>> listDevices() async {
    if (canUseCloud) {
      try {
        final shopId = AuthSessionService.instance.shopId!;
        final remoteJson = await _apiListRaw(shopId);
        await _syncRemoteToLocal(remoteJson);
        return _db.getLcdDevices();
      } catch (_) {
        // Fall back to local cache when offline.
      }
    }
    return _db.getLcdDevices();
  }

  Future<List<Map<String, dynamic>>> _apiListRaw(String shopId) async {
    return ApiClient.instance.requestData(
      () => ApiClient.instance.getJson('shops/$shopId/lcd-devices'),
      (json) {
        final items = json['items'] ?? json;
        if (items is! List) return <Map<String, dynamic>>[];
        return items.whereType<Map<String, dynamic>>().toList();
      },
    );
  }

  /// Resolves the server LCD config row id from the slot reference key.
  /// Used by paired Display tablets when POST /devices/pair omits lcdDeviceId.
  Future<String?> resolveServerIdByReferenceKey({
    required String shopId,
    required String referenceKey,
  }) async {
    if (shopId.isEmpty || referenceKey.trim().isEmpty) return null;

    try {
      await AuthSessionService.instance.useDeviceTokenForRequests();
      final devices = await _api.list(shopId);
      final target = referenceKey.trim().toUpperCase();
      for (final device in devices) {
        if (device.referenceKey.trim().toUpperCase() == target &&
            device.deviceId.isNotEmpty) {
          return device.deviceId;
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<LcdDevice> createDevice(LcdDevice draft) async {
    if (canUseCloud) {
      final shopId = AuthSessionService.instance.shopId!;
      final categoryServerIds =
          await _serverCategoryIds(draft.showCategoryIds);
      final created = await _api.create(
        shopId: shopId,
        device: draft,
        showCategoryServerIds: categoryServerIds,
      );
      final local = await _mapApiDeviceToLocal(created, categoryServerIds);
      final localId = await _db.insertLcdDevice(local);
      return local.copyWith(localId: localId);
    }

    final referenceKey = await ReferenceKeyGenerator.generateLcdKey(_db);
    final device = draft.copyWith(
      deviceId: draft.deviceId.isNotEmpty
          ? draft.deviceId
          : AppModeService.generateUuidV4(),
      referenceKey: referenceKey,
    );
    final localId = await _db.insertLcdDevice(device);
    return device.copyWith(localId: localId);
  }

  Future<LcdDevice> updateDevice(LcdDevice device) async {
    if (canUseCloud) {
      final shopId = AuthSessionService.instance.shopId!;
      final categoryServerIds =
          await _serverCategoryIds(device.showCategoryIds);
      final updated = await _api.update(
        shopId: shopId,
        device: device,
        showCategoryServerIds: categoryServerIds,
      );
      final local = await _mapApiDeviceToLocal(updated, categoryServerIds)
          .then((d) => d.copyWith(
                localId: device.localId,
                pairedAtMs: device.pairedAtMs,
                lastActiveAtMs: device.lastActiveAtMs,
                createdAtMs: device.createdAtMs,
              ));
      await _db.updateLcdDevice(local);
      return local;
    }

    await _db.updateLcdDevice(device);
    return device;
  }

  Future<void> deactivateDevice(LcdDevice device) async {
    if (canUseCloud && device.deviceId.isNotEmpty) {
      final shopId = AuthSessionService.instance.shopId!;
      await _api.deactivate(
        shopId: shopId,
        deviceId: device.deviceId,
      );
    }
    if (device.localId != null) {
      await _db.deleteLcdDevice(device.localId!);
    }
  }

  Future<List<String>> _serverCategoryIds(List<int> localIds) async {
    final serverIds = <String>[];
    for (final localId in localIds) {
      final serverId = await _menu.serverIdForCategory(localId);
      if (serverId != null && serverId.isNotEmpty) {
        serverIds.add(serverId);
      }
    }
    return serverIds;
  }

  Future<LcdDevice> _mapApiDeviceToLocal(
    LcdDevice device,
    List<String> categoryServerIds,
  ) async {
    if (categoryServerIds.isEmpty) return device;
    final mapping = await _db.getCategoryLocalIdsByServerIds();
    final localIds = categoryServerIds
        .map((id) => mapping[id])
        .whereType<int>()
        .toList();
    return device.copyWith(showCategoryIds: localIds);
  }

  Future<void> _syncRemoteToLocal(List<Map<String, dynamic>> remote) async {
    final local = await _db.getLcdDevices();
    final localByDeviceId = {for (final item in local) item.deviceId: item};
    final remoteIds = <String>{};
    final mapping = await _db.getCategoryLocalIdsByServerIds();

    for (final json in remote) {
      final deviceId = json['deviceId']?.toString() ?? '';
      if (deviceId.isEmpty) continue;
      remoteIds.add(deviceId);

      final rawCategories = json['showCategoryIds'];
      final serverCategoryIds = rawCategories is List
          ? rawCategories.map((e) => e.toString()).toList()
          : <String>[];
      final localCategoryIds = serverCategoryIds
          .map((id) => mapping[id])
          .whereType<int>()
          .toList();

      final parsed = LcdDevice.fromApiJson(json)
          .copyWith(showCategoryIds: localCategoryIds);
      final existing = localByDeviceId[deviceId];
      final merged = parsed.copyWith(
        localId: existing?.localId,
        pairedAtMs: existing?.pairedAtMs,
        lastActiveAtMs: existing?.lastActiveAtMs,
        createdAtMs: existing?.createdAtMs,
      );

      if (existing?.localId != null) {
        await _db.updateLcdDevice(merged);
      } else {
        await _db.insertLcdDevice(merged);
      }
    }

    for (final item in local) {
      if (item.deviceId.isNotEmpty && !remoteIds.contains(item.deviceId)) {
        if (item.localId != null) {
          await _db.deleteLcdDevice(item.localId!);
        }
      }
    }
  }
}
