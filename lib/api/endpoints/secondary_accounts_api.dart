import '../api_client.dart';
import '../../models/device/secondary_account.dart';

class SecondaryAccountsApi {
  SecondaryAccountsApi(this._client);

  final ApiClient _client;

  Future<List<SecondaryAccount>> list(String shopId) async {
    return _client.requestData(
      () => _client.getJson('shops/$shopId/secondary-accounts'),
      (json) {
        final items = json['items'] ?? json;
        if (items is! List) return <SecondaryAccount>[];
        return items
            .whereType<Map<String, dynamic>>()
            .map(SecondaryAccount.fromApiJson)
            .toList();
      },
    );
  }

  Future<SecondaryAccount> create({
    required String shopId,
    required String identifierLetter,
    String? label,
  }) async {
    return _client.requestData(
      () => _client.postJson(
        'shops/$shopId/secondary-accounts',
        body: {
          'identifierLetter': identifierLetter.trim().toUpperCase(),
          if (label != null && label.isNotEmpty) 'label': label,
        },
      ),
      SecondaryAccount.fromApiJson,
    );
  }

  Future<SecondaryAccount> update({
    required String shopId,
    required String accountId,
    required String identifierLetter,
    String? label,
    required bool isActive,
  }) async {
    return _client.requestData(
      () => _client.putJson(
        'shops/$shopId/secondary-accounts/$accountId',
        body: {
          'identifierLetter': identifierLetter.trim().toUpperCase(),
          if (label != null && label.isNotEmpty) 'label': label,
          'isActive': isActive,
        },
      ),
      SecondaryAccount.fromApiJson,
    );
  }

  Future<void> deactivate({
    required String shopId,
    required String accountId,
  }) async {
    await _client.deleteJson(
      'shops/$shopId/secondary-accounts/$accountId',
    );
  }
}
