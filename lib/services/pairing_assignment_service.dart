import '../widgets/dbHelper.dart';

/// Stores referenceKey assigned to a device after Primary links a tablet.
class PairingAssignmentService {
  PairingAssignmentService._();

  static final PairingAssignmentService instance = PairingAssignmentService._();

  final DbHelper _db = DbHelper();

  Future<void> assign({
    required String deviceUuid,
    required String referenceKey,
    String? pairingCode,
  }) async {
    await _db.savePairingAssignment(
      deviceUuid: deviceUuid,
      referenceKey: referenceKey,
      pairingCode: pairingCode,
    );
  }

  Future<void> assignByCode({
    required String pairingCode,
    required String referenceKey,
  }) async {
    await _db.savePairingAssignment(
      deviceUuid: pairingCode,
      referenceKey: referenceKey,
      pairingCode: pairingCode,
    );
  }

  Future<String?> referenceKeyFor(String deviceUuid, {String? pairingCode}) async {
    final byUuid = await _db.getPairingAssignmentReferenceKey(deviceUuid);
    if (byUuid != null && byUuid.isNotEmpty) return byUuid;
    if (pairingCode != null && pairingCode.isNotEmpty) {
      return _db.getPairingAssignmentReferenceKey(pairingCode);
    }
    return null;
  }
}
