import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/app_mode_service.dart';
import '../../services/display_board_service.dart';
import '../../services/pairing_assignment_poller.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';
import '../../widgets/device_pairing_display.dart';
import '../launch/app_launch_screen.dart';

/// Display tablet pairing — shows this device's code + QR for Primary to scan.
class DisplayPairingScreen extends StatefulWidget {
  const DisplayPairingScreen({super.key, required this.onPaired});

  final VoidCallback onPaired;

  @override
  State<DisplayPairingScreen> createState() => _DisplayPairingScreenState();
}

class _DisplayPairingScreenState extends State<DisplayPairingScreen> {
  static const _pollInterval = Duration(seconds: 2);

  Timer? _pollTimer;
  bool _connecting = false;
  String? _error;
  String _status = 'Waiting for owner to link this display on Primary…';

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollOnce());
    unawaited(_pollOnce());
  }

  Future<void> _pollOnce() async {
    if (_connecting || !mounted) return;

    final deviceUuid = AppModeService.instance.deviceUuid;
    final referenceKey =
        await PairingAssignmentPoller.instance.lookupReferenceKey(deviceUuid);
    if (referenceKey == null || referenceKey.isEmpty || !mounted) return;

    await _completePair(referenceKey);
  }

  Future<void> _completePair(String referenceKey) async {
    if (_connecting) return;
    _pollTimer?.cancel();

    setState(() {
      _connecting = true;
      _status = 'Connecting to shop…';
      _error = null;
    });

    try {
      final device = await LcdPairingService.instance.pairDisplayByReferenceKey(
        referenceKey,
      );

      if (!mounted) return;
      if (device == null) {
        setState(() {
          _connecting = false;
          _status = 'Waiting for owner to link this display on Primary…';
          _error =
              'Could not connect yet. Ask the owner to link this display on Primary.';
        });
        _startPolling();
        return;
      }

      widget.onPaired();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _status = 'Waiting for owner to link this display on Primary…';
        _error = 'Connection failed. Please try linking again on Primary.';
      });
      _startPolling();
    }
  }

  Future<void> _changeMode() async {
    await AppModeService.instance.clearMode();
    AppLaunchController.instance.requestRestart();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair display screen'),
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
                Icons.tv_outlined,
                size: 72,
                color: AppColors.primary.withValues(alpha: 0.85),
              ),
              const SizedBox(height: 16),
              const DevicePairingDisplay(
                deviceType: 'display',
                title: 'This display pairing code',
                subtitle:
                    'Keep this screen open. On Primary, open LCD Devices → Link display, then scan this QR or enter the code.',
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
