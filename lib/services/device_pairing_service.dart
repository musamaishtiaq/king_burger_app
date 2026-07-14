import '../api/api_client.dart';
import '../api/endpoints/devices_api.dart';
import '../models/auth/auth_models.dart';
import '../models/device/lcd_device.dart';
import '../utils/jwt_claims.dart';
import '../widgets/dbHelper.dart';
import 'app_mode_service.dart';
import 'app_subscription_service.dart';
import 'auth_session_service.dart';
import 'lcd_devices_service.dart';

/// Cloud pair/unpair via POST /devices/pair and /devices/unpair.
class DevicePairingService {
  DevicePairingService._();

  static final DevicePairingService instance = DevicePairingService._();

  final DevicesApi _devicesApi = DevicesApi(ApiClient.instance);
  final DbHelper _db = DbHelper();

  Future<DevicePairSession> pair({
    required String referenceKey,
    required String deviceType,
  }) async {
    final session = await _devicesApi.pair(
      referenceKey: referenceKey,
      deviceType: deviceType,
    );
    await _applyDeviceSession(session);
    return session;
  }

  Future<void> unpairDevice() async {
    if (AuthSessionService.instance.hasDeviceSession) {
      final refresh = AuthSessionService.instance.refreshToken;
      await AuthSessionService.instance.useDeviceTokenForRequests();
      if (refresh != null && refresh.isNotEmpty) {
        try {
          await _devicesApi.unpair(refreshToken: refresh);
        } catch (_) {
          // Local cleanup still runs if server unreachable.
        }
      }
      await AuthSessionService.instance.clearDeviceSession();
    }
  }

  Future<void> _applyDeviceSession(DevicePairSession session) async {
    await AuthSessionService.instance.saveDeviceSession(session);
    await AppSubscriptionService.instance.applyFromDevicePair(
      shopName: session.shopName ?? 'Shop',
    );
    await AppModeService.instance.setShopCredentials(
      accessToken: session.deviceToken,
      shopId: session.shopId,
    );
  }

  Future<LcdDevice> upsertLcdFromPair({
    required String referenceKey,
    required DevicePairSession session,
  }) async {
    final key = referenceKey.trim().toUpperCase();
    final existing = await _db.getLcdDeviceByReferenceKey(key);
    final config = session.lcdConfig ?? {};
    var serverId = session.linkedLcdConfigId ??
        JwtClaims.lcdDeviceId(session.deviceToken) ??
        existing?.deviceId ??
        '';

    final registrationId = session.deviceId ??
        JwtClaims.pairedRegistrationDeviceId(session.deviceToken);
    if (serverId.isNotEmpty &&
        registrationId != null &&
        registrationId.isNotEmpty &&
        serverId == registrationId) {
      serverId = '';
    }

    if (serverId.isEmpty && session.shopId.isNotEmpty) {
      serverId = await LcdDevicesService.instance.resolveServerIdByReferenceKey(
            shopId: session.shopId,
            referenceKey: key,
          ) ??
          '';
    }

    final categoryIds = _parseLocalCategoryIds(config['showCategoryIds']);

    var device = LcdDevice(
      localId: existing?.localId,
      deviceId: serverId,
      deviceName: config['deviceName']?.toString() ??
          existing?.deviceName ??
          'Kitchen LCD',
      referenceKey: key,
      refreshIntervalSeconds:
          (config['refreshIntervalSeconds'] as num?)?.toInt() ??
          existing?.refreshIntervalSeconds ??
          10,
      processingDurationSeconds:
          (config['processingDurationSeconds'] as num?)?.toInt() ??
          existing?.processingDurationSeconds ??
          300,
      maxConcurrentProcessingOrders:
          (config['maxConcurrentProcessingOrders'] as num?)?.toInt() ??
          existing?.maxConcurrentProcessingOrders ??
          3,
      showCategoryIds: categoryIds.isNotEmpty
          ? categoryIds
          : (existing?.showCategoryIds ?? []),
      showItemAggregate: config['showItemAggregate'] is bool
          ? config['showItemAggregate'] as bool
          : (existing?.showItemAggregate ?? true),
      showReadyColumn: config['showReadyColumn'] is bool
          ? config['showReadyColumn'] as bool
          : (existing?.showReadyColumn ?? false),
      isActive: true,
      pairedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    if (existing?.localId != null) {
      await _db.updateLcdDevice(device);
    } else {
      final localId = await _db.insertLcdDevice(device);
      device = device.copyWith(localId: localId);
    }

    await AppModeService.instance.setPairedLcd(
      localId: device.localId!,
      serverDeviceId: serverId,
    );
    return device;
  }

  List<int> _parseLocalCategoryIds(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .map((value) => int.tryParse(value.toString()))
        .whereType<int>()
        .toList();
  }
}
