import 'package:flutter/material.dart';

import '../../services/order_lifecycle_service.dart';
import '../../utils/order_lifecycle_policy.dart';
import '../mainScreen.dart';
import '../../widgets/mode_banner.dart';

/// Primary shop owner shell — full POS with optional mode banner.
class PrimaryModeShell extends StatefulWidget {
  const PrimaryModeShell({super.key});

  @override
  State<PrimaryModeShell> createState() => _PrimaryModeShellState();
}

class _PrimaryModeShellState extends State<PrimaryModeShell> {
  @override
  void initState() {
    super.initState();
    if (OrderLifecyclePolicy.usesKitchenFlow) {
      OrderLifecycleService.instance.start();
    }
  }

  @override
  void dispose() {
    if (OrderLifecyclePolicy.usesKitchenFlow) {
      OrderLifecycleService.instance.stop();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const ModeBanner(),
        Expanded(child: MainScreen()),
      ],
    );
  }
}
