import 'dart:async';

import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/order/order_status.dart';
import '../models/orderItem.dart';
import '../models/product.dart';
import '../services/order_lifecycle_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_theme_extensions.dart';
import '../utils/order_lifecycle_policy.dart';
import '../widgets/dbHelper.dart';
import '../widgets/order_status_chip.dart';

class OrderProcessingScreen extends StatefulWidget {
  @override
  _OrderProcessingScreenState createState() => _OrderProcessingScreenState();
}

class _OrderProcessingScreenState extends State<OrderProcessingScreen> {
  final DbHelper _dbHelper = DbHelper();
  List<Order> _orders = [];
  List<OrderItem> _orderItems = [];
  List<Product> _products = [];
  Map<int, int> _itemQuantities = {};
  bool _showOrderList = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _fetchOrders();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchOrders() async {
    if (OrderLifecyclePolicy.usesKitchenFlow) {
      await OrderLifecycleService.instance.tick();
    }
    _orders = await _dbHelper.getKitchenOrdersInShift();
    await _fetchOrdersData();
  }

  Future<void> _fetchOrdersData() async {
    final orders = _orders;
    final orderItems = <OrderItem>[];
    final products = <Product>[];
    final itemQuantities = <int, int>{};

    final processingOrders =
        orders.where((o) => o.status == OrderStatus.processing);

    for (final order in orders) {
      final items = await _dbHelper.getOrderItems(order.id!);
      orderItems.addAll(items);
    }

    for (final order in processingOrders) {
      final items = orderItems.where((item) => item.orderId == order.id);
      for (final item in items) {
        itemQuantities[item.productId] =
            (itemQuantities[item.productId] ?? 0) + item.quantity;
      }
    }

    for (final productId in itemQuantities.keys) {
      final product = await _dbHelper.getProduct(productId);
      if (product != null) products.add(product);
    }

    if (!mounted) return;
    setState(() {
      _orders = orders;
      _orderItems = orderItems;
      _products = products;
      _itemQuantities = itemQuantities;
    });
  }

  List<OrderItem> _getOrderItems(int orderId) {
    return _orderItems.where((item) => item.orderId == orderId).toList();
  }

  Product _getProductById(int productId) {
    return _products.firstWhere((item) => item.id == productId);
  }

  String _orderItemLineName(OrderItem item) {
    final snap = item.productName.trim();
    if (snap.isNotEmpty) return snap;
    try {
      return _getProductById(item.productId).name;
    } catch (_) {
      return '(removed item)';
    }
  }

  int _getItemQuantity(List<int>? productList, int productId) {
    return productList?.where((id) => id == productId).length ?? 0;
  }

  String _formatRemaining(Duration? remaining) {
    if (remaining == null) return '';
    if (remaining <= Duration.zero) return 'Finishing…';
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s left';
  }

  @override
  Widget build(BuildContext context) {
    if (!OrderLifecyclePolicy.usesKitchenFlow) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kitchen Queue')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Kitchen queue is available with a subscription on Primary or Secondary mode.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kitchen Queue'),
      ),
      body: _showOrderList ? _buildOrderList() : _buildItemList(),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_order_processing',
        onPressed: _fetchOrders,
        tooltip: 'Refresh',
        child: const Icon(Icons.refresh),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: context.extras.shadow,
              blurRadius: 16,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () => setState(() => _showOrderList = true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _showOrderList
                      ? AppColors.primary
                      : context.extras.mutedFill,
                  foregroundColor: _showOrderList
                      ? Colors.white
                      : context.colorScheme.onSurface,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text('Orders'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                onPressed: () => setState(() => _showOrderList = false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: !_showOrderList
                      ? AppColors.primary
                      : context.extras.mutedFill,
                  foregroundColor: !_showOrderList
                      ? Colors.white
                      : context.colorScheme.onSurface,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text('Prep totals'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderList() {
    return _orders.isEmpty
        ? _buildEmptyOrderState()
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: _orders.length,
            itemBuilder: (context, index) {
              final order = _orders[index];
              final orderItems = _getOrderItems(order.id!);
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Order #${order.orderNumber}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          OrderStatusChip(status: order.status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rs. ${order.totalPrice.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      if (order.status == OrderStatus.processing) ...[
                        const SizedBox(height: 4),
                        Text(
                          _formatRemaining(order.processingTimeRemaining),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                      if (orderItems.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Items in order:',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 6),
                        ...orderItems.map((item) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1),
                            child: Row(
                              children: [
                                Text(
                                  '${item.quantity}x ',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Expanded(
                                  child: Text(_orderItemLineName(item)),
                                ),
                              ],
                            ),
                          );
                        }),
                      ] else if (order.status == OrderStatus.queued) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Waiting for a processing slot…',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
  }

  Widget _buildItemList() {
    return _itemQuantities.isEmpty
        ? _buildEmptyItemState()
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: _itemQuantities.keys.length,
            itemBuilder: (context, index) {
              final productId = _itemQuantities.keys.elementAt(index);
              final product = _getProductById(productId);
              final quantity = _itemQuantities[product.id];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: const Icon(Icons.inventory, color: AppColors.primary),
                  ),
                  title: Text(
                    product.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text('Across processing orders'),
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$quantity',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
  }

  Widget _buildEmptyOrderState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                size: 34,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Kitchen queue is clear',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Queued and processing orders for this shift appear here.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyItemState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.inventory_outlined,
                size: 34,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No prep totals yet',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Item totals appear while orders are in processing.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
