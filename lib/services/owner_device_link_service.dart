import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/endpoints/pairing_assignment_api.dart';
import '../models/device/lcd_device.dart';
import '../models/device/secondary_account.dart';
import '../services/app_subscription_service.dart';
import '../services/pairing_assignment_service.dart';
import '../utils/device_pairing_payload.dart';
import '../utils/pairing_code_formatter.dart';

/// Primary owner links a Secondary/Display tablet after scanning its pairing code.
class OwnerDeviceLinkService {
  OwnerDeviceLinkService._();

  static final OwnerDeviceLinkService instance = OwnerDeviceLinkService._();

  final PairingAssignmentApi _assignmentApi =
      PairingAssignmentApi(ApiClient.instance);

  Future<void> linkSecondaryAccount({
    required String scannedInput,
    required SecondaryAccount account,
  }) async {
    await _link(
      scannedInput: scannedInput,
      referenceKey: account.referenceKey,
    );
  }

  Future<void> linkLcdDevice({
    required String scannedInput,
    required LcdDevice device,
  }) async {
    await _link(
      scannedInput: scannedInput,
      referenceKey: device.referenceKey,
    );
  }

  Future<void> _link({
    required String scannedInput,
    required String referenceKey,
  }) async {
    final trimmed = scannedInput.trim();
    final advertisement = DevicePairingPayload.parseDeviceAdvertisement(trimmed);
    if (advertisement != null && advertisement.deviceUuid.isNotEmpty) {
      await _assign(
        deviceUuid: advertisement.deviceUuid,
        pairingCode: advertisement.pairingCode ??
            PairingCodeFormatter.fromDeviceUuid(advertisement.deviceUuid),
        referenceKey: referenceKey,
      );
      return;
    }

    final upper = trimmed.toUpperCase();
    if (upper.startsWith('DEV-')) {
      throw ArgumentError(
        'Tap “Scan QR from tablet” and scan the code on the secondary screen. '
        'Typing the DEV- code alone cannot link devices.',
      );
    }

    throw ArgumentError('Could not read a tablet pairing code from the scan.');
  }

  Future<void> _assign({
    required String deviceUuid,
    required String pairingCode,
    required String referenceKey,
  }) async {
    if (deviceUuid.isEmpty) {
      throw ArgumentError('Missing tablet device id from the QR code.');
    }

    if (AppSubscriptionService.instance.useCloudPairing) {
      try {
        await _assignmentApi.assign(
          deviceUuid: deviceUuid,
          referenceKey: referenceKey,
        );
      } on ApiException catch (e) {
        throw ArgumentError(
          e.message.isNotEmpty
              ? e.message
              : 'Could not link tablet on the server. Check your connection and try again.',
        );
      }
      return;
    }

    await PairingAssignmentService.instance.assign(
      deviceUuid: deviceUuid,
      pairingCode: pairingCode,
      referenceKey: referenceKey,
    );
  }
}
