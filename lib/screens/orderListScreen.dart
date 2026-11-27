import 'package:flutter/material.dart';

import '../models/device/app_mode.dart';
import '../models/order.dart';
import '../models/orderItem.dart';
import '../models/product.dart';
import '../services/app_settings_service.dart';
import '../widgets/add_new_fab.dart';
import '../widgets/dbHelper.dart';
import '../screens/addOrderScreen.dart';
import '../screens/settingsScreen.dart';
import '../screens/printerSettingsScreen.dart';
import '../screens/salesReportScreen.dart';
import '../screens/backupScreen.dart';
import '../utils/app_colors.dart';
import '../utils/app_prefs.dart';
import '../utils/app_theme_extensions.dart';
import '../utils/layout_breakpoints.dart';
import '../utils/main_tab_index.dart';
import '../utils/order_lifecycle_policy.dart';
import '../screens/orders/ready_orders_screen.dart';
import '../screens/orderProcessingScreen.dart';
import '../screens/primary/management/lcd_devices_screen.dart';
import '../screens/primary/management/secondary_accounts_screen.dart';
import '../services/app_mode_service.dart';
import '../utils/subscription_features.dart';
import '../widgets/order_status_chip.dart';

class OrderListScreen extends StatefulWidget {
  const OrderListScreen({super.key, this.showAppBar = true});

  /// When false, only body content is shown (parent shell owns the app bar).
  final bool showAppBar;

  @override
  _OrderListScreenState createState() => _OrderListScreenState();
}

class _OrderListScreenState extends State<OrderListScreen> {
  List<Order> _orders = [];
  List<OrderItem> _orderItems = [];
  List<Product> _products = [];
  final DbHelper _dbHelper = DbHelper();
  bool _canDelete = false;

  void _onOrdersTabVisible() {
    if (mainTabIndex.value == 0 && mounted) {
      _refreshOrders();
    }
  }

  @override
  void initState() {
    super.initState();
    mainTabIndex.addListener(_onOrdersTabVisible);
    _refreshOrders();
  }

  @override
  void dispose() {
    mainTabIndex.removeListener(_onOrdersTabVisible);
    super.dispose();
  }

  Future<void> _fetchDelete() async {
    final canDelete = await AppSettingsService.instance.getBool(
      AppPrefs.enableDelete,
      defaultValue: false,
    );
    if (!mounted) return;
    setState(() {
      _canDelete = canDelete;
    });
  }

  Future<void> _fetchOrders() async {
    _orderItems = [];
    final orders = await _dbHelper.getShiftOrders();
    for (var order in orders) {
      var orderItems = await _dbHelper.getOrderItems(order.id!);
      _orderItems.addAll(orderItems);
    }
    final products = await _dbHelper.getProducts();
    setState(() {
      _orders = orders;
      _products = products;
      _orderItems = _orderItems;
    });
  }

  Future<void> _refreshOrders() async {
    await _fetchDelete();
    await _fetchOrders();
  }

  List<OrderItem> _getOrderItems(int orderId) {
    return _orderItems.where((item) => item.orderId == orderId).toList();
  }

  Product? _tryGetProductById(int productId) {
    for (final p in _products) {
      if (p.id == productId) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isSecondary = AppModeService.instance.appMode == AppMode.secondary;

    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(
        title: const Text('Orders'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'lcd_devices':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LcdDevicesScreen(),
                    ),
                  );
                  break;
                case 'secondary_accounts':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SecondaryAccountsScreen(),
                    ),
                  );
                  break;
                case 'ready_orders':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ReadyOrdersScreen(),
                    ),
                  );
                  break;
                case 'kitchen_queue':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderProcessingScreen(),
                    ),
                  );
                  break;
                case 'settings':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SettingsScreen()),
                  );
                  break;
                case 'printer':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PrinterSettingsScreen()),
                  );
                  break;
                case 'reporting':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SalesReportScreen()),
                  );
                  break;
                case 'backup':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BackupScreen()),
                  );
                  break;
              }
            },
            itemBuilder: (context) => [
              if (SubscriptionFeatures.canManageLcdDevices)
                const PopupMenuItem(
                  value: 'lcd_devices',
                  child: Row(
                    children: [
                      Icon(Icons.tv_outlined),
                      SizedBox(width: 8),
                      Text('LCD Devices'),
                    ],
                  ),
                ),
              if (SubscriptionFeatures.canManageSecondaryAccounts)
                const PopupMenuItem(
                  value: 'secondary_accounts',
                  child: Row(
                    children: [
                      Icon(Icons.tablet_android_outlined),
                      SizedBox(width: 8),
                      Text('Secondary Accounts'),
                    ],
                  ),
                ),
              if (OrderLifecyclePolicy.usesKitchenFlow) ...[
                const PopupMenuItem(
                  value: 'ready_orders',
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline),
                      SizedBox(width: 8),
                      Text('Ready Orders'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'kitchen_queue',
                  child: Row(
                    children: [
                      Icon(Icons.kitchen_outlined),
                      SizedBox(width: 8),
                      Text('Kitchen Queue'),
                    ],
                  ),
                ),
              ],
              if (!isSecondary) ...[
                const PopupMenuItem(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings),
                      SizedBox(width: 8),
                      Text('Settings'),
                    ],
                  ),
                ),
              ],
              const PopupMenuItem(
                value: 'printer',
                child: Row(
                  children: [
                    Icon(Icons.print),
                    SizedBox(width: 8),
                    Text('Printer Settings'),
                  ],
                ),
              ),
              if (!isSecondary) ...[
                const PopupMenuItem(
                  value: 'reporting',
                  child: Row(
                    children: [
                      Icon(Icons.analytics),
                      SizedBox(width: 8),
                      Text('Sales Reports'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'backup',
                  child: Row(
                    children: [
                      Icon(Icons.backup),
                      SizedBox(width: 8),
                      Text('Backup & Restore'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      )
          : null,
      body: RefreshIndicator(
        onRefresh: _refreshOrders,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
            child: _orders.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      horizontalScreenPadding(context),
                      8,
                      horizontalScreenPadding(context),
                      rootTabBodyBottomScrollPadding(context),
                    ),
                    itemCount: _orders.length,
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      final orderItems = _getOrderItems(order.id!);
                      return _canDelete
                          ? Dismissible(
                              key: ValueKey('order_${order.id}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                alignment: Alignment.centerRight,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: const Icon(
                                  Icons.delete_forever,
                                  color: AppColors.error,
                                  size: 24,
                                ),
                              ),
                              confirmDismiss: (direction) async {
                                return await showDialog<bool>(
                                  context: context,
                                  builder: (context) {
                                    return AlertDialog(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      title: const Text('Delete Order'),
                                      content: const Text(
                                        'Are you sure you want to delete this order?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(true),
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppColors.error,
                                          ),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    );
                                  },
                                ) ??
                                    false;
                              },
                              onDismissed: (direction) async {
                                try {
                                  await _dbHelper.deleteOrder(order.id!);
                                  if (mounted) await _fetchOrders();
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text('Delete failed: $e')),
                                    );
                                    await _fetchOrders();
                                  }
                                }
                              },
                              child: _buildOrderCard(order, orderItems),
                            )
                          : _buildOrderCard(order, orderItems);
                    },
                  ),
          ),
        ),
      ),
      floatingActionButton: AddNewFab(
        heroTag: 'fab_order_list',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddOrderScreen(onSave: _fetchOrders),
            ),
          ).then((_) {
            if (mounted) _fetchOrders();
          });
        },
      ),
    );
  }

  Widget _buildEmptyState() {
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
              'No Orders Yet',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Create your first order to get started.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(Order order, List<OrderItem> orderItems) {
    final totalItems = orderItems.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );

    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 300),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.scale(
          scale: 0.8 + (0.2 * value),
          child: Opacity(
            opacity: value,
            child: Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          AddOrderScreen(order: order, onSave: _fetchOrders),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Order #${order.orderNumber}',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatDateTime(order.dateTime),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (OrderLifecyclePolicy.usesKitchenFlow &&
                                    !order.status.isTerminal) ...[
                                  const SizedBox(height: 6),
                                  OrderStatusChip(status: order.status),
                                ],
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Rs. ${order.totalPrice.toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      if (order.customerDetails.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.person,
                              size: 16,
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                order.customerDetails,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.shopping_cart,
                            size: 16,
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$totalItems items',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                          ),
                          const Spacer(),
                          if (order.isCashOnDelivery)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Home Delivery',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                        ],
                      ),
                      if (orderItems.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.extras.chipFill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ...orderItems.take(3).map((item) {
                                final label = item.lineDisplayLabel(
                                  _tryGetProductById(item.productId)?.name,
                                );
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 1,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        '${item.quantity}x ',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  context.colorScheme.onSurface,
                                            ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          label,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color:
                                                  context.colorScheme.onSurface,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              if (orderItems.length > 3)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 1,
                                  ),
                                  child: Text(
                                    '+${orderItems.length - 3} more items',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: context.colorScheme.onSurfaceVariant,
                                          fontStyle: FontStyle.italic,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatDateTime(String dateTime) {
    final parsed = Order.parseStoredDateTime(dateTime);
    if (parsed == null) return dateTime;
    return '${parsed.day}/${parsed.month}/${parsed.year} ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  }
}
