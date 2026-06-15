import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'layout_breakpoints.dart';

/// Locks phones to portrait; tablets may rotate. Re-applies when display metrics change.
class OrientationPolicy extends StatefulWidget {
  const OrientationPolicy({super.key, required this.child});

  final Widget child;

  @override
  State<OrientationPolicy> createState() => _OrientationPolicyState();
}

class _OrientationPolicyState extends State<OrientationPolicy>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncOrientations();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    _syncOrientations();
  }

  Future<void> _syncOrientations() async {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final isTablet = isTabletDeviceSize(logicalSize);

    await SystemChrome.setPreferredOrientations(
      isTablet ? _tabletOrientations : _phoneOrientations,
    );
  }

  static const _phoneOrientations = [DeviceOrientation.portraitUp];

  static const _tabletOrientations = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  @override
  Widget build(BuildContext context) => widget.child;
}
