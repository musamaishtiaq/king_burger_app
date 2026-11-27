import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_prefs.dart';
import '../widgets/dbHelper.dart';

/// Persistent store/ops settings in SQLite [app_settings] (not SharedPreferences).
class AppSettingsService {
  AppSettingsService._();

  static final AppSettingsService instance = AppSettingsService._();

  final DbHelper _db = DbHelper();

  Future<String?> getString(String key) => _db.getAppSetting(key);

  Future<void> setString(String key, String value) =>
      _db.setAppSetting(key, value);

  Future<void> remove(String key) => _db.setAppSetting(key, null);

  Future<bool> getBool(String key, {required bool defaultValue}) async {
    final raw = await _db.getAppSetting(key);
    if (raw == null) return defaultValue;
    if (raw == '1' || raw.toLowerCase() == 'true') return true;
    if (raw == '0' || raw.toLowerCase() == 'false') return false;
    return defaultValue;
  }

  Future<void> setBool(String key, bool value) =>
      _db.setAppSetting(key, value ? '1' : '0');

  Future<int> getInt(String key, {required int defaultValue}) async {
    final raw = await _db.getAppSetting(key);
    if (raw == null) return defaultValue;
    return int.tryParse(raw) ?? defaultValue;
  }

  Future<void> setInt(String key, int value) =>
      _db.setAppSetting(key, value.toString());

  /// Copies operational SharedPreferences into [app_settings] once, then
  /// removes those keys from prefs so SQLite is the only source of truth.
  Future<void> migrateFromSharedPreferencesIfNeeded() async {
    // Ensure DB (and v16 migration) is open before reading settings.
    await _db.database;

    final prefs = await SharedPreferences.getInstance();
    final already = await getString(AppPrefs.settingsMigratedToDb);

    if (already != '1') {
      final existing = await _db.getAllAppSettings();

      for (final key in AppPrefs.operationalKeys) {
        if (existing.containsKey(key)) continue;
        if (!prefs.containsKey(key)) continue;

        final value = prefs.get(key);
        if (value == null) continue;

        if (value is bool) {
          await setBool(key, value);
        } else if (value is int) {
          await setInt(key, value);
        } else if (value is double) {
          await setString(key, value.toString());
        } else {
          await setString(key, value.toString());
        }
      }

      await setString(AppPrefs.settingsMigratedToDb, '1');
    }

    for (final key in AppPrefs.operationalKeys) {
      await prefs.remove(key);
    }
  }
}
