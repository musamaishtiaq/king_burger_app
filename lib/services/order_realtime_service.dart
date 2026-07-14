import '../models/order.dart';
import '../models/order/order_status.dart';
import '../models/orderItem.dart';
import '../models/realtime/hub_events.dart';
import '../models/sync/sync_status.dart';
import '../widgets/dbHelper.dart';

/// Applies SignalR order events into local SQLite for live UI refresh.
class OrderRealtimeService {
  OrderRealtimeService._();

  static final OrderRealtimeService instance = OrderRealtimeService._();

  final DbHelper _db = DbHelper();

  Future<bool> applyOrderCreated(OrderCreatedEvent event) async {
    if (event.serverId.isEmpty || event.orderNumber.isEmpty) return false;

    if (event.clientRequestId != null && event.clientRequestId!.isNotEmpty) {
      final existing =
          await _db.getOrderByClientRequestId(event.clientRequestId!);
      if (existing != null) {
        await _mergeServerId(existing, event);
        return false;
      }
    }

    final byServer = await _db.getOrderByServerId(event.serverId);
    if (byServer != null) return false;

    final byNumber = await _db.getOrderByOrderNumberInShift(event.orderNumber);
    if (byNumber != null) {
      await _mergeServerId(byNumber, event);
      return false;
    }

    final createdAtMs = event.createdAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final createdAt = DateTime.fromMillisecondsSinceEpoch(createdAtMs);

    final order = Order(
      orderNumber: event.orderNumber,
      customerDetails:
          event.customerDetails ?? event.customerName ?? '',
      dateTime: Order.formatStoredDateTime(createdAt),
      dateTimeEpoch: createdAtMs,
      totalPrice: event.totalAmount ?? 0,
      isCashOnDelivery: event.isDelivery,
      status: event.status,
      processingStartedAtMs: event.processingStartedAtMs,
      processingEndsAtMs: event.processingEndsAtMs,
      readyAtMs: event.readyAtMs,
      serverId: event.serverId,
      clientRequestId: event.clientRequestId,
      syncStatus: EntitySyncStatus.synced,
    );

    final items = await _mapItems(event.items);
    await _db.insertOrder(order, items);
    return true;
  }

  Future<bool> applyOrderStatusChanged(OrderStatusChangedEvent event) async {
    if (event.orderId.isEmpty && event.orderNumber.isEmpty) return false;

    Order? order;
    if (event.orderId.isNotEmpty) {
      order = await _db.getOrderByServerId(event.orderId);
    }
    order ??= event.orderNumber.isNotEmpty
        ? await _db.getOrderByOrderNumberInShift(event.orderNumber)
        : null;
    if (order == null) return false;

    order.status = event.status;
    order.isProcessed = event.status == OrderStatus.completed;
    if (event.processingStartedAtMs != null) {
      order.processingStartedAtMs = event.processingStartedAtMs;
    }
    if (event.processingEndsAtMs != null) {
      order.processingEndsAtMs = event.processingEndsAtMs;
    }
    if (event.readyAtMs != null) {
      order.readyAtMs = event.readyAtMs;
    }
    if (order.serverId == null || order.serverId!.isEmpty) {
      order.serverId = event.orderId;
    }

    await _db.updateOrderStatus(order);
    return true;
  }

  Future<void> _mergeServerId(Order existing, OrderCreatedEvent event) async {
    if (existing.id == null) return;
    if (existing.serverId != null && existing.serverId!.isNotEmpty) return;

    await _db.updateOrderSyncState(
      orderId: existing.id!,
      serverId: event.serverId,
      clientRequestId: event.clientRequestId,
      status: event.status,
    );
  }

  Future<List<OrderItem>> _mapItems(List<OrderCreatedItemEvent> items) async {
    if (items.isEmpty) return [];

    final productMap = await _db.getProductLocalIdsByServerIds();
    final mapped = <OrderItem>[];

    for (final item in items) {
      if (item.quantity <= 0) continue;
      final localProductId = productMap[item.productId];
      mapped.add(
        OrderItem(
          orderId: 0,
          productId: localProductId ?? 0,
          quantity: item.quantity,
          price: item.unitPrice,
          productName: item.productName,
        ),
      );
    }
    return mapped;
  }
}
