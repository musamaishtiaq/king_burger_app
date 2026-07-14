import 'package:flutter/material.dart';

import '../../services/app_mode_service.dart';
import '../../services/order_lifecycle_service.dart';
import '../../services/secondary_pairing_service.dart';
import '../../utils/order_lifecycle_policy.dart';
import 'secondary_main_screen.dart';
import 'secondary_pairing_screen.dart';

/// Secondary device entry: pair, then order-taking shell.
class SecondaryModeShell extends StatefulWidget {
  const SecondaryModeShell({super.key});

  @override
  State<SecondaryModeShell> createState() => _SecondaryModeShellState();
}

class _SecondaryModeShellState extends State<SecondaryModeShell> {
  bool _validated = false;

  @override
  void initState() {
    super.initState();
    if (OrderLifecyclePolicy.usesKitchenFlow) {
      OrderLifecycleService.instance.start();
    }
    AppModeService.instance.addListener(_onModeChanged);
    _validatePairing();
  }

  @override
  void dispose() {
    AppModeService.instance.removeListener(_onModeChanged);
    if (OrderLifecyclePolicy.usesKitchenFlow) {
      OrderLifecycleService.instance.stop();
    }
    super.dispose();
  }

  Future<void> _validatePairing() async {
    if (SecondaryPairingService.instance.isPaired) {
      await SecondaryPairingService.instance.validatePairedAccountStillActive();
    }
    if (mounted) setState(() => _validated = true);
  }

  void _onModeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_validated) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!SecondaryPairingService.instance.isPaired) {
      return SecondaryPairingScreen(onPaired: () => _validatePairing());
    }
    return const SecondaryMainScreen();
  }
}
