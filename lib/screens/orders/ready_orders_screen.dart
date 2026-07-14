import 'package:flutter/material.dart';

import '../../models/order/ready_order_summary.dart';
import '../../services/ready_orders_service.dart';
import '../../services/shop_hub_service.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';
import '../../utils/order_lifecycle_policy.dart';
import '../../widgets/order_status_chip.dart';

class ReadyOrdersScreen extends StatefulWidget {
  const ReadyOrdersScreen({super.key});

  @override
  State<ReadyOrdersScreen> createState() => _ReadyOrdersScreenState();
}

class _ReadyOrdersScreenState extends State<ReadyOrdersScreen> {
  bool _showCompleted = false;
  List<ReadyOrderSummary> _orders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    ShopHubService.instance.addListener(_onHubChanged);
    _loadOrders();
  }

  @override
  void dispose() {
    ShopHubService.instance.removeListener(_onHubChanged);
    super.dispose();
  }

  void _onHubChanged() {
    if (!mounted) return;
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final orders = await ReadyOrdersService.instance.load(
        showCompleted: _showCompleted,
      );
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _markCompleted(ReadyOrderSummary order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Mark completed'),
          content: Text(
            'Hand order #${order.orderNumber} to the customer?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: context.extras.success,
              ),
              child: const Text('Completed'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await ReadyOrdersService.instance.markCompleted(order);
      await _loadOrders();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not mark order completed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!OrderLifecyclePolicy.usesKitchenFlow) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ready Orders')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Ready Orders is available with a subscription on Primary or Secondary mode.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ready Orders'),
        actions: [
          IconButton(
            onPressed: _loadOrders,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalScreenPadding(context),
              8,
              horizontalScreenPadding(context),
              8,
            ),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Active (Ready)')),
                ButtonSegment(value: true, label: Text('Completed')),
              ],
              selected: {_showCompleted},
              onSelectionChanged: (selection) {
                setState(() => _showCompleted = selection.first);
                _loadOrders();
              },
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadOrders,
                    child: _orders.isEmpty
                        ? ListView(
                            children: [
                              SizedBox(
                                height: MediaQuery.sizeOf(context).height * 0.35,
                                child: Center(
                                  child: Text(
                                    _showCompleted
                                        ? 'No completed orders this shift.'
                                        : 'No orders ready for pickup.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: context
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: contentMaxWidth(context),
                              ),
                              child: ListView.builder(
                                padding: EdgeInsets.fromLTRB(
                                  horizontalScreenPadding(context),
                                  4,
                                  horizontalScreenPadding(context),
                                  24,
                                ),
                                itemCount: _orders.length,
                                itemBuilder: (context, index) {
                                  final order = _orders[index];
                                  return _ReadyOrderCard(
                                    order: order,
                                    showCompleted: _showCompleted,
                                    onMarkCompleted: () => _markCompleted(order),
                                  );
                                },
                              ),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReadyOrderCard extends StatelessWidget {
  const _ReadyOrderCard({
    required this.order,
    required this.showCompleted,
    required this.onMarkCompleted,
  });

  final ReadyOrderSummary order;
  final bool showCompleted;
  final VoidCallback onMarkCompleted;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                OrderStatusChip(status: order.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${order.totalItems} items · Rs. ${order.totalPrice.toStringAsFixed(0)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
            ),
            if (order.customerDetails.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(order.customerDetails),
            ],
            if (order.lines.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...order.lines.take(4).map(
                    (line) => Text('${line.quantity}x ${line.displayLabel}'),
                  ),
              if (order.lines.length > 4)
                Text(
                  '+${order.lines.length - 4} more items',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                ),
            ],
            if (!showCompleted) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onMarkCompleted,
                  style: FilledButton.styleFrom(
                    backgroundColor: context.extras.success,
                  ),
                  child: const Text('Mark Completed'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
