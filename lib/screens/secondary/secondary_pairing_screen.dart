import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/app_mode_service.dart';
import '../../services/pairing_assignment_poller.dart';
import '../../services/secondary_pairing_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';
import '../../widgets/device_pairing_display.dart';
import '../launch/app_launch_screen.dart';

/// Secondary tablet pairing — shows this device's code + QR for Primary to scan.
class SecondaryPairingScreen extends StatefulWidget {
  const SecondaryPairingScreen({super.key, required this.onPaired});

  final VoidCallback onPaired;

  @override
  State<SecondaryPairingScreen> createState() => _SecondaryPairingScreenState();
}

class _SecondaryPairingScreenState extends State<SecondaryPairingScreen> {
  StreamSubscription<String>? _assignmentSub;
  bool _connecting = false;
  String? _error;
  String _status = 'Waiting for owner to link this tablet on Primary…';

  @override
  void initState() {
    super.initState();
    _watchForAssignment();
  }

  @override
  void dispose() {
    _assignmentSub?.cancel();
    super.dispose();
  }

  void _watchForAssignment() {
    final deviceUuid = AppModeService.instance.deviceUuid;
    _assignmentSub = PairingAssignmentPoller.instance
        .watchReferenceKey(deviceUuid)
        .listen(_completePair);
  }

  Future<void> _completePair(String referenceKey) async {
    if (_connecting) return;
    setState(() {
      _connecting = true;
      _status = 'Connecting to shop…';
      _error = null;
    });

    final ok = await SecondaryPairingService.instance.pairByReferenceKey(
      referenceKey,
    );

    if (!mounted) return;
    if (!ok) {
      setState(() {
        _connecting = false;
        _status = 'Waiting for owner to link this tablet on Primary…';
        _error = 'Could not connect yet. Ask the owner to link this tablet on Primary.';
      });
      return;
    }

    widget.onPaired();
  }

  Future<void> _changeMode() async {
    await AppModeService.instance.clearMode();
    AppLaunchController.instance.requestRestart();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair secondary device'),
        actions: [
          TextButton(onPressed: _changeMode, child: const Text('Change mode')),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalScreenPadding(context),
              24,
              horizontalScreenPadding(context),
              24,
            ),
            children: [
              Icon(
                Icons.tablet_android_outlined,
                size: 72,
                color: AppColors.primary.withValues(alpha: 0.85),
              ),
              const SizedBox(height: 16),
              const DevicePairingDisplay(
                deviceType: 'secondary',
                title: 'This tablet pairing code',
                subtitle:
                    'Keep this screen open. On Primary, open Secondary Accounts → Link tablet, then scan this QR or enter the code.',
              ),
              const SizedBox(height: 24),
              if (_connecting)
                const Center(child: CircularProgressIndicator())
              else
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
