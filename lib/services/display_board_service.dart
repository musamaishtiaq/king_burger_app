import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/endpoints/display_api.dart';
import '../api/endpoints/orders_api.dart';
import '../models/device/lcd_device.dart';
import '../models/device/app_mode.dart';
import '../models/display/display_board_dto.dart';
import '../models/display/display_board_snapshot.dart';
import '../models/order.dart';
import '../models/order/order_list_dto.dart';
import '../models/order/order_status.dart';
import '../models/orderItem.dart';
import '../models/product.dart';
import '../services/order_lifecycle_service.dart';
import '../services/app_subscription_service.dart';
import '../services/device_pairing_service.dart';
import '../services/display_board_mapper.dart';
import '../services/sync_manager.dart';
import '../utils/device_pairing_payload.dart';
import '../utils/jwt_claims.dart';
import '../utils/reference_key.dart';
import '../widgets/dbHelper.dart';
import 'app_mode_service.dart';
import 'auth_session_service.dart';
import 'lcd_devices_service.dart';

class DisplayBoardService {
  DisplayBoardService._();

  static final DisplayBoardService instance = DisplayBoardService._();

  final DbHelper _db = DbHelper();
  final DisplayApi _displayApi = DisplayApi(ApiClient.instance);
  final OrdersApi _ordersApi = OrdersApi(ApiClient.instance);

  String? _lastCloudLoadError;
  String? _lastCloudLoadWarning;
  String? get lastCloudLoadError => _lastCloudLoadError;
  String? get lastCloudLoadWarning => _lastCloudLoadWarning;

  bool get _usesCloudBoard =>
      AppSubscriptionService.instance.useCloudPairing &&
      AuthSessionService.instance.hasDeviceSession &&
      AppModeService.instance.appMode == AppMode.display;

  bool get canUseCloudBoard => _usesCloudBoard || SyncManager.instance.canSync;

  Future<DisplayBoardSnapshot?> loadForPairedDisplay() async {
    final lcdId = AppModeService.instance.config?.pairedLcdLocalId;
    if (lcdId == null) return null;
    return loadForLcd(lcdId);
  }

  Future<DisplayBoardSnapshot?> loadForLcd(int lcdLocalId) async {
    final lcd = await _db.getLcdDevice(lcdLocalId);
    if (lcd == null || !lcd.isActive) return null;

    await _db.touchLcdDeviceActivity(lcdLocalId);

    if (_usesCloudBoard) {
      final cloud = await _tryLoadFromApi(lcd);
      if (cloud != null) return cloud;
      return DisplayBoardSnapshot(
        config: lcd,
        queue: const [],
        processing: const [],
        ready: const [],
        itemAggregates: const [],
      );
    }

    if (canUseCloudBoard) {
      final cloud = await _tryLoadFromApi(lcd);
      if (cloud != null) return cloud;
    }

    return _loadFromLocal(lcd);
  }

  Future<DisplayBoardSnapshot?> _tryLoadFromApi(LcdDevice lcd) async {
    final shopId = AuthSessionService.instance.shopId;
    if (shopId == null || shopId.isEmpty || lcd.localId == null) {
      _lastCloudLoadError = 'Missing shop id for cloud board.';
      return null;
    }

    await AuthSessionService.instance.useDeviceTokenForRequests();

    await _repairWrongStoredLcdId(lcd);

    ApiException? lastApiError;

    try {
      final dto = await _displayApi.getDisplayBoardForPairedDevice(shopId: shopId);
      return await _snapshotFromBoardDto(dto, lcd);
    } on ApiException catch (e) {
      lastApiError = e;
    } catch (_) {}

    final candidates = await _lcdDeviceIdCandidates(lcd, shopId: shopId);
    for (final lcdDeviceId in candidates) {
      try {
        final dto = await _displayApi.getDisplayBoard(
          shopId: shopId,
          lcdDeviceId: lcdDeviceId,
        );
        await _persistResolvedLcdServerId(lcd, lcdDeviceId);
        return await _snapshotFromBoardDto(dto, lcd);
      } on ApiException catch (e) {
        lastApiError = e;
        if (e.isNotFound && candidates.length > 1) continue;
      } catch (_) {}
    }

    if (lcd.referenceKey.isNotEmpty) {
      try {
        final dto = await _displayApi.getDisplayBoardByReferenceKey(
          shopId: shopId,
          referenceKey: lcd.referenceKey,
        );
        return await _snapshotFromBoardDto(dto, lcd);
      } on ApiException catch (e) {
        lastApiError = e;
      } catch (_) {}
    }

    final fromOrders = await _tryLoadFromOrdersApi(lcd, shopId: shopId);
    if (fromOrders != null) {
      _lastCloudLoadError = null;
      _lastCloudLoadWarning = lastApiError?.message.isNotEmpty == true
          ? 'Showing orders from the orders API. Kitchen board API is unavailable (${lastApiError!.message}).'
          : null;
      return fromOrders;
    }

    _lastCloudLoadWarning = null;
    _lastCloudLoadError = lastApiError?.message.isNotEmpty == true
        ? lastApiError!.message
        : 'Could not load order board from the server.';
    return null;
  }

  Future<DisplayBoardSnapshot> _snapshotFromBoardDto(
    DisplayBoardDto dto,
    LcdDevice lcd,
  ) async {
    final mergedConfig = DisplayBoardMapper.toSnapshot(
      dto: dto,
      baseConfig: lcd,
    ).config;
    await _db.updateLcdDevice(mergedConfig);
    _lastCloudLoadError = null;
    _lastCloudLoadWarning = null;
    return DisplayBoardMapper.toSnapshot(
      dto: dto,
      baseConfig: mergedConfig,
    );
  }

  Future<DisplayBoardSnapshot?> _tryLoadFromOrdersApi(
    LcdDevice lcd, {
    required String shopId,
  }) async {
    ApiException? firstError;
    try {
      final queued = await _fetchOrdersForStatus(
        shopId: shopId,
        status: OrderStatus.queued.dbValue,
        onError: (e) => firstError ??= e,
      );
      final processing = await _fetchOrdersForStatus(
        shopId: shopId,
        status: OrderStatus.processing.dbValue,
        onError: (e) => firstError ??= e,
      );
      final ready = lcd.showReadyColumn
          ? await _fetchOrdersForStatus(
              shopId: shopId,
              status: OrderStatus.ready.dbValue,
              onError: (e) => firstError ??= e,
            )
          : const <ApiOrderSummaryDto>[];

      if (firstError != null &&
          queued.isEmpty &&
          processing.isEmpty &&
          ready.isEmpty) {
        return null;
      }

      final queue = _mapApiOrders(queued);
      final processingOrders = _mapApiOrders(processing)
          .take(lcd.maxConcurrentProcessingOrders)
          .toList();
      final readyOrders = _mapApiOrders(ready);
      final aggregates = lcd.showItemAggregate
          ? _aggregatesFromProcessing(processing)
          : const <DisplayItemAggregate>[];

      return DisplayBoardSnapshot(
        config: lcd,
        queue: queue,
        processing: processingOrders,
        ready: readyOrders,
        itemAggregates: aggregates,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<ApiOrderSummaryDto>> _fetchOrdersForStatus({
    required String shopId,
    required String status,
    required void Function(ApiException error) onError,
  }) async {
    try {
      return await _ordersApi.listOrders(
        shopId: shopId,
        status: status,
        pageSize: 200,
      );
    } on ApiException catch (e) {
      onError(e);
      return const [];
    }
  }

  List<Order> _mapApiOrders(List<ApiOrderSummaryDto> items) {
    return items
        .where((item) => item.orderNumber.isNotEmpty)
        .map(
          (item) => Order(
            orderNumber: item.orderNumber,
            customerDetails: item.displayCustomer,
            dateTime: item.createdAtMs != null
                ? Order.formatStoredDateTime(
                    DateTime.fromMillisecondsSinceEpoch(item.createdAtMs!),
                  )
                : '',
            dateTimeEpoch: item.createdAtMs ?? 0,
            totalPrice: item.totalAmount ?? 0,
            status: item.status,
            processingStartedAtMs: item.processingStartedAtMs,
            processingEndsAtMs: item.processingEndsAtMs ??
                (item.secondsRemaining != null
                    ? DateTime.now().millisecondsSinceEpoch +
                        (item.secondsRemaining! * 1000)
                    : null),
            serverId: item.serverId.isEmpty ? null : item.serverId,
          ),
        )
        .toList();
  }

  List<DisplayItemAggregate> _aggregatesFromProcessing(
    List<ApiOrderSummaryDto> processing,
  ) {
    final totals = <String, int>{};
    for (final order in processing) {
      for (final line in order.items) {
        if (line.quantity <= 0) continue;
        final label = line.productName.trim().isNotEmpty
            ? line.productName.trim()
            : '(item)';
        totals[label] = (totals[label] ?? 0) + line.quantity;
      }
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries
        .map(
          (entry) => DisplayItemAggregate(
            label: entry.key,
            quantity: entry.value,
          ),
        )
        .toList();
  }

  Future<List<String>> _lcdDeviceIdCandidates(
    LcdDevice lcd, {
    required String shopId,
  }) async {
    final seen = <String>{};
    final candidates = <String>{};

    void add(String? value) {
      if (value == null || value.isEmpty || !seen.add(value)) return;
      candidates.add(value);
    }

    final token = AuthSessionService.instance.bearerToken;
    final registrationId = token == null
        ? null
        : JwtClaims.pairedRegistrationDeviceId(token);

    add(token == null ? null : JwtClaims.lcdDeviceId(token));

    if (lcd.referenceKey.isNotEmpty) {
      final resolved = await LcdDevicesService.instance
          .resolveServerIdByReferenceKey(
        shopId: shopId,
        referenceKey: lcd.referenceKey,
      );
      add(resolved);
    }

    add(AppModeService.instance.pairedLcdServerDeviceId);
    add(lcd.deviceId);

    return candidates.where((id) {
      if (registrationId == null || registrationId.isEmpty) return true;
      return id != registrationId;
    }).toList();
  }

  Future<void> _repairWrongStoredLcdId(LcdDevice lcd) async {
    if (lcd.localId == null) return;

    final token = AuthSessionService.instance.bearerToken;
    if (token == null || token.isEmpty) return;

    final registrationId = JwtClaims.pairedRegistrationDeviceId(token);
    if (registrationId == null || registrationId.isEmpty) return;

    final storedIds = <String>{
      lcd.deviceId,
      AppModeService.instance.pairedLcdServerDeviceId ?? '',
    }..removeWhere((id) => id.isEmpty);

    final looksWrong = storedIds.contains(registrationId);
    if (!looksWrong) return;

    final jwtLcdId = JwtClaims.lcdDeviceId(token);
    if (jwtLcdId != null && jwtLcdId.isNotEmpty) {
      await _persistResolvedLcdServerId(lcd, jwtLcdId);
      return;
    }

    if (lcd.deviceId == registrationId) {
      await _db.updateLcdDevice(lcd.copyWith(deviceId: ''));
    }
    if (AppModeService.instance.pairedLcdServerDeviceId == registrationId) {
      await AppModeService.instance.setPairedLcd(
        localId: lcd.localId!,
        serverDeviceId: '',
      );
    }
  }

  Future<void> _persistResolvedLcdServerId(LcdDevice lcd, String lcdDeviceId) async {
    if (lcd.localId == null) return;

    if (lcd.deviceId != lcdDeviceId) {
      await _db.updateLcdDevice(lcd.copyWith(deviceId: lcdDeviceId));
    }
    if (AppModeService.instance.pairedLcdServerDeviceId != lcdDeviceId) {
      await AppModeService.instance.setPairedLcd(
        localId: lcd.localId!,
        serverDeviceId: lcdDeviceId,
      );
    }
  }

  Future<DisplayBoardSnapshot?> _loadFromLocal(LcdDevice lcd) async {
    if (lcd.localId == null) return null;

    await OrderLifecycleService.instance.tick();

    final products = await _db.getProducts();
    final productById = <int, Product>{
      for (final product in products)
        if (product.id != null) product.id!: product,
    };

    final queue = await _loadFilteredOrders(
      lcd: lcd,
      statuses: [OrderStatus.queued],
      productById: productById,
      oldestFirst: true,
    );
    final processing = await _loadFilteredOrders(
      lcd: lcd,
      statuses: [OrderStatus.processing],
      productById: productById,
      oldestFirst: true,
    );
    final ready = lcd.showReadyColumn
        ? await _loadFilteredOrders(
            lcd: lcd,
            statuses: [OrderStatus.ready],
            productById: productById,
            oldestFirst: true,
          )
        : <Order>[];

    final aggregates = lcd.showItemAggregate
        ? await _buildItemAggregates(processing, productById)
        : <DisplayItemAggregate>[];

    return DisplayBoardSnapshot(
      config: lcd,
      queue: queue,
      processing: processing,
      ready: ready,
      itemAggregates: aggregates,
    );
  }

  Future<List<Order>> _loadFilteredOrders({
    required LcdDevice lcd,
    required List<OrderStatus> statuses,
    required Map<int, Product> productById,
    required bool oldestFirst,
  }) async {
    final orders = await _db.getShiftOrdersByStatuses(
      statuses,
      oldestFirst: oldestFirst,
    );

    final filtered = <Order>[];
    for (final order in orders) {
      if (await _orderMatchesLcdFilter(
        order: order,
        lcd: lcd,
        productById: productById,
      )) {
        filtered.add(order);
      }
    }

    if (statuses.contains(OrderStatus.processing)) {
      return filtered.take(lcd.maxConcurrentProcessingOrders).toList();
    }
    return filtered;
  }

  Future<bool> _orderMatchesLcdFilter({
    required Order order,
    required LcdDevice lcd,
    required Map<int, Product> productById,
  }) async {
    if (lcd.showCategoryIds.isEmpty) return true;

    final items = await _db.getOrderItems(order.id!);
    for (final item in items) {
      final categoryId = productById[item.productId]?.categoryId;
      if (categoryId != null && lcd.showCategoryIds.contains(categoryId)) {
        return true;
      }
    }
    return false;
  }

  Future<List<DisplayItemAggregate>> _buildItemAggregates(
    List<Order> processingOrders,
    Map<int, Product> productById,
  ) async {
    final totals = <String, int>{};

    for (final order in processingOrders) {
      final items = await _db.getOrderItems(order.id!);
      for (final item in items) {
        final label = _itemLabel(item, productById);
        totals[label] = (totals[label] ?? 0) + item.quantity;
      }
    }

    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return entries
        .map((entry) => DisplayItemAggregate(
              label: entry.key,
              quantity: entry.value,
            ))
        .toList();
  }

  String _itemLabel(OrderItem item, Map<int, Product> productById) {
    final snapshot = item.productName.trim();
    if (snapshot.isNotEmpty) return snapshot;
    return productById[item.productId]?.name ?? '(removed item)';
  }
}

class LcdPairingService {
  LcdPairingService._();

  static final LcdPairingService instance = LcdPairingService._();

  final DbHelper _db = DbHelper();

  Future<String> generateUniqueReferenceKey() async {
    return ReferenceKeyGenerator.generateLcdKey(_db);
  }

  Future<LcdDevice?> pairDisplayByReferenceKey(String rawKey) async {
    final key = DevicePairingPayload.extractReferenceKey(rawKey);
    if (key == null || key.isEmpty) return null;

    if (AppSubscriptionService.instance.useCloudPairing) {
      return _pairDisplayViaApi(key);
    }
    return _pairDisplayLocally(key);
  }

  Future<LcdDevice?> _pairDisplayViaApi(String key) async {
    try {
      final session = await DevicePairingService.instance.pair(
        referenceKey: key,
        deviceType: 'display',
      );
      return DevicePairingService.instance.upsertLcdFromPair(
        referenceKey: key,
        session: session,
      );
    } on ApiException catch (e) {
      if (e.blocksCloudSync) {
        await AppSubscriptionService.instance.applySubscriptionBlock(e);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<LcdDevice?> _pairDisplayLocally(String key) async {
    final device = await _db.getLcdDeviceByReferenceKey(key);
    if (device == null || !device.isActive || device.localId == null) {
      return null;
    }

    await AppModeService.instance.setPairedLcd(
      localId: device.localId!,
      serverDeviceId: device.deviceId,
    );
    await _db.updateLcdDevice(
      device.copyWith(pairedAtMs: DateTime.now().millisecondsSinceEpoch),
    );
    return device;
  }

  Future<void> unpairDisplay() async {
    if (AppSubscriptionService.instance.useCloudPairing) {
      await DevicePairingService.instance.unpairDevice();
    }
    await AppModeService.instance.clearPairedLcd();
  }

  bool get isDisplayPaired =>
      AppModeService.instance.config?.pairedLcdLocalId != null;
}
