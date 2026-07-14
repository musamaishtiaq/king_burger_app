/// On-demand usage billing model — values and labels come from API catalog.
enum UsageBillingModel {
  perOrder,
  salesPercent;

  String get apiValue {
    switch (this) {
      case UsageBillingModel.perOrder:
        return 'per_order';
      case UsageBillingModel.salesPercent:
        return 'sales_percent';
    }
  }

  String get label {
    switch (this) {
      case UsageBillingModel.perOrder:
        return 'Per order';
      case UsageBillingModel.salesPercent:
        return 'Sales percentage';
    }
  }

  static UsageBillingModel? fromApi(String? value) {
    switch (value?.toLowerCase()) {
      case 'per_order':
        return UsageBillingModel.perOrder;
      case 'sales_percent':
        return UsageBillingModel.salesPercent;
      default:
        return null;
    }
  }
}

enum SubscriptionPeriodStatus {
  open,
  closing,
  closed,
  invoiced,
  paid,
  overdue,
  expired;

  static SubscriptionPeriodStatus? fromApi(String? value) {
    switch (value?.toLowerCase()) {
      case 'open':
        return SubscriptionPeriodStatus.open;
      case 'closing':
        return SubscriptionPeriodStatus.closing;
      case 'closed':
        return SubscriptionPeriodStatus.closed;
      case 'invoiced':
        return SubscriptionPeriodStatus.invoiced;
      case 'paid':
        return SubscriptionPeriodStatus.paid;
      case 'overdue':
        return SubscriptionPeriodStatus.overdue;
      case 'expired':
        return SubscriptionPeriodStatus.expired;
      default:
        return null;
    }
  }

  String get label {
    switch (this) {
      case SubscriptionPeriodStatus.open:
        return 'Open';
      case SubscriptionPeriodStatus.closing:
        return 'Closing soon';
      case SubscriptionPeriodStatus.closed:
        return 'Closed';
      case SubscriptionPeriodStatus.invoiced:
        return 'Invoiced';
      case SubscriptionPeriodStatus.paid:
        return 'Paid';
      case SubscriptionPeriodStatus.overdue:
        return 'Overdue';
      case SubscriptionPeriodStatus.expired:
        return 'Expired';
    }
  }
}

enum SubscriptionLifecyclePhase {
  beforePeriodEnd,
  atPeriodEnd,
  gracePeriod,
  afterExpiry;

  static SubscriptionLifecyclePhase? fromApi(String? value) {
    switch (value?.toLowerCase()) {
      case 'before_period_end':
        return SubscriptionLifecyclePhase.beforePeriodEnd;
      case 'at_period_end':
        return SubscriptionLifecyclePhase.atPeriodEnd;
      case 'grace_period':
        return SubscriptionLifecyclePhase.gracePeriod;
      case 'after_expiry':
        return SubscriptionLifecyclePhase.afterExpiry;
      default:
        return null;
    }
  }
}

/// API-managed pricing for a shop (source of truth — mobile displays only).
class ShopPricingPlan {
  const ShopPricingPlan({
    required this.usageBillingModel,
    required this.onDemandMinimum,
    required this.primaryDeviceFee,
    required this.includedSecondaryCount,
    required this.additionalSecondaryFee,
    required this.lcdDeviceFee,
    this.perOrderRate,
    this.salesPercentRate,
    this.fixedPricingSummary,
    this.usagePricingSummary,
    this.currency = 'PKR',
    this.effectiveFromUtc,
  });

  final UsageBillingModel usageBillingModel;
  final double onDemandMinimum;
  final double primaryDeviceFee;
  final int includedSecondaryCount;
  final double additionalSecondaryFee;
  final double lcdDeviceFee;
  final double? perOrderRate;
  final double? salesPercentRate;
  final String? fixedPricingSummary;
  final String? usagePricingSummary;
  final String currency;
  final String? effectiveFromUtc;

  factory ShopPricingPlan.fromJson(Map<String, dynamic> json) {
    return ShopPricingPlan(
      usageBillingModel: UsageBillingModel.fromApi(
            json['usageBillingModel']?.toString(),
          ) ??
          UsageBillingModel.perOrder,
      onDemandMinimum: (json['onDemandMinimum'] as num?)?.toDouble() ?? 0,
      primaryDeviceFee: (json['primaryDeviceFee'] as num?)?.toDouble() ?? 0,
      includedSecondaryCount:
          (json['includedSecondaryCount'] as num?)?.toInt() ?? 1,
      additionalSecondaryFee:
          (json['additionalSecondaryFee'] as num?)?.toDouble() ?? 0,
      lcdDeviceFee: (json['lcdDeviceFee'] as num?)?.toDouble() ?? 0,
      perOrderRate: (json['perOrderRate'] as num?)?.toDouble(),
      salesPercentRate: (json['salesPercentRate'] as num?)?.toDouble(),
      fixedPricingSummary: json['fixedPricingSummary']?.toString(),
      usagePricingSummary: json['usagePricingSummary']?.toString(),
      currency: json['currency']?.toString() ?? 'PKR',
      effectiveFromUtc: json['effectiveFromUtc']?.toString(),
    );
  }
}

/// Registration catalog option — descriptions from API.
class UsageBillingCatalogOption {
  const UsageBillingCatalogOption({
    required this.usageBillingModel,
    required this.label,
    required this.description,
    this.onDemandMinimum,
    this.perOrderRateMin,
    this.perOrderRateMax,
    this.salesPercentRate,
  });

  final UsageBillingModel usageBillingModel;
  final String label;
  final String description;
  final double? onDemandMinimum;
  final double? perOrderRateMin;
  final double? perOrderRateMax;
  final double? salesPercentRate;

  factory UsageBillingCatalogOption.fromJson(Map<String, dynamic> json) {
    return UsageBillingCatalogOption(
      usageBillingModel: UsageBillingModel.fromApi(
            json['usageBillingModel']?.toString(),
          ) ??
          UsageBillingModel.perOrder,
      label: json['label']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      onDemandMinimum: (json['onDemandMinimum'] as num?)?.toDouble(),
      perOrderRateMin: (json['perOrderRateMin'] as num?)?.toDouble(),
      perOrderRateMax: (json['perOrderRateMax'] as num?)?.toDouble(),
      salesPercentRate: (json['salesPercentRate'] as num?)?.toDouble(),
    );
  }
}

class PricingCatalog {
  const PricingCatalog({
    required this.fixedPricingSummary,
    required this.usageOptions,
    this.primaryDeviceFee,
    this.includedSecondaryCount,
    this.additionalSecondaryFee,
    this.lcdDeviceFee,
    this.currency = 'PKR',
  });

  final String fixedPricingSummary;
  final List<UsageBillingCatalogOption> usageOptions;
  final double? primaryDeviceFee;
  final int? includedSecondaryCount;
  final double? additionalSecondaryFee;
  final double? lcdDeviceFee;
  final String currency;

  factory PricingCatalog.fromJson(Map<String, dynamic> json) {
    final fixed = json['fixedDevicePricing'];
    final options = json['usageOptions'];
    return PricingCatalog(
      fixedPricingSummary: fixed is Map
          ? fixed['summary']?.toString() ?? ''
          : json['fixedPricingSummary']?.toString() ?? '',
      usageOptions: options is List
          ? options
              .whereType<Map<String, dynamic>>()
              .map(UsageBillingCatalogOption.fromJson)
              .toList()
          : [],
      primaryDeviceFee: fixed is Map
          ? (fixed['primaryDeviceFee'] as num?)?.toDouble()
          : null,
      includedSecondaryCount: fixed is Map
          ? (fixed['includedSecondaryCount'] as num?)?.toInt()
          : null,
      additionalSecondaryFee: fixed is Map
          ? (fixed['additionalSecondaryFee'] as num?)?.toDouble()
          : null,
      lcdDeviceFee:
          fixed is Map ? (fixed['lcdDeviceFee'] as num?)?.toDouble() : null,
      currency: json['currency']?.toString() ?? 'PKR',
    );
  }
}

/// One monthly subscription period record (subscription_periods table).
class SubscriptionPeriodRecord {
  const SubscriptionPeriodRecord({
    required this.periodId,
    required this.periodStart,
    required this.periodEnd,
    required this.status,
    required this.fixedDeviceCharge,
    required this.onDemandCharge,
    required this.totalCharge,
    this.syncedOrderCount = 0,
    this.syncedSalesTotal = 0,
    this.onDemandMinimumApplied = false,
    this.currency = 'PKR',
    this.paidAtUtc,
  });

  final String periodId;
  final String periodStart;
  final String periodEnd;
  final SubscriptionPeriodStatus status;
  final double fixedDeviceCharge;
  final double onDemandCharge;
  final double totalCharge;
  final int syncedOrderCount;
  final double syncedSalesTotal;
  final bool onDemandMinimumApplied;
  final String currency;
  final String? paidAtUtc;

  factory SubscriptionPeriodRecord.fromJson(Map<String, dynamic> json) {
    return SubscriptionPeriodRecord(
      periodId: json['periodId']?.toString() ?? '',
      periodStart: json['periodStart']?.toString() ?? '',
      periodEnd: json['periodEnd']?.toString() ?? '',
      status: SubscriptionPeriodStatus.fromApi(json['status']?.toString()) ??
          SubscriptionPeriodStatus.open,
      fixedDeviceCharge:
          (json['fixedDeviceCharge'] as num?)?.toDouble() ?? 0,
      onDemandCharge: (json['onDemandCharge'] as num?)?.toDouble() ?? 0,
      totalCharge: (json['totalCharge'] as num?)?.toDouble() ?? 0,
      syncedOrderCount: (json['syncedOrderCount'] as num?)?.toInt() ?? 0,
      syncedSalesTotal: (json['syncedSalesTotal'] as num?)?.toDouble() ?? 0,
      onDemandMinimumApplied: json['onDemandMinimumApplied'] == true,
      currency: json['currency']?.toString() ?? 'PKR',
      paidAtUtc: json['paidAtUtc']?.toString(),
    );
  }
}

class SubscriptionLifecycleInfo {
  const SubscriptionLifecycleInfo({
    required this.phase,
    this.daysRemaining,
    this.message,
    this.graceDaysRemaining,
  });

  final SubscriptionLifecyclePhase phase;
  final int? daysRemaining;
  final String? message;
  final int? graceDaysRemaining;

  factory SubscriptionLifecycleInfo.fromJson(Map<String, dynamic> json) {
    return SubscriptionLifecycleInfo(
      phase: SubscriptionLifecyclePhase.fromApi(json['phase']?.toString()) ??
          SubscriptionLifecyclePhase.beforePeriodEnd,
      daysRemaining: (json['daysRemaining'] as num?)?.toInt(),
      message: json['message']?.toString(),
      graceDaysRemaining: (json['graceDaysRemaining'] as num?)?.toInt(),
    );
  }
}

/// Full subscription view for Primary manage screen — all data from API.
class SubscriptionOverview {
  const SubscriptionOverview({
    required this.subscriptionStatus,
    required this.pricingPlan,
    this.currentPeriod,
    this.recentPeriods = const [],
    this.lifecycle,
    this.shopName,
  });

  final String subscriptionStatus;
  final ShopPricingPlan pricingPlan;
  final SubscriptionPeriodRecord? currentPeriod;
  final List<SubscriptionPeriodRecord> recentPeriods;
  final SubscriptionLifecycleInfo? lifecycle;
  final String? shopName;

  bool get isSubscriptionActive {
    final s = subscriptionStatus.toLowerCase();
    return s == 'active' || s == 'trial';
  }

  factory SubscriptionOverview.fromJson(Map<String, dynamic> json) {
    final periods = json['recentPeriods'];
    final current = json['currentPeriod'];
    return SubscriptionOverview(
      subscriptionStatus: json['subscriptionStatus']?.toString() ?? 'expired',
      shopName: json['shopName']?.toString(),
      pricingPlan: ShopPricingPlan.fromJson(
        json['pricingPlan'] is Map<String, dynamic>
            ? json['pricingPlan'] as Map<String, dynamic>
            : {},
      ),
      currentPeriod: current is Map<String, dynamic>
          ? SubscriptionPeriodRecord.fromJson(current)
          : null,
      recentPeriods: periods is List
          ? periods
              .whereType<Map<String, dynamic>>()
              .map(SubscriptionPeriodRecord.fromJson)
              .toList()
          : [],
      lifecycle: json['periodLifecycle'] is Map<String, dynamic>
          ? SubscriptionLifecycleInfo.fromJson(
              json['periodLifecycle'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

/// Current-period billing detail (subset of overview / live meters).
class SubscriptionBillingSummary {
  const SubscriptionBillingSummary({
    required this.usageBillingModel,
    required this.billingPeriodStart,
    required this.billingPeriodEnd,
    required this.fixedDeviceCharge,
    required this.onDemandCharge,
    required this.totalEstimatedCharge,
    required this.secondaryDeviceCount,
    required this.billableSecondaryCount,
    required this.lcdDeviceCount,
    this.periodStatus,
    this.pricingPlan,
    this.syncedOrderCount = 0,
    this.syncedSalesTotal = 0,
    this.perOrderRateApplied,
    this.onDemandMinimumApplied = false,
    this.onDemandMinimum,
    this.currency = 'PKR',
    this.lifecycle,
  });

  final UsageBillingModel usageBillingModel;
  final String billingPeriodStart;
  final String billingPeriodEnd;
  final double fixedDeviceCharge;
  final double onDemandCharge;
  final double totalEstimatedCharge;
  final int secondaryDeviceCount;
  final int billableSecondaryCount;
  final int lcdDeviceCount;
  final SubscriptionPeriodStatus? periodStatus;
  final ShopPricingPlan? pricingPlan;
  final int syncedOrderCount;
  final double syncedSalesTotal;
  final double? perOrderRateApplied;
  final bool onDemandMinimumApplied;
  final double? onDemandMinimum;
  final String currency;
  final SubscriptionLifecycleInfo? lifecycle;

  factory SubscriptionBillingSummary.fromJson(Map<String, dynamic> json) {
    final model = UsageBillingModel.fromApi(
          json['usageBillingModel']?.toString(),
        ) ??
        UsageBillingModel.perOrder;

    return SubscriptionBillingSummary(
      usageBillingModel: model,
      billingPeriodStart: json['billingPeriodStart']?.toString() ?? '',
      billingPeriodEnd: json['billingPeriodEnd']?.toString() ?? '',
      fixedDeviceCharge:
          (json['fixedDeviceCharge'] as num?)?.toDouble() ?? 0,
      onDemandCharge: (json['onDemandCharge'] as num?)?.toDouble() ?? 0,
      totalEstimatedCharge:
          (json['totalEstimatedCharge'] as num?)?.toDouble() ?? 0,
      secondaryDeviceCount:
          (json['secondaryDeviceCount'] as num?)?.toInt() ?? 0,
      billableSecondaryCount:
          (json['billableSecondaryCount'] as num?)?.toInt() ?? 0,
      lcdDeviceCount: (json['lcdDeviceCount'] as num?)?.toInt() ?? 0,
      periodStatus: SubscriptionPeriodStatus.fromApi(
        json['periodStatus']?.toString(),
      ),
      pricingPlan: json['pricingPlan'] is Map<String, dynamic>
          ? ShopPricingPlan.fromJson(
              json['pricingPlan'] as Map<String, dynamic>,
            )
          : null,
      syncedOrderCount: (json['syncedOrderCount'] as num?)?.toInt() ?? 0,
      syncedSalesTotal: (json['syncedSalesTotal'] as num?)?.toDouble() ?? 0,
      perOrderRateApplied: (json['perOrderRateApplied'] as num?)?.toDouble(),
      onDemandMinimumApplied: json['onDemandMinimumApplied'] == true,
      onDemandMinimum: (json['onDemandMinimum'] as num?)?.toDouble(),
      currency: json['currency']?.toString() ?? 'PKR',
      lifecycle: json['periodLifecycle'] is Map<String, dynamic>
          ? SubscriptionLifecycleInfo.fromJson(
              json['periodLifecycle'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}
