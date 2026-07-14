import 'package:flutter/material.dart';

import '../../screens/orderListScreen.dart';
import '../../screens/productListScreen.dart';
import '../../services/app_mode_service.dart';
import '../../services/menu_sync_service.dart';
import '../../services/paired_device_session_service.dart';
import '../../services/secondary_pairing_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';
import '../../utils/main_tab_index.dart';
import '../launch/app_launch_screen.dart';
import '../orders/ready_orders_screen.dart';
import '../orderProcessingScreen.dart';
import '../printerSettingsScreen.dart';
import '../../widgets/mode_banner.dart';

/// Secondary POS shell: orders + read-only menu after pairing.
class SecondaryMainScreen extends StatefulWidget {
  const SecondaryMainScreen({super.key});

  @override
  State<SecondaryMainScreen> createState() => _SecondaryMainScreenState();
}

class _SecondaryMainScreenState extends State<SecondaryMainScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    MenuSyncService.instance.addListener(_onMenuSyncChanged);
  }

  @override
  void dispose() {
    MenuSyncService.instance.removeListener(_onMenuSyncChanged);
    super.dispose();
  }

  void _onMenuSyncChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _retryMenuSync() async {
    await PairedDeviceSessionService.instance.bootstrap(forceMenuPull: true);
    if (!mounted) return;
    final error = MenuSyncService.instance.lastPullError;
    if (error != null && error.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  void _onItemTapped(int index) {
    mainTabIndex.value = index;
    setState(() => _selectedIndex = index);
  }

  Widget _buildShellBody() {
    final menuError = MenuSyncService.instance.lastPullError;
    final menuSyncing = MenuSyncService.instance.isPulling;

    return Column(
      children: [
        const ModeBanner(),
        if (menuSyncing)
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Loading menu from shop…',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (menuError != null && menuError.isNotEmpty)
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Menu sync failed. Orders need the shop menu from the server.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                          ),
                    ),
                  ),
                  TextButton(
                    onPressed: _retryMenuSync,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: IndexedStack(
            index: _selectedIndex,
            children: const [
              OrderListScreen(showAppBar: false),
              ProductListScreen(readOnly: true, showAppBar: false),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: context.extras.shadow,
            blurRadius: 16,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: Theme.of(context).colorScheme.onSurfaceVariant,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 11,
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long, size: 22),
              label: 'Orders',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.restaurant_menu, size: 22),
              label: 'Menu',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationRail({required bool railExtended}) {
    return NavigationRail(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onItemTapped,
      labelType: railExtended
          ? NavigationRailLabelType.all
          : NavigationRailLabelType.selected,
      backgroundColor: Theme.of(context).colorScheme.surface,
      selectedIconTheme: const IconThemeData(color: AppColors.primary),
      selectedLabelTextStyle: const TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
      unselectedIconTheme: IconThemeData(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
      indicatorColor: AppColors.primary.withValues(alpha: 0.12),
      destinations: const [
        NavigationRailDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: Text('Orders'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.restaurant_menu_outlined),
          selectedIcon: Icon(Icons.restaurant_menu),
          label: Text('Menu'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final letter = AppModeService.instance.secondaryIdentifierLetter ?? '?';
    final menuSyncing = MenuSyncService.instance.isPulling;
    final wide = useNavigationRailLayout(context);
    final railExtended = MediaQuery.sizeOf(context).width >= 900;
    final tabTitle = _selectedIndex == 0 ? 'Orders' : 'Menu';

    return Scaffold(
      appBar: AppBar(
        title: Text('Counter $letter · $tabTitle'),
        actions: [
          if (menuSyncing)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'ready':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ReadyOrdersScreen(),
                    ),
                  );
                  break;
                case 'kitchen':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderProcessingScreen(),
                    ),
                  );
                  break;
                case 'sync_menu':
                  await _retryMenuSync();
                  break;
                case 'printer':
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PrinterSettingsScreen(),
                    ),
                  );
                  break;
                case 'unpair':
                  await SecondaryPairingService.instance.unpair();
                  AppLaunchController.instance.requestRestart();
                  break;
                case 'change_mode':
                  await AppModeService.instance.clearMode();
                  AppLaunchController.instance.requestRestart();
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'ready',
                child: Text('Ready Orders'),
              ),
              PopupMenuItem(
                value: 'kitchen',
                child: Text('Kitchen queue'),
              ),
              PopupMenuItem(value: 'sync_menu', child: Text('Sync menu')),
              PopupMenuItem(value: 'printer', child: Text('Printer settings')),
              PopupMenuItem(value: 'unpair', child: Text('Unpair device')),
              PopupMenuItem(value: 'change_mode', child: Text('Change device mode')),
            ],
          ),
        ],
      ),
      body: wide
          ? Row(
              children: [
                _buildNavigationRail(railExtended: railExtended),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(child: _buildShellBody()),
              ],
            )
          : _buildShellBody(),
      bottomNavigationBar: wide ? null : _buildBottomNavigationBar(),
    );
  }
}
