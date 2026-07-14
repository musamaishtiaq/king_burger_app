import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/display/display_board_snapshot.dart';
import '../../models/order.dart';
import '../../services/app_mode_service.dart';
import '../../services/display_board_service.dart';
import '../../services/shop_hub_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../launch/app_launch_screen.dart';

class OrderDisplayScreen extends StatefulWidget {
  const OrderDisplayScreen({
    super.key,
    required this.lcdLocalId,
    this.showAppBar = true,
    this.onDeviceNameChanged,
  });

  final int lcdLocalId;

  /// When false, parent shell owns the app bar (display mode).
  final bool showAppBar;

  final ValueChanged<String>? onDeviceNameChanged;

  @override
  State<OrderDisplayScreen> createState() => OrderDisplayScreenState();
}

class OrderDisplayScreenState extends State<OrderDisplayScreen> {
  DisplayBoardSnapshot? _snapshot;
  Timer? _refreshTimer;
  bool _loading = true;

  Future<void> reload() => _loadBoard();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
    ShopHubService.instance.addListener(_onHubChanged);
    _loadBoard();
  }

  @override
  void dispose() {
    ShopHubService.instance.removeListener(_onHubChanged);
    _refreshTimer?.cancel();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  void _onHubChanged() {
    if (!mounted) return;
    _loadBoard();
    _configurePollingFallback();
  }

  void _configurePollingFallback() {
    _refreshTimer?.cancel();
    if (ShopHubService.instance.isConnected) return;

    final seconds = _snapshot?.config.refreshIntervalSeconds ?? 10;
    _refreshTimer = Timer.periodic(Duration(seconds: seconds), (_) {
      _loadBoard();
    });
  }

  Future<void> _loadBoard() async {
    final snapshot =
        await DisplayBoardService.instance.loadForLcd(widget.lcdLocalId);
    if (!mounted) return;

    setState(() {
      _snapshot = snapshot;
      _loading = false;
    });

    if (snapshot != null) {
      widget.onDeviceNameChanged?.call(snapshot.config.deviceName);
    }

    _configurePollingFallback();
  }

  Future<void> _unpair() async {
    await LcdPairingService.instance.unpairDisplay();
    AppLaunchController.instance.requestRestart();
  }

  Future<void> _changeMode() async {
    await AppModeService.instance.clearMode();
    AppLaunchController.instance.requestRestart();
  }

  Widget _buildBoardBody(DisplayBoardSnapshot snapshot) {
    final boardError = DisplayBoardService.instance.lastCloudLoadError;
    final boardWarning = DisplayBoardService.instance.lastCloudLoadWarning;
    final hubConnected = ShopHubService.instance.isConnected;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    return Column(
      children: [
        if (boardError != null && boardError.isNotEmpty)
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      boardError,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                          ),
                    ),
                  ),
                  TextButton(onPressed: _loadBoard, child: const Text('Retry')),
                ],
              ),
            ),
          )
        else if (boardWarning != null && boardWarning.isNotEmpty)
          Material(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      boardWarning,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onTertiaryContainer,
                          ),
                    ),
                  ),
                  TextButton(onPressed: _loadBoard, child: const Text('Retry')),
                ],
              ),
            ),
          )
        else if (!hubConnected)
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Connecting to live order updates…',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: wide ? _buildWideBoard(snapshot) : _buildNarrowBoard(snapshot),
          ),
        ),
      ],
    );
  }

  Widget _buildMissingConfigBody() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('LCD configuration not found.'),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _unpair,
            child: const Text('Pair again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final snapshot = _snapshot;
    if (snapshot == null) {
      final missing = _buildMissingConfigBody();
      if (!widget.showAppBar) return missing;
      return Scaffold(
        appBar: AppBar(title: const Text('Order display')),
        body: missing,
      );
    }

    final body = _buildBoardBody(snapshot);

    if (!widget.showAppBar) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(snapshot.config.deviceName),
        actions: [
          IconButton(
            onPressed: _loadBoard,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          TextButton(onPressed: _unpair, child: const Text('Unpair')),
          TextButton(onPressed: _changeMode, child: const Text('Change mode')),
        ],
      ),
      body: body,
    );
  }

  Widget _buildWideBoard(DisplayBoardSnapshot snapshot) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _OrderColumn(title: 'Queue', orders: snapshot.queue, expanded: true)),
        const SizedBox(width: 12),
        Expanded(
          child: _OrderColumn(title: 'Processing', orders: snapshot.processing, expanded: true),
        ),
        if (snapshot.config.showReadyColumn) ...[
          const SizedBox(width: 12),
          Expanded(
            child: _OrderColumn(title: 'Ready', orders: snapshot.ready, expanded: true),
          ),
        ],
        if (snapshot.config.showItemAggregate) ...[
          const SizedBox(width: 12),
          SizedBox(
            width: 260,
            child: _AggregatePanel(items: snapshot.itemAggregates, expanded: true),
          ),
        ],
      ],
    );
  }

  Widget _buildNarrowBoard(DisplayBoardSnapshot snapshot) {
    return ListView(
      children: [
        _OrderColumn(title: 'Queue', orders: snapshot.queue, expanded: false),
        const SizedBox(height: 12),
        _OrderColumn(title: 'Processing', orders: snapshot.processing, expanded: false),
        if (snapshot.config.showReadyColumn) ...[
          const SizedBox(height: 12),
          _OrderColumn(title: 'Ready', orders: snapshot.ready, expanded: false),
        ],
        if (snapshot.config.showItemAggregate) ...[
          const SizedBox(height: 12),
          _AggregatePanel(items: snapshot.itemAggregates, expanded: false),
        ],
      ],
    );
  }
}

class _OrderColumn extends StatelessWidget {
  const _OrderColumn({
    required this.title,
    required this.orders,
    required this.expanded,
  });

  final String title;
  final List<Order> orders;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final list = orders.isEmpty
        ? Center(
            child: Text(
              '—',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
            ),
          )
        : ListView.builder(
            shrinkWrap: !expanded,
            physics: expanded ? null : const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              return _OrderTile(order: orders[index]);
            },
          );

    final body = expanded ? Expanded(child: list) : SizedBox(height: 220, child: list);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            color: AppColors.primary.withValues(alpha: 0.12),
            child: Row(
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                Text('${orders.length}'),
              ],
            ),
          ),
          body,
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final remaining = order.processingTimeRemaining;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.extras.chipFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Order.slipDisplayNumber(order.orderNumber),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          if (remaining != null) ...[
            const SizedBox(height: 4),
            Text(
              remaining <= Duration.zero
                  ? 'Finishing…'
                  : '${remaining.inMinutes}m ${(remaining.inSeconds % 60).toString().padLeft(2, '0')}s',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _AggregatePanel extends StatelessWidget {
  const _AggregatePanel({required this.items, required this.expanded});

  final List<DisplayItemAggregate> items;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final list = items.isEmpty
        ? const Center(child: Text('No active prep items'))
        : ListView.builder(
            shrinkWrap: !expanded,
            physics: expanded ? null : const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Text(
                      '${item.quantity}×',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item.label)),
                  ],
                ),
              );
            },
          );

    final body = expanded ? Expanded(child: list) : SizedBox(height: 220, child: list);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            color: AppColors.primary.withValues(alpha: 0.12),
            child: Text(
              'Prep totals',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
          body,
        ],
      ),
    );
  }
}
