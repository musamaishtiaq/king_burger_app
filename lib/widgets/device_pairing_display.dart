import 'package:flutter/material.dart';

import '../services/app_mode_service.dart';
import '../utils/device_pairing_payload.dart';
import '../utils/pairing_code_formatter.dart';
import 'pairing_qr_code.dart';

/// Shows this device's pairing code and QR for the owner to scan on Primary.
class DevicePairingDisplay extends StatelessWidget {
  const DevicePairingDisplay({
    super.key,
    required this.deviceType,
    this.title,
    this.subtitle,
  });

  final String deviceType;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final deviceUuid = AppModeService.instance.deviceUuid;
    final pairingCode = PairingCodeFormatter.fromDeviceUuid(deviceUuid);
    final qrData = deviceType == 'display'
        ? DevicePairingPayload.encodeDisplayDeviceAdvertisement(
            deviceUuid: deviceUuid,
          )
        : DevicePairingPayload.encodeSecondaryDeviceAdvertisement(
            deviceUuid: deviceUuid,
          );

    return Column(
      children: [
        if (title != null) ...[
          Text(
            title!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
        ],
        if (subtitle != null) ...[
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
        ],
        PairingQrCode(data: qrData),
        const SizedBox(height: 20),
        Text(
          pairingCode,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                letterSpacing: 3,
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Show this screen to the shop owner on the Primary app.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
