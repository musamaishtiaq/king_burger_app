import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/device/lcd_device.dart';
import '../../../services/app_mode_service.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/app_theme_extensions.dart';
import '../../../utils/layout_breakpoints.dart';
import '../../../utils/subscription_features.dart';
import '../../../services/lcd_devices_service.dart';
import '../../../services/shop_hub_service.dart';
import '../../../widgets/subscription_pricing_banner.dart';
import 'lcd_device_form_screen.dart';
import '../pairing/primary_link_device_screen.dart';

class LcdDevicesScreen extends StatefulWidget {
  const LcdDevicesScreen({super.key});

  @override
  State<LcdDevicesScreen> createState() => _LcdDevicesScreenState();
}

class _LcdDevicesScreenState extends State<LcdDevicesScreen> {
  List<LcdDevice> _devices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    ShopHubService.instance.addListener(_onHubEvent);
    _loadDevices();
  }

  @override
  void dispose() {
    ShopHubService.instance.removeListener(_onHubEvent);
    super.dispose();
  }

  void _onHubEvent() {
    if (mounted) _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() => _loading = true);
    final devices = await LcdDevicesService.instance.listDevices();
    if (!mounted) return;
    setState(() {
      _devices = devices;
      _loading = false;
    });
  }

  Future<void> _openForm([LcdDevice? device]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => LcdDeviceFormScreen(device: device),
      ),
    );
    if (saved == true) await _loadDevices();
  }

  Future<void> _openPairing(LcdDevice device) async {
    final linked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PrimaryLinkDeviceScreen.display(device: device),
      ),
    );
    if (linked == true) await _loadDevices();
  }

  Future<void> _deleteDevice(LcdDevice device) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove LCD device'),
        content: Text('Remove "${device.deviceName}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || device.localId == null) return;

    if (AppModeService.instance.pairedLcdLocalId == device.localId) {
      await AppModeService.instance.clearPairedLcd();
    }
    await LcdDevicesService.instance.deactivateDevice(device);
    await _loadDevices();
  }

  @override
  Widget build(BuildContext context) {
    if (!SubscriptionFeatures.canManageLcdDevices) {
      return Scaffold(
        appBar: AppBar(title: const Text('LCD Devices')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'LCD device management is available on a subscription Primary account.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('LCD Devices'),
        actions: [
          IconButton(
            onPressed: _loadDevices,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_lcd_devices',
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add LCD'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const SubscriptionPricingBanner(),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: contentMaxWidth(context)),
                      child: _devices.isEmpty
                          ? _EmptyDevices(onAdd: () => _openForm())
                          : ListView.builder(
                              padding: EdgeInsets.fromLTRB(
                                horizontalScreenPadding(context),
                                12,
                                horizontalScreenPadding(context),
                                96,
                              ),
                              itemCount: _devices.length,
                              itemBuilder: (context, index) {
                                final device = _devices[index];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: AppColors.primary
                                          .withValues(alpha: 0.12),
                                      child: const Icon(
                                        Icons.tv_outlined,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    title: Text(device.deviceName),
                                    subtitle: Text(
                                      'Ref ${device.referenceKey} · '
                                      '${device.maxConcurrentProcessingOrders} slots · '
                                      '${device.processingDurationSeconds ~/ 60} min timer',
                                    ),
                                    trailing: PopupMenuButton<String>(
                                      onSelected: (value) async {
                                        switch (value) {
                                          case 'edit':
                                            await _openForm(device);
                                            break;
                                          case 'pairing':
                                            await _openPairing(device);
                                            break;
                                          case 'copy':
                                            await Clipboard.setData(
                                              ClipboardData(
                                                text: device.referenceKey,
                                              ),
                                            );
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Reference key copied',
                                                  ),
                                                ),
                                              );
                                            }
                                            break;
                                          case 'delete':
                                            await _deleteDevice(device);
                                            break;
                                        }
                                      },
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit settings'),
                                        ),
                                        PopupMenuItem(
                                          value: 'pairing',
                                          child: Text('Link display'),
                                        ),
                                        PopupMenuItem(
                                          value: 'copy',
                                          child: Text('Copy reference key'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Remove'),
                                        ),
                                      ],
                                    ),
                                    onTap: () => _openForm(device),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _EmptyDevices extends StatelessWidget {
  const _EmptyDevices({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.tv_outlined,
              size: 64,
              color: AppColors.primary.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 12),
            Text(
              'No kitchen LCDs yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Add a display device, then pair Order Display mode with its reference key.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onAdd, child: const Text('Add LCD device')),
          ],
        ),
      ),
    );
  }
}
