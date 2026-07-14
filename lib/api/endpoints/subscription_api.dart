import '../api_client.dart';
import '../../models/subscription/billing_models.dart';

class SubscriptionApi {
  SubscriptionApi(this._client);

  final ApiClient _client;

  /// Public catalog for registration UI — no auth.
  Future<PricingCatalog> getPricingCatalog() async {
    return _client.requestData(
      () => _client.getJson('subscription/pricing-catalog', auth: false),
      PricingCatalog.fromJson,
    );
  }

  /// Full subscription + pricing + current period — owner JWT.
  Future<SubscriptionOverview> getSubscriptionOverview() async {
    return _client.requestData(
      () => _client.getJson('shops/me/subscription'),
      SubscriptionOverview.fromJson,
    );
  }

  /// Live meters for current open period — owner JWT.
  Future<SubscriptionBillingSummary> getBillingSummary() async {
    return _client.requestData(
      () => _client.getJson('shops/me/subscription/billing'),
      SubscriptionBillingSummary.fromJson,
    );
  }

  /// Monthly period history — owner JWT.
  Future<List<SubscriptionPeriodRecord>> getSubscriptionPeriods({
    int limit = 12,
  }) async {
    return _client.requestData(
      () => _client.getJson(
        'shops/me/subscription/periods',
        query: {'limit': '$limit'},
      ),
      (json) {
        final items = json['items'] ?? json['periods'] ?? json;
        if (items is! List) return <SubscriptionPeriodRecord>[];
        return items
            .whereType<Map<String, dynamic>>()
            .map(SubscriptionPeriodRecord.fromJson)
            .toList();
      },
    );
  }
}
