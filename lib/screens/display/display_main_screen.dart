import 'package:flutter/material.dart';

import '../../services/app_mode_service.dart';
import '../../services/display_board_service.dart';
import '../../widgets/dbHelper.dart';
import '../../widgets/mode_banner.dart';
import '../launch/app_launch_screen.dart';
import 'order_display_screen.dart';

/// Display shell after LCD pairing — single app bar, live order board below.
class DisplayMainScreen extends StatefulWidget {
  const DisplayMainScreen({super.key, required this.lcdLocalId});

  final int lcdLocalId;

  @override
  State<DisplayMainScreen> createState() => _DisplayMainScreenState();
}

class _DisplayMainScreenState extends State<DisplayMainScreen> {
  final GlobalKey<OrderDisplayScreenState> _boardKey =
      GlobalKey<OrderDisplayScreenState>();
  String _title = 'Order display';

  @override
  void initState() {
    super.initState();
    _loadDeviceTitle();
  }

  Future<void> _loadDeviceTitle() async {
    final device = await DbHelper().getLcdDevice(widget.lcdLocalId);
    if (!mounted || device == null) return;
    setState(() => _title = device.deviceName);
  }

  Future<void> _refreshBoard() async {
    await _boardKey.currentState?.reload();
  }

  Future<void> _unpair() async {
    await LcdPairingService.instance.unpairDisplay();
    AppLaunchController.instance.requestRestart();
  }

  Future<void> _changeMode() async {
    await AppModeService.instance.clearMode();
    AppLaunchController.instance.requestRestart();
  }

  void _onDeviceNameChanged(String name) {
    if (!mounted || name.isEmpty) return;
    setState(() => _title = name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            onPressed: _refreshBoard,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          TextButton(onPressed: _unpair, child: const Text('Unpair')),
          TextButton(onPressed: _changeMode, child: const Text('Change mode')),
        ],
      ),
      body: Column(
        children: [
          const ModeBanner(),
          Expanded(
            child: OrderDisplayScreen(
              key: _boardKey,
              lcdLocalId: widget.lcdLocalId,
              showAppBar: false,
              onDeviceNameChanged: _onDeviceNameChanged,
            ),
          ),
        ],
      ),
    );
  }
}
