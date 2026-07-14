import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_exception.dart';
import '../config/app_tier.dart';
import '../models/auth/auth_models.dart';
import '../models/device/app_mode.dart';
import '../models/subscription/billing_models.dart';
import 'app_mode_service.dart';

/// Subscription tier and feature gates. Defaults to free until billing ships.
class AppSubscriptionService extends ChangeNotifier {
  AppSubscriptionService._();

  static final AppSubscriptionService instance = AppSubscriptionService._();

  static const String _devSimulateKey = 'devSimulateSubscription';
  static const _apiSubscriptionKey = 'api_subscription_status';
  static const String _usageBillingModelKey = 'api_usage_billing_model';
  static const String _subscriptionBlockCodeKey = 'api_subscription_block_code';

  AppTier _tier = AppTier.free;
  bool _loaded = false;
  String? _shopName;
  UsageBillingModel? _usageBillingModel;
  bool _devSimulateEnabled = false;
  bool _apiSubscriptionActive = false;
  String? _subscriptionBlockCode;

  AppTier get tier => _tier;
  bool get isLoaded => _loaded;
  bool get isSubscribed => _tier == AppTier.subscribed;
  String? get shopName => _shopName;
  UsageBillingModel? get usageBillingModel => _usageBillingModel;
  bool get hasApiSubscriptionFromLogin => _apiSubscriptionActive;
  String? get subscriptionBlockCode => _subscriptionBlockCode;

  bool get isSubscriptionExpired =>
      _subscriptionStatus == 'expired' ||
      _subscriptionBlockCode == 'SUBSCRIPTION_EXPIRED';

  bool get isSubscriptionSuspended =>
      _subscriptionStatus == 'suspended' ||
      _subscriptionBlockCode == 'SUBSCRIPTION_SUSPENDED';

  bool get isSubscriptionInGrace =>
      _subscriptionBlockCode == 'SUBSCRIPTION_IN_GRACE';

  String _subscriptionStatus = 'expired';

  /// Debug simulate without a real login — skip owner auth gate (local testing).
  bool get skipsOwnerLoginGate =>
      kDebugMode && _devSimulateEnabled && !_apiSubscriptionActive;

  /// Use cloud API for device pairing (not same-device local DB stub).
  bool get useCloudPairing {
    if (skipsOwnerLoginGate) return false;
    final mode = AppModeService.instance.appMode;
    if (mode == AppMode.secondary || mode == AppMode.display) return true;
    return isSubscribed;
  }

  bool get canUseSecondary => isSubscribed;
  bool get canUseDisplayBoard => isSubscribed;
  bool get canUseCloudSync =>
      isSubscribed && !isSubscriptionExpired && !isSubscriptionSuspended;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _devSimulateEnabled = prefs.getBool(_devSimulateKey) ?? false;
    _shopName = prefs.getString('api_shop_name');
    _usageBillingModel = UsageBillingModel.fromApi(
      prefs.getString(_usageBillingModelKey),
    );
    final status = prefs.getString(_apiSubscriptionKey)?.toLowerCase();
    _subscriptionStatus = status ?? 'expired';
    _subscriptionBlockCode = prefs.getString(_subscriptionBlockCodeKey);
    _apiSubscriptionActive = status == 'active' || status == 'trial';
    _tier = _resolveTier(prefs);
    _loaded = true;
    notifyListeners();
  }

  AppTier _resolveTier(SharedPreferences prefs) {
    if (kDebugMode && (prefs.getBool(_devSimulateKey) ?? false)) {
      return AppTier.subscribed;
    }
    final status = prefs.getString(_apiSubscriptionKey)?.toLowerCase();
    if (status == 'active' || status == 'trial') {
      return AppTier.subscribed;
    }
    return AppTier.free;
  }

  Future<void> applyFromShopProfile(ShopProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    _subscriptionStatus = profile.subscriptionStatus.toLowerCase();
    await prefs.setString(_apiSubscriptionKey, profile.subscriptionStatus);
    await prefs.setString('api_shop_name', profile.name);
    if (profile.isSubscriptionActive) {
      _subscriptionBlockCode = null;
      await prefs.remove(_subscriptionBlockCodeKey);
    }
    if (profile.usageBillingModel != null) {
      await prefs.setString(
        _usageBillingModelKey,
        profile.usageBillingModel!.apiValue,
      );
      _usageBillingModel = profile.usageBillingModel;
    }
    _shopName = profile.name;
    _apiSubscriptionActive = profile.isSubscriptionActive;
    _tier = _resolveTier(prefs);
    notifyListeners();
  }

  Future<void> saveUsageBillingModel(UsageBillingModel model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_usageBillingModelKey, model.apiValue);
    _usageBillingModel = model;
    notifyListeners();
  }

  Future<void> applyFromSubscriptionOverview(SubscriptionOverview overview) async {
    final prefs = await SharedPreferences.getInstance();
    _subscriptionStatus = overview.subscriptionStatus.toLowerCase();
    await prefs.setString(_apiSubscriptionKey, overview.subscriptionStatus);
    if (overview.shopName != null && overview.shopName!.isNotEmpty) {
      await prefs.setString('api_shop_name', overview.shopName!);
      _shopName = overview.shopName;
    }
    if (overview.isSubscriptionActive) {
      _subscriptionBlockCode = null;
      await prefs.remove(_subscriptionBlockCodeKey);
    }
    _usageBillingModel = overview.pricingPlan.usageBillingModel;
    await prefs.setString(
      _usageBillingModelKey,
      overview.pricingPlan.usageBillingModel.apiValue,
    );
    _apiSubscriptionActive = overview.isSubscriptionActive;
    _tier = _resolveTier(prefs);
    notifyListeners();
  }

  /// Stop gated sync when API returns subscription block codes (§11).
  Future<void> applySubscriptionBlock(ApiException exception) async {
    if (!exception.blocksCloudSync) return;
    final prefs = await SharedPreferences.getInstance();
    _subscriptionBlockCode = exception.code;
    await prefs.setString(_subscriptionBlockCodeKey, exception.code ?? '');
    if (exception.isSubscriptionExpired) {
      _subscriptionStatus = 'expired';
      await prefs.setString(_apiSubscriptionKey, 'expired');
    } else if (exception.isSubscriptionSuspended) {
      _subscriptionStatus = 'suspended';
      await prefs.setString(_apiSubscriptionKey, 'suspended');
    }
    _apiSubscriptionActive = false;
    _tier = _resolveTier(prefs);
    notifyListeners();
  }

  Future<void> clearApiSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_apiSubscriptionKey);
    await prefs.remove('api_shop_name');
    await prefs.remove(_usageBillingModelKey);
    await prefs.remove(_subscriptionBlockCodeKey);
    _shopName = null;
    _usageBillingModel = null;
    _subscriptionBlockCode = null;
    _subscriptionStatus = 'expired';
    _apiSubscriptionActive = false;
    _tier = _resolveTier(prefs);
    notifyListeners();
  }

  /// After Secondary/Display pair — shop is active on the server.
  Future<void> applyFromDevicePair({
    required String shopName,
    String subscriptionStatus = 'active',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiSubscriptionKey, subscriptionStatus);
    await prefs.setString('api_shop_name', shopName);
    _shopName = shopName;
    _apiSubscriptionActive =
        subscriptionStatus.toLowerCase() == 'active' ||
        subscriptionStatus.toLowerCase() == 'trial';
    _tier = _resolveTier(prefs);
    notifyListeners();
  }

  /// Debug-only toggle to exercise subscription flows before billing exists.
  Future<void> setDevSimulateSubscription(bool enabled) async {
    if (!kDebugMode) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_devSimulateKey, enabled);
    _devSimulateEnabled = enabled;
    _tier = _resolveTier(prefs);
    notifyListeners();
  }

  Future<bool> devSimulateSubscriptionEnabled() async {
    if (!kDebugMode) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_devSimulateKey) ?? false;
  }
}
