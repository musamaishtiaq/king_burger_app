import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/subscription/billing_models.dart';
import 'package:king_burger_app/utils/subscription_format.dart';

void main() {
  group('UsageBillingModel', () {
    test('fromApi maps known values', () {
      expect(UsageBillingModel.fromApi('per_order'), UsageBillingModel.perOrder);
      expect(
        UsageBillingModel.fromApi('sales_percent'),
        UsageBillingModel.salesPercent,
      );
    });

    test('fromApi returns null for unknown', () {
      expect(UsageBillingModel.fromApi('invalid'), isNull);
      expect(UsageBillingModel.fromApi(null), isNull);
    });
  });

  group('PricingCatalog', () {
    test('fromJson parses catalog from API', () {
      final catalog = PricingCatalog.fromJson({
        'fixedDevicePricing': {
          'summary': 'Primary free · 1st secondary free',
          'additionalSecondaryFee': 500,
        },
        'usageOptions': [
          {
            'usageBillingModel': 'per_order',
            'label': 'Per order',
            'description': 'Rs. 1 per synced order',
            'onDemandMinimum': 1000,
          },
        ],
      });

      expect(catalog.fixedPricingSummary, contains('Primary free'));
      expect(catalog.usageOptions, hasLength(1));
      expect(catalog.usageOptions.first.label, 'Per order');
    });
  });

  group('ShopPricingPlan', () {
    test('fromJson parses server-managed rates', () {
      final plan = ShopPricingPlan.fromJson({
        'usageBillingModel': 'sales_percent',
        'onDemandMinimum': 1000,
        'salesPercentRate': 0.015,
        'additionalSecondaryFee': 600,
        'fixedPricingSummary': 'Custom summary',
        'usagePricingSummary': '1.5% of sales',
      });

      expect(plan.usageBillingModel, UsageBillingModel.salesPercent);
      expect(plan.salesPercentRate, 0.015);
      expect(plan.additionalSecondaryFee, 600);
      expect(plan.fixedPricingSummary, 'Custom summary');
    });
  });

  group('SubscriptionOverview', () {
    test('fromJson parses overview with period and lifecycle', () {
      final overview = SubscriptionOverview.fromJson({
        'subscriptionStatus': 'active',
        'shopName': 'Test Shop',
        'pricingPlan': {
          'usageBillingModel': 'per_order',
          'onDemandMinimum': 1000,
          'perOrderRate': 2,
          'primaryDeviceFee': 0,
          'includedSecondaryCount': 1,
          'additionalSecondaryFee': 500,
          'lcdDeviceFee': 500,
        },
        'currentPeriod': {
          'periodId': 'p1',
          'periodStart': '2026-06-01',
          'periodEnd': '2026-06-30',
          'status': 'open',
          'totalCharge': 1500,
        },
        'periodLifecycle': {
          'phase': 'before_period_end',
          'daysRemaining': 5,
          'message': 'Period closes in 5 days',
        },
        'recentPeriods': [],
      });

      expect(overview.isSubscriptionActive, isTrue);
      expect(overview.pricingPlan.perOrderRate, 2);
      expect(overview.currentPeriod?.status, SubscriptionPeriodStatus.open);
      expect(overview.lifecycle?.daysRemaining, 5);
    });
  });

  group('SubscriptionPeriodRecord', () {
    test('fromJson parses closed paid period', () {
      final period = SubscriptionPeriodRecord.fromJson({
        'periodId': 'p0',
        'periodStart': '2026-05-01',
        'periodEnd': '2026-05-31',
        'status': 'paid',
        'fixedDeviceCharge': 500,
        'onDemandCharge': 1200,
        'totalCharge': 1700,
        'paidAtUtc': '2026-06-02T00:00:00Z',
      });

      expect(period.status, SubscriptionPeriodStatus.paid);
      expect(period.totalCharge, 1700);
      expect(period.paidAtUtc, isNotNull);
    });
  });

  group('SubscriptionFormat', () {
    test('money formats PKR integers', () {
      expect(SubscriptionFormat.money(1500), 'Rs. 1500');
    });
  });
}
