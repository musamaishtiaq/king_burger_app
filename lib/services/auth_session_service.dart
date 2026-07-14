import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth/auth_models.dart';
import '../models/device/app_mode.dart';
import 'app_mode_service.dart';

enum AuthTokenKind { owner, device }

/// Persists JWT tokens for owner login and device pairing.
class AuthSessionService extends ChangeNotifier {
  AuthSessionService._();

  static final AuthSessionService instance = AuthSessionService._();

  static const _ownerAccessKey = 'api_owner_access_token';
  static const _ownerRefreshKey = 'api_owner_refresh_token';
  static const _deviceAccessKey = 'api_device_access_token';
  static const _deviceRefreshKey = 'api_device_refresh_token';
  static const _shopIdKey = 'api_shop_id';
  static const _tokenKindKey = 'api_token_kind';

  String? _ownerAccessToken;
  String? _ownerRefreshToken;
  String? _deviceAccessToken;
  String? _deviceRefreshToken;
  String? _shopId;
  AuthTokenKind? _activeKind;
  bool _loaded = false;

  bool get isLoaded => _loaded;
  String? get shopId => _shopId;
  AuthTokenKind? get activeKind => _activeKind;

  String? get bearerToken {
    if (_activeKind == AuthTokenKind.device) {
      return _deviceAccessToken;
    }
    return _ownerAccessToken;
  }

  String? get refreshToken {
    if (_activeKind == AuthTokenKind.device) {
      return _deviceRefreshToken;
    }
    return _ownerRefreshToken;
  }

  bool get hasOwnerSession =>
      _ownerAccessToken != null && _ownerAccessToken!.isNotEmpty;

  bool get hasDeviceSession =>
      _deviceAccessToken != null && _deviceAccessToken!.isNotEmpty;

  bool get isAuthenticated => bearerToken != null && bearerToken!.isNotEmpty;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _ownerAccessToken = prefs.getString(_ownerAccessKey);
    _ownerRefreshToken = prefs.getString(_ownerRefreshKey);
    _deviceAccessToken = prefs.getString(_deviceAccessKey);
    _deviceRefreshToken = prefs.getString(_deviceRefreshKey);
    _shopId = prefs.getString(_shopIdKey);

    final kindRaw = prefs.getString(_tokenKindKey);
    _activeKind = kindRaw == 'device'
        ? AuthTokenKind.device
        : (kindRaw == 'owner' ? AuthTokenKind.owner : null);

    _pickActiveKindIfNeeded();
    _loaded = true;
    notifyListeners();
  }

  void _pickActiveKindIfNeeded() {
    if (_activeKind != null) return;
    if (hasOwnerSession) {
      _activeKind = AuthTokenKind.owner;
    } else if (hasDeviceSession) {
      _activeKind = AuthTokenKind.device;
    }
  }

  Future<void> saveOwnerSession(AuthSession session) async {
    _ownerAccessToken = session.accessToken;
    _ownerRefreshToken = session.refreshToken;
    _shopId = session.shopId;
    _activeKind = AuthTokenKind.owner;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ownerAccessKey, session.accessToken);
    await prefs.setString(_ownerRefreshKey, session.refreshToken);
    await prefs.setString(_shopIdKey, session.shopId);
    await prefs.setString(_tokenKindKey, 'owner');

    await _mirrorToAppModeConfig(
      token: session.accessToken,
      shopId: session.shopId,
    );
    notifyListeners();
  }

  Future<void> saveDeviceSession(DevicePairSession session) async {
    _deviceAccessToken = session.deviceToken;
    _deviceRefreshToken = session.refreshToken;
    _shopId = session.shopId;
    _activeKind = AuthTokenKind.device;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceAccessKey, session.deviceToken);
    await prefs.setString(_deviceRefreshKey, session.refreshToken);
    await prefs.setString(_shopIdKey, session.shopId);
    await prefs.setString(_tokenKindKey, 'device');

    await _mirrorToAppModeConfig(
      token: session.deviceToken,
      shopId: session.shopId,
    );
    notifyListeners();
  }

  Future<void> updateAccessToken(String accessToken) async {
    final prefs = await SharedPreferences.getInstance();
    if (_activeKind == AuthTokenKind.device) {
      _deviceAccessToken = accessToken;
      await prefs.setString(_deviceAccessKey, accessToken);
    } else {
      _ownerAccessToken = accessToken;
      await prefs.setString(_ownerAccessKey, accessToken);
    }
    await _mirrorToAppModeConfig(token: accessToken, shopId: _shopId);
    notifyListeners();
  }

  Future<void> applyRefreshResult(AuthSession session) async {
    if (session.accessToken.isEmpty) return;
    await updateAccessToken(session.accessToken);
    if (session.refreshToken.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    if (_activeKind == AuthTokenKind.device) {
      _deviceRefreshToken = session.refreshToken;
      await prefs.setString(_deviceRefreshKey, session.refreshToken);
    } else {
      _ownerRefreshToken = session.refreshToken;
      await prefs.setString(_ownerRefreshKey, session.refreshToken);
    }
  }

  Future<void> clearAll() async {
    _ownerAccessToken = null;
    _ownerRefreshToken = null;
    _deviceAccessToken = null;
    _deviceRefreshToken = null;
    _shopId = null;
    _activeKind = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_ownerAccessKey);
    await prefs.remove(_ownerRefreshKey);
    await prefs.remove(_deviceAccessKey);
    await prefs.remove(_deviceRefreshKey);
    await prefs.remove(_shopIdKey);
    await prefs.remove(_tokenKindKey);

    await _mirrorToAppModeConfig(clear: true);
    notifyListeners();
  }

  Future<void> clearDeviceSession() async {
    _deviceAccessToken = null;
    _deviceRefreshToken = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_deviceAccessKey);
    await prefs.remove(_deviceRefreshKey);

    if (_activeKind == AuthTokenKind.device) {
      _activeKind = hasOwnerSession ? AuthTokenKind.owner : null;
      await prefs.setString(
        _tokenKindKey,
        _activeKind == AuthTokenKind.owner ? 'owner' : '',
      );
    }
    notifyListeners();
  }

  Future<void> useOwnerTokenForRequests() async {
    if (!hasOwnerSession) return;
    _activeKind = AuthTokenKind.owner;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKindKey, 'owner');
    notifyListeners();
  }

  Future<void> useDeviceTokenForRequests() async {
    if (!hasDeviceSession) return;
    _activeKind = AuthTokenKind.device;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKindKey, 'device');
    notifyListeners();
  }

  Future<void> _mirrorToAppModeConfig({
    String? token,
    String? shopId,
    bool clear = false,
  }) async {
    final mode = AppModeService.instance;
    final config = mode.config;
    if (config == null) return;

    if (clear) {
      if (config.appMode == AppMode.primary) {
        await mode.clearPrimaryAuth();
      }
      return;
    }

    if (token == null || shopId == null) return;

    switch (config.appMode) {
      case AppMode.primary:
      case AppMode.secondary:
      case AppMode.display:
        await mode.setShopCredentials(accessToken: token, shopId: shopId);
      case AppMode.none:
        break;
    }
  }
}
