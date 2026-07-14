import '../api/api_client.dart';
import '../api/endpoints/pairing_assignment_api.dart';
import '../services/pairing_assignment_service.dart';
import '../utils/pairing_code_formatter.dart';

/// Lets a Secondary/Display tablet pick up its reference key after Primary links it.
class PairingAssignmentPoller {
  PairingAssignmentPoller._();

  static final PairingAssignmentPoller instance = PairingAssignmentPoller._();

  final PairingAssignmentApi _api = PairingAssignmentApi(ApiClient.instance);

  Future<String?> lookupReferenceKey(String deviceUuid) async {
    if (deviceUuid.isEmpty) return null;
    final pairingCode = PairingCodeFormatter.fromDeviceUuid(deviceUuid);

    final local = await PairingAssignmentService.instance.referenceKeyFor(
      deviceUuid,
      pairingCode: pairingCode,
    );
    if (local != null && local.isNotEmpty) return local;

    return _api.fetchReferenceKey(deviceUuid);
  }

  Stream<String> watchReferenceKey(
    String deviceUuid, {
    Duration interval = const Duration(seconds: 2),
  }) async* {
    while (true) {
      final key = await lookupReferenceKey(deviceUuid);
      if (key != null && key.isNotEmpty) {
        yield key;
        return;
      }
      await Future<void>.delayed(interval);
    }
  }
}
