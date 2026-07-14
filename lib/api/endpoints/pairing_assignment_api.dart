import '../api_client.dart';

/// Optional cloud assignment so a Secondary/Display tablet can fetch its reference key.
class PairingAssignmentApi {
  PairingAssignmentApi(this._client);

  final ApiClient _client;

  Future<void> assign({
    required String deviceUuid,
    required String referenceKey,
  }) async {
    await _client.postJson(
      'devices/pairing-assignment',
      body: {
        'deviceUuid': deviceUuid,
        'referenceKey': referenceKey.trim().toUpperCase(),
      },
    );
  }

  Future<String?> fetchReferenceKey(String deviceUuid) async {
    try {
      return await _client.requestData(
        () => _client.getJson(
          'devices/pairing-reference',
          query: {'deviceUuid': deviceUuid},
          auth: false,
        ),
        (json) => json['referenceKey']?.toString().trim().toUpperCase(),
      );
    } catch (_) {
      return null;
    }
  }
}
