import 'package:flutter/material.dart';

import '../screens/pairing/pairing_qr_scan_screen.dart';

/// Reference key input with optional QR scan on mobile.
class PairingReferenceField extends StatelessWidget {
  const PairingReferenceField({
    super.key,
    required this.controller,
    this.labelText = 'Reference key',
    this.hintText,
    this.validator,
  });

  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final String? Function(String?)? validator;

  Future<void> _scan(BuildContext context) async {
    if (!PairingQrScanScreen.isSupported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('QR scan is available on Android and iOS tablets only.'),
        ),
      );
      return;
    }

    final key = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PairingQrScanScreen()),
    );

    if (key == null || key.isEmpty) return;
    controller.text = key;
    controller.selection = TextSelection.collapsed(offset: key.length);
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.characters,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: 'Scan QR code',
          onPressed: () => _scan(context),
          icon: const Icon(Icons.qr_code_scanner),
        ),
      ),
      validator: validator,
    );
  }
}
