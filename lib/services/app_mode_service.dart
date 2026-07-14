import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/device/app_mode.dart';
import '../models/device/app_mode_config.dart';
import '../widgets/dbHelper.dart';

/// Persists which operational mode this installation runs in (subscription only).
class AppModeService extends ChangeNotifier {
  AppModeService._();

  static final AppModeService instance = AppModeService._();

  static const String _deviceUuidKey = 'device_uuid';

  final DbHelper _db = DbHelper();
  AppModeConfig? _config;
  bool _loaded = false;

  AppModeConfig? get config => _config;
  bool get isLoaded => _loaded;
  AppMode get appMode => _config?.appMode ?? AppMode.none;
  bool get isConfigured => _config?.isConfigured ?? false;
  String get deviceUuid => _config?.deviceUuid ?? '';
  int? get pairedLcdLocalId => _config?.pairedLcdLocalId;
  String? get pairedLcdServerDeviceId => _config?.pairedLcdServerDeviceId;
  String? get secondaryPairingRefKey => _config?.secondaryPairingRefKey;
  String? get secondaryIdentifierLetter => _config?.secondaryIdentifierLetter;
  int? get pairedSecondaryLocalId => _config?.pairedSecondaryLocalId;
  String? get pairedSecondaryAccountId => _config?.pairedSecondaryAccountId;

  bool get isSecondaryPaired =>
      secondaryPairingRefKey != null && secondaryPairingRefKey!.isNotEmpty;

  Future<void> load() async {
    final uuid = await _getOrCreateDeviceUuid();
    var stored = await _db.getAppModeConfig();

    if (stored == null) {
      stored = AppModeConfig(
        deviceUuid: uuid,
        appMode: AppMode.none,
        isConfigured: false,
      );
      await _db.saveAppModeConfig(stored);
    } else if (stored.deviceUuid != uuid) {
      stored = stored.copyWith(deviceUuid: uuid);
      await _db.saveAppModeConfig(stored);
    }

    _config = stored;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setMode(AppMode mode) async {
    final current = _config;
    if (current == null) return;

    var updated = current.copyWith(
      appMode: mode,
      isConfigured: mode != AppMode.none,
    );

    if (mode != AppMode.display) {
      updated = updated.copyWith(clearLcdPairing: true);
    }
    if (mode != AppMode.secondary) {
      updated = updated.copyWith(clearSecondaryPairing: true);
    }

    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> clearMode() async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(
      appMode: AppMode.none,
      isConfigured: false,
      primaryRefKey: null,
      authToken: null,
      shopId: null,
      clearLcdPairing: true,
      clearSecondaryPairing: true,
    );
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> setPairedLcd({
    required int localId,
    String? serverDeviceId,
  }) async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(
      pairedLcdLocalId: localId,
      pairedLcdServerDeviceId: serverDeviceId,
    );
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> clearPairedLcd() async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(clearLcdPairing: true);
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> setSecondaryPairing({
    required String referenceKey,
    String? identifierLetter,
    int? pairedSecondaryLocalId,
    String? pairedSecondaryAccountId,
  }) async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(
      secondaryPairingRefKey: referenceKey.trim().toUpperCase(),
      secondaryIdentifierLetter: identifierLetter?.trim().toUpperCase(),
      pairedSecondaryLocalId: pairedSecondaryLocalId,
      pairedSecondaryAccountId: pairedSecondaryAccountId,
    );
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> clearSecondaryPairing() async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(clearSecondaryPairing: true);
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> setPrimaryAuth({
    required String accessToken,
    required String shopId,
  }) async {
    await setShopCredentials(accessToken: accessToken, shopId: shopId);
  }

  Future<void> setShopCredentials({
    required String accessToken,
    required String shopId,
  }) async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(
      authToken: accessToken,
      shopId: shopId,
    );
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<void> clearPrimaryAuth() async {
    final current = _config;
    if (current == null) return;

    final updated = current.copyWith(authToken: null, shopId: null);
    await _db.saveAppModeConfig(updated);
    _config = updated;
    notifyListeners();
  }

  Future<String> _getOrCreateDeviceUuid() async {
    final prefs = await SharedPreferences.getInstance();
    var uuid = prefs.getString(_deviceUuidKey);
    if (uuid != null && uuid.isNotEmpty) return uuid;

    uuid = generateUuidV4();
    await prefs.setString(_deviceUuidKey, uuid);
    return uuid;
  }

  static String generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    String hex(int value) => value.toRadixString(16).padLeft(2, '0');
    return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
        '${hex(bytes[4])}${hex(bytes[5])}-'
        '${hex(bytes[6])}${hex(bytes[7])}-'
        '${hex(bytes[8])}${hex(bytes[9])}-'
        '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
  }
}
