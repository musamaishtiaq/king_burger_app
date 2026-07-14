import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/app_mode_service.dart';
import '../../services/order_lifecycle_service.dart';
import '../../services/paired_device_session_service.dart';
import 'display_main_screen.dart';
import 'display_pairing_screen.dart';

/// Display mode entry: pair to an LCD, then show the live order board.
class DisplayModeShell extends StatefulWidget {
  const DisplayModeShell({super.key});

  @override
  State<DisplayModeShell> createState() => _DisplayModeShellState();
}

class _DisplayModeShellState extends State<DisplayModeShell> {
  bool _bootstrapping = false;

  @override
  void initState() {
    super.initState();
    OrderLifecycleService.instance.start();
    AppModeService.instance.addListener(_onModeChanged);
    if (AppModeService.instance.pairedLcdLocalId != null) {
      unawaited(_bootstrapPairedDisplay(afterRecentPair: false));
    }
  }

  @override
  void dispose() {
    AppModeService.instance.removeListener(_onModeChanged);
    OrderLifecycleService.instance.stop();
    super.dispose();
  }

  Future<void> _bootstrapPairedDisplay({required bool afterRecentPair}) async {
    if (_bootstrapping || !mounted) return;
    if (AppModeService.instance.pairedLcdLocalId == null) return;

    _bootstrapping = true;
    try {
      await PairedDeviceSessionService.instance.bootstrap(
        forceMenuPull: false,
        afterRecentPair: afterRecentPair,
      );
    } finally {
      _bootstrapping = false;
      if (mounted) setState(() {});
    }
  }

  void _onPaired() {
    setState(() {});
    unawaited(_bootstrapPairedDisplay(afterRecentPair: true));
  }

  void _onModeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pairedId = AppModeService.instance.pairedLcdLocalId;
    if (pairedId == null) {
      return DisplayPairingScreen(onPaired: _onPaired);
    }
    return DisplayMainScreen(lcdLocalId: pairedId);
  }
}
