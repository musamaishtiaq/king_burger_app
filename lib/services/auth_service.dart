import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/endpoints/auth_api.dart';
import '../api/endpoints/shops_api.dart';
import '../api/endpoints/subscription_api.dart';
import '../models/auth/auth_models.dart';
import '../models/device/app_mode.dart';
import '../models/subscription/billing_models.dart';
import 'app_mode_service.dart';
import 'app_subscription_service.dart';
import 'auth_session_service.dart';
import 'sync_manager.dart';
import 'menu_sync_service.dart';

/// Login, register, logout, and shop profile sync for Primary (owner) auth.
class AuthService extends ChangeNotifier {
  AuthService._();

  static final AuthService instance = AuthService._();

  final AuthApi _authApi = AuthApi(ApiClient.instance);
  final ShopsApi _shopsApi = ShopsApi(ApiClient.instance);
  final SubscriptionApi _subscriptionApi = SubscriptionApi(ApiClient.instance);

  bool _busy = false;
  String? _lastError;

  bool get isBusy => _busy;
  String? get lastError => _lastError;

  /// Owner sign-in is required only on Primary devices.
  bool needsOwnerLoginForLaunch({
    required bool isSubscribed,
    required AppMode appMode,
  }) {
    if (appMode != AppMode.primary) return false;
    if (AppSubscriptionService.instance.skipsOwnerLoginGate) return false;
    return !AuthSessionService.instance.hasOwnerSession;
  }

  Future<void> login({required String email, required String password}) async {
    await _runAuth(() async {
      final session = await _authApi.login(
        LoginRequest(email: email.trim(), password: password),
      );
      await AuthSessionService.instance.saveOwnerSession(session);
      await _syncShopProfile();
    });
  }

  Future<void> register({
    required String shopName,
    required String ownerName,
    required String email,
    required String password,
    required UsageBillingModel usageBillingModel,
    String? phone,
  }) async {
    await _runAuth(() async {
      final session = await _authApi.register(
        RegisterRequest(
          shopName: shopName.trim(),
          ownerName: ownerName.trim(),
          email: email.trim(),
          password: password,
          usageBillingModel: usageBillingModel,
          phone: phone?.trim(),
        ),
      );
      await AuthSessionService.instance.saveOwnerSession(session);
      await AppSubscriptionService.instance.saveUsageBillingModel(
        usageBillingModel,
      );
      await _syncShopProfile();
    });
  }

  Future<void> refreshShopProfile() async {
    if (!AuthSessionService.instance.hasOwnerSession) return;
    await _syncShopProfile();
  }

  Future<void> logout() async {
    await AuthSessionService.instance.clearAll();
    await AppSubscriptionService.instance.clearApiSubscription();
    await AppModeService.instance.clearPrimaryAuth();
    notifyListeners();
  }

  Future<void> _syncShopProfile() async {
    await AuthSessionService.instance.useOwnerTokenForRequests();
    final shop = await _shopsApi.getMyShop();
    await AppSubscriptionService.instance.applyFromShopProfile(shop);
    try {
      final overview = await _subscriptionApi.getSubscriptionOverview();
      await AppSubscriptionService.instance.applyFromSubscriptionOverview(
        overview,
      );
    } catch (_) {
      // Subscription detail is optional on first login if endpoint unavailable.
    }
    await AppModeService.instance.setPrimaryAuth(
      accessToken: AuthSessionService.instance.bearerToken ?? '',
      shopId: shop.shopId,
    );
    SyncManager.instance.start();
    await MenuSyncService.instance.syncMenuAfterAuth();
  }

  Future<void> _runAuth(Future<void> Function() action) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await action();
    } on ApiException catch (e) {
      _lastError = e.message;
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
