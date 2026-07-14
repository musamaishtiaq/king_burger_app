import '../api/api_client.dart';
import '../api/endpoints/orders_api.dart';
import '../models/order/order_list_dto.dart';
import '../models/order/order_status.dart';
import '../models/order/ready_order_summary.dart';
import '../models/order.dart';
import '../models/orderItem.dart';
import '../models/product.dart';
import '../widgets/dbHelper.dart';
import 'auth_session_service.dart';
import 'order_lifecycle_service.dart';
import 'sync_manager.dart';

/// Loads ready/completed pickup lists from API with local SQLite fallback.
class ReadyOrdersService {
  ReadyOrdersService._();

  static final ReadyOrdersService instance = ReadyOrdersService._();

  final DbHelper _db = DbHelper();
  final OrdersApi _ordersApi = OrdersApi(ApiClient.instance);

  bool get canUseCloud => SyncManager.instance.canSync;

  Future<List<ReadyOrderSummary>> load({required bool showCompleted}) async {
    if (canUseCloud) {
      try {
        return await _loadFromApi(showCompleted: showCompleted);
      } catch (_) {
        // Fall back to local shift data when offline or API unavailable.
      }
    }
    return _loadFromLocal(showCompleted: showCompleted);
  }

  Future<void> markCompleted(ReadyOrderSummary order) async {
    if (canUseCloud && order.serverId.isNotEmpty) {
      final shopId = AuthSessionService.instance.shopId;
      if (shopId == null || shopId.isEmpty) {
        throw StateError('Shop session required to complete order.');
      }

      await _ordersApi.updateOrderStatus(
        shopId: shopId,
        orderId: order.serverId,
        status: OrderStatus.completed.dbValue,
      );

      if (order.localId != null) {
        final local = await _db.getOrder(order.localId!);
        if (local != null) {
          await OrderLifecycleService.instance.markCompleted(local);
        }
      }
      return;
    }

    if (order.localId == null) {
      throw StateError('Order not found locally.');
    }
    final local = await _db.getOrder(order.localId!);
    if (local == null) {
      throw StateError('Order not found locally.');
    }
    await OrderLifecycleService.instance.markCompleted(local);
  }

  Future<List<ReadyOrderSummary>> _loadFromApi({
    required bool showCompleted,
  }) async {
    final shopId = AuthSessionService.instance.shopId!;
    final status = showCompleted
        ? OrderStatus.completed.dbValue
        : OrderStatus.ready.dbValue;

    String? fromUtc;
    String? toUtc;
    if (showCompleted) {
      final start = await _db.getShiftStart();
      final end = await _db.getShiftEnd();
      fromUtc = start.toUtc().toIso8601String();
      toUtc = end.toUtc().toIso8601String();
    }

    final items = await _ordersApi.listOrders(
      shopId: shopId,
      status: status,
      fromUtc: fromUtc,
      toUtc: toUtc,
    );

    await _syncSummariesToLocal(items);

    final summaries = <ReadyOrderSummary>[];
    for (final item in items) {
      if (item.serverId.isEmpty || item.orderNumber.isEmpty) continue;
      final local = await _db.getOrderByServerId(item.serverId);
      summaries.add(
        ReadyOrderSummary(
          localId: local?.id,
          serverId: item.serverId,
          orderNumber: item.orderNumber,
          status: item.status,
          customerDetails: item.displayCustomer,
          totalPrice: item.totalAmount ?? local?.totalPrice ?? 0,
          readyAtMs: item.readyAtMs ?? local?.readyAtMs,
          lines: item.items
              .where((line) => line.quantity > 0)
              .map(
                (line) => ReadyOrderLine(
                  productName: line.productName,
                  quantity: line.quantity,
                  unitPrice: line.unitPrice,
                ),
              )
              .toList(),
        ),
      );
    }
    return summaries;
  }

  Future<List<ReadyOrderSummary>> _loadFromLocal({
    required bool showCompleted,
  }) async {
    final statuses = showCompleted
        ? [OrderStatus.completed]
        : [OrderStatus.ready];
    final orders = await _db.getShiftOrdersByStatuses(statuses);
    final products = await _db.getProducts();
    final productById = <int, Product>{
      for (final product in products)
        if (product.id != null) product.id!: product,
    };

    final summaries = <ReadyOrderSummary>[];
    for (final order in orders) {
      final items = await _db.getOrderItems(order.id!);
      summaries.add(_summaryFromLocal(order, items, productById));
    }
    return summaries;
  }

  ReadyOrderSummary _summaryFromLocal(
    Order order,
    List<OrderItem> items,
    Map<int, Product> productById,
  ) {
    return ReadyOrderSummary(
      localId: order.id,
      serverId: order.serverId ?? '',
      orderNumber: order.orderNumber,
      status: order.status,
      customerDetails: order.customerDetails,
      totalPrice: order.totalPrice,
      readyAtMs: order.readyAtMs,
      lines: items
          .map(
            (item) => ReadyOrderLine(
              productName: item.lineDisplayLabel(
                productById[item.productId]?.name,
              ),
              quantity: item.quantity,
              unitPrice: item.price,
            ),
          )
          .toList(),
    );
  }

  Future<void> _syncSummariesToLocal(List<ApiOrderSummaryDto> items) async {
    for (final item in items) {
      if (item.serverId.isEmpty) continue;

      var order = await _db.getOrderByServerId(item.serverId);
      order ??= item.orderNumber.isNotEmpty
          ? await _db.getOrderByOrderNumberInShift(item.orderNumber)
          : null;

      if (order == null) {
        final createdAtMs =
            item.createdAtMs ?? item.readyAtMs ?? DateTime.now().millisecondsSinceEpoch;
        final createdAt = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
        order = Order(
          orderNumber: item.orderNumber,
          customerDetails: item.displayCustomer,
          dateTime: Order.formatStoredDateTime(createdAt),
          dateTimeEpoch: createdAtMs,
          totalPrice: item.totalAmount ?? 0,
          isCashOnDelivery: item.isDelivery,
          status: item.status,
          readyAtMs: item.readyAtMs,
          serverId: item.serverId,
        );
        final lines = item.items
            .where((line) => line.quantity > 0)
            .map(
              (line) => OrderItem(
                orderId: 0,
                productId: 0,
                quantity: line.quantity,
                price: line.unitPrice,
                productName: line.productName,
              ),
            )
            .toList();
        await _db.insertOrder(order, lines);
        continue;
      }

      order.status = item.status;
      order.isProcessed = item.status == OrderStatus.completed;
      order.totalPrice = item.totalAmount ?? order.totalPrice;
      if (item.displayCustomer.isNotEmpty) {
        order.customerDetails = item.displayCustomer;
      }
      if (item.readyAtMs != null) {
        order.readyAtMs = item.readyAtMs;
      }
      if (order.serverId == null || order.serverId!.isEmpty) {
        order.serverId = item.serverId;
      }
      await _db.updateOrderStatus(order);
    }
  }
}
