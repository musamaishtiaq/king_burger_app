import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/api_exception.dart';
import '../api/api_client.dart';
import '../api/endpoints/orders_api.dart';
import '../models/device/app_mode.dart';
import '../models/order.dart';
import '../models/order/order_status.dart';
import '../models/orderItem.dart';
import '../models/sync/order_sync_payload.dart';
import '../models/sync/sync_queue_item.dart';
import '../models/sync/sync_status.dart';
import '../widgets/dbHelper.dart';
import 'app_mode_service.dart';
import 'app_subscription_service.dart';
import 'auth_session_service.dart';
import 'menu_sync_service.dart';
import 'paired_device_session_service.dart';

enum OrderSyncOutcome { synced, pending, failed, skipped }

class OrderSyncResult {
  const OrderSyncResult({
    required this.outcome,
    this.errorCode,
    this.message,
  });

  final OrderSyncOutcome outcome;
  final String? errorCode;
  final String? message;

  String get userMessage {
    if (errorCode == 'ORDER_NUMBER_DUPLICATE') {
      return 'Order saved locally. This order number already exists on the server for this shift.';
    }
    if (message != null && message!.isNotEmpty) return message!;
    switch (outcome) {
      case OrderSyncOutcome.failed:
        return 'Order saved locally but cloud sync failed.';
      case OrderSyncOutcome.pending:
        return 'Order saved locally. It will sync when you are back online.';
      default:
        return '';
    }
  }
}

/// Offline outbox: enqueue local changes and flush to API when online.
class SyncManager extends ChangeNotifier {
  SyncManager._();

  static final SyncManager instance = SyncManager._();

  static const _batchSize = 10;
  static const _flushInterval = Duration(seconds: 30);

  final DbHelper _db = DbHelper();
  final OrdersApi _ordersApi = OrdersApi(ApiClient.instance);

  Timer? _timer;
  bool _flushing = false;
  int _pendingCount = 0;
  String? _lastError;

  bool get isFlushing => _flushing;
  int get pendingCount => _pendingCount;
  String? get lastError => _lastError;

  bool get canSync {
    if (!AuthSessionService.instance.isAuthenticated) return false;
    final shopId = AuthSessionService.instance.shopId;
    if (shopId == null || shopId.isEmpty) return false;

    if (hasPairedDeviceCloudSession(
      appMode: AppModeService.instance.appMode,
      hasDeviceSession: AuthSessionService.instance.hasDeviceSession,
      activeTokenKind: AuthSessionService.instance.activeKind,
    )) {
      return true;
    }

    return AppSubscriptionService.instance.canUseCloudSync;
  }

  void start() {
    if (!canSync) return;
    _timer ??= Timer.periodic(_flushInterval, (_) => flushPending());
    unawaited(refreshPendingCount());
    unawaited(flushPending());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refreshPendingCount() async {
    final items = await _db.getPendingSyncQueueItems(limit: 1000);
    _pendingCount = items.length;
    notifyListeners();
  }

  /// Enqueue a locally saved order for cloud create sync.
  Future<void> enqueueOrderCreate(int orderLocalId) async {
    if (!canSync) return;

    final order = await _db.getOrder(orderLocalId);
    if (order == null) return;

    if (order.syncStatus == EntitySyncStatus.synced &&
        order.serverId != null &&
        order.serverId!.isNotEmpty) {
      return;
    }

    if (await _db.hasPendingOrderSyncQueue(orderLocalId)) return;

    var clientRequestId = order.clientRequestId;
    if (clientRequestId == null || clientRequestId.isEmpty) {
      clientRequestId = AppModeService.generateUuidV4();
      await _db.updateOrderSyncState(
        orderId: orderLocalId,
        clientRequestId: clientRequestId,
        syncStatus: EntitySyncStatus.pending,
      );
    }

    final items = await _db.getOrderItems(orderLocalId);
    String? secondaryAccountId;
    if (AppModeService.instance.appMode == AppMode.secondary) {
      secondaryAccountId = AppModeService.instance.pairedSecondaryAccountId;
      if (secondaryAccountId == null) {
        final localId = AppModeService.instance.pairedSecondaryLocalId;
        if (localId != null) {
          final account = await _db.getSecondaryAccount(localId);
          secondaryAccountId = account?.accountId;
        }
      }
    }

    final payload = await _buildOrderPayload(
      order: order,
      items: items,
      clientRequestId: clientRequestId,
      secondaryAccountId: secondaryAccountId,
    );

    await _db.enqueueSyncQueueItem(
      SyncQueueItem(
        entityType: SyncEntityType.order,
        entityLocalId: orderLocalId,
        operation: SyncOperation.create,
        payload: payload.toJson(),
        priority: 10,
      ),
    );

    await _db.updateOrderSyncState(
      orderId: orderLocalId,
      syncStatus: EntitySyncStatus.pending,
    );

    await refreshPendingCount();
    unawaited(flushPending());
  }

  /// Enqueue + immediate flush after a new local order save.
  Future<OrderSyncResult> syncNewOrder(int orderLocalId) async {
    if (!canSync) {
      return const OrderSyncResult(outcome: OrderSyncOutcome.skipped);
    }

    await enqueueOrderCreate(orderLocalId);
    await flushPending();

    final order = await _db.getOrder(orderLocalId);
    if (order == null) {
      return const OrderSyncResult(
        outcome: OrderSyncOutcome.failed,
        message: 'Order not found after save.',
      );
    }

    if (order.syncStatus == EntitySyncStatus.synced) {
      return const OrderSyncResult(outcome: OrderSyncOutcome.synced);
    }

    if (order.syncStatus == EntitySyncStatus.failed) {
      final queueError = await _db.getLatestSyncQueueErrorForOrder(orderLocalId);
      return OrderSyncResult(
        outcome: OrderSyncOutcome.failed,
        errorCode: _extractErrorCode(queueError ?? _lastError),
        message: queueError ?? _lastError,
      );
    }

    return const OrderSyncResult(outcome: OrderSyncOutcome.pending);
  }

  String? _extractErrorCode(String? raw) {
    if (raw == null) return null;
    if (raw.contains('ORDER_NUMBER_DUPLICATE')) return 'ORDER_NUMBER_DUPLICATE';
    return null;
  }

  Future<OrderSyncPayload> _buildOrderPayload({
    required Order order,
    required List<OrderItem> items,
    required String clientRequestId,
    String? secondaryAccountId,
  }) async {
    final menu = MenuSyncService.instance;
    final syncItems = <OrderSyncItemPayload>[];
    for (final item in items) {
      final serverProductId =
          await menu.serverIdForProduct(item.productId) ??
              item.productId.toString();
      syncItems.add(
        OrderSyncItemPayload(
          productId: serverProductId,
          productName: item.productName,
          quantity: item.quantity,
          unitPrice: item.price,
          totalPrice: item.quantity * item.price,
        ),
      );
    }

    final mode = AppModeService.instance.appMode;
    final createdBy =
        mode == AppMode.secondary ? 'secondary' : 'primary';
    final epoch = order.dateTimeEpoch ??
        Order.parseStoredDateTime(order.dateTime)?.millisecondsSinceEpoch;
    final createdAt = epoch != null
        ? DateTime.fromMillisecondsSinceEpoch(epoch).toUtc().toIso8601String()
        : DateTime.now().toUtc().toIso8601String();

    return OrderSyncPayload(
      clientRequestId: clientRequestId,
      orderNumber: order.orderNumber,
      orderType: order.isCashOnDelivery ? 'delivery' : 'dine-in',
      customerName: order.customerDetails,
      customerDetails: order.customerDetails,
      createdBy: createdBy,
      secondaryAccountId: secondaryAccountId,
      deviceId: AppModeService.instance.deviceUuid,
      items: syncItems,
      totalAmount: order.totalPrice,
      createdAtUtc: createdAt,
    );
  }

  Future<void> flushPending() async {
    if (!canSync || _flushing) return;

    _flushing = true;
    _lastError = null;
    notifyListeners();

    try {
      final shopId = AuthSessionService.instance.shopId!;
      final queueItems = await _db.getPendingSyncQueueItems(limit: _batchSize);
      if (queueItems.isEmpty) {
        await refreshPendingCount();
        return;
      }

      final orderItems = queueItems
          .where((q) => q.entityType == SyncEntityType.order)
          .toList();

      if (orderItems.isNotEmpty) {
        await _flushOrderCreates(shopId, orderItems);
      }

      await refreshPendingCount();
    } catch (e) {
      if (e is ApiException && e.blocksCloudSync) {
        await AppSubscriptionService.instance.applySubscriptionBlock(e);
        stop();
      }
      _lastError = e.toString();
    } finally {
      _flushing = false;
      notifyListeners();
    }
  }

  Future<void> _flushOrderCreates(
    String shopId,
    List<SyncQueueItem> queueItems,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final processingItems = <SyncQueueItem>[];

    for (final item in queueItems) {
      final updated = item.copyWith(
        status: SyncQueueStatus.processing,
        attempts: item.attempts + 1,
        lastAttemptAtMs: now,
      );
      await _db.updateSyncQueueItem(updated);
      processingItems.add(updated);
      if (updated.entityLocalId != null) {
        await _db.updateOrderSyncState(
          orderId: updated.entityLocalId!,
          syncStatus: EntitySyncStatus.syncing,
          syncAttempts: updated.attempts,
          lastSyncAttemptMs: now,
        );
      }
    }

    final payloads = processingItems
        .map((q) => OrderSyncPayload.fromJson(q.payload))
        .toList();

    List<OrderBatchSyncResult> results;
    try {
      if (payloads.length == 1) {
        final single = await _ordersApi.createOrder(
          shopId: shopId,
          payload: payloads.first,
        );
        results = [
          OrderBatchSyncResult(
            clientRequestId: payloads.first.clientRequestId,
            success: true,
            serverId: single.serverId,
          ),
        ];
      } else {
        results = await _ordersApi.batchCreateOrders(
          shopId: shopId,
          payloads: payloads,
        );
      }
    } catch (e) {
      if (e is ApiException && e.blocksCloudSync) {
        await AppSubscriptionService.instance.applySubscriptionBlock(e);
      }
      await _markQueueItemsFailed(processingItems, e.toString());
      rethrow;
    }

    final byClientId = SyncResultProcessor.indexResults(results);

    for (final item in processingItems) {
      final payload = OrderSyncPayload.fromJson(item.payload);
      final result = byClientId[payload.clientRequestId];
      await _applyOrderSyncResult(item, payload, result, now);
    }
  }

  Future<void> _applyOrderSyncResult(
    SyncQueueItem item,
    OrderSyncPayload payload,
    OrderBatchSyncResult? result,
    int nowMs,
  ) async {
    final orderId = item.entityLocalId;

    if (result == null) {
      await _db.updateSyncQueueItem(
        item.copyWith(
          status: SyncQueueStatus.failed,
          errorMessage: 'No result from server',
          lastAttemptAtMs: nowMs,
        ),
      );
      if (orderId != null) {
        await _db.updateOrderSyncState(
          orderId: orderId,
          syncStatus: EntitySyncStatus.failed,
          lastSyncAttemptMs: nowMs,
        );
      }
      return;
    }

    if (result.success && result.serverId != null) {
      await _db.updateSyncQueueItem(
        item.copyWith(
          status: SyncQueueStatus.completed,
          errorMessage: null,
          lastAttemptAtMs: nowMs,
        ),
      );
      if (orderId != null) {
        await _db.updateOrderSyncState(
          orderId: orderId,
          serverId: result.serverId,
          clientRequestId: payload.clientRequestId,
          syncStatus: EntitySyncStatus.synced,
          lastSyncAttemptMs: nowMs,
          status: OrderStatus.queued,
        );
      }
      return;
    }

    final retryable = item.attempts < item.maxAttempts;
    await _db.updateSyncQueueItem(
      item.copyWith(
        status: retryable ? SyncQueueStatus.failed : SyncQueueStatus.failed,
        errorMessage: result.errorCode ?? result.message ?? 'Sync failed',
        lastAttemptAtMs: nowMs,
      ),
    );

    if (orderId != null) {
      await _db.updateOrderSyncState(
        orderId: orderId,
        syncStatus: EntitySyncStatus.failed,
        syncAttempts: item.attempts,
        lastSyncAttemptMs: nowMs,
      );
    }
  }

  Future<void> _markQueueItemsFailed(
    List<SyncQueueItem> items,
    String message,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final item in items) {
      await _db.updateSyncQueueItem(
        item.copyWith(
          status: SyncQueueStatus.failed,
          errorMessage: message,
          lastAttemptAtMs: now,
        ),
      );
      if (item.entityLocalId != null) {
        await _db.updateOrderSyncState(
          orderId: item.entityLocalId!,
          syncStatus: EntitySyncStatus.failed,
          lastSyncAttemptMs: now,
        );
      }
    }
  }
}
