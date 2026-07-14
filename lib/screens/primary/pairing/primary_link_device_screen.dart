import 'package:flutter/material.dart';

import '../../../models/device/lcd_device.dart';
import '../../../models/device/secondary_account.dart';
import '../../../services/owner_device_link_service.dart';
import '../../../utils/layout_breakpoints.dart';
import '../../../widgets/pairing_reference_field.dart';
import '../../pairing/pairing_qr_scan_screen.dart';

/// Primary owner scans or enters the code shown on a Secondary/Display tablet.
class PrimaryLinkDeviceScreen extends StatefulWidget {
  const PrimaryLinkDeviceScreen.secondary({
    super.key,
    required this.account,
  })  : deviceType = 'secondary',
        lcdDevice = null;

  const PrimaryLinkDeviceScreen.display({
    super.key,
    required LcdDevice device,
  })  : deviceType = 'display',
        lcdDevice = device,
        account = null;

  final String deviceType;
  final SecondaryAccount? account;
  final LcdDevice? lcdDevice;

  @override
  State<PrimaryLinkDeviceScreen> createState() =>
      _PrimaryLinkDeviceScreenState();
}

class _PrimaryLinkDeviceScreenState extends State<PrimaryLinkDeviceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _linking = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _scanQr() async {
    if (!PairingQrScanScreen.isSupported) {
      setState(() {
        _error = 'QR scan is available on Android and iOS tablets only.';
      });
      return;
    }

    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PairingQrScanScreen()),
    );

    if (scanned == null || scanned.isEmpty || !mounted) return;
    setState(() {
      _codeController.text = scanned;
      _error = null;
    });
  }

  Future<void> _link() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _linking = true;
      _error = null;
    });

    try {
      final input = _codeController.text.trim();
      if (widget.deviceType == 'secondary') {
        await OwnerDeviceLinkService.instance.linkSecondaryAccount(
          scannedInput: input,
          account: widget.account!,
        );
      } else {
        await OwnerDeviceLinkService.instance.linkLcdDevice(
          scannedInput: input,
          device: widget.lcdDevice!,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tablet linked. It will connect automatically in a few seconds.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _linking = false;
        _error = e.toString().replaceFirst('ArgumentError: ', '');
      });
      return;
    }

    if (mounted) setState(() => _linking = false);
  }

  @override
  Widget build(BuildContext context) {
    final isSecondary = widget.deviceType == 'secondary';
    final account = widget.account;
    final lcd = widget.lcdDevice;

    return Scaffold(
      appBar: AppBar(
        title: Text(isSecondary ? 'Link secondary tablet' : 'Link display tablet'),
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
              Text(
                isSecondary ? 'Link a secondary tablet' : 'Link a kitchen display',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'On the ${isSecondary ? 'secondary' : 'display'} tablet, open the pairing '
                'screen and scan its QR code, or type the code shown there.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              if (isSecondary && account != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Linking to counter ${account.identifierLetter}'
                  '${account.displayName?.isNotEmpty == true ? ' · ${account.displayName}' : ''}.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              if (!isSecondary && lcd != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Linking to ${lcd.deviceName}.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 24),
              if (PairingQrScanScreen.isSupported) ...[
                OutlinedButton.icon(
                  onPressed: _linking ? null : _scanQr,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR from tablet'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'or enter code',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Form(
                key: _formKey,
                child: PairingReferenceField(
                  controller: _codeController,
                  labelText: 'Tablet pairing code',
                  hintText: 'DEV-… or scan QR',
                  validator: (value) {
                    if (value == null || value.trim().length < 6) {
                      return 'Enter or scan the code from the tablet';
                    }
                    return null;
                  },
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _linking ? null : _link,
                child: _linking
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Link tablet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
