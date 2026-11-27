import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_settings_service.dart';
import 'app_prefs.dart';

/// Persists and broadcasts app light/dark mode from Printer Settings.
class AppThemeController extends ChangeNotifier {
  AppThemeController._();

  static final AppThemeController instance = AppThemeController._();

  static const String prefKey = AppPrefs.appThemeMode;
  static const String modeLight = 'light';
  static const String modeDark = 'dark';

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  String get storedMode =>
      _themeMode == ThemeMode.dark ? modeDark : modeLight;

  Future<void> load() async {
    final settings = AppSettingsService.instance;
    final raw = await settings.getString(prefKey) ?? modeLight;
    _applyModeString(raw, notify: false);
    _syncSystemChrome();
    notifyListeners();
  }

  Future<void> setModeString(String mode) async {
    final normalized = mode == modeDark ? modeDark : modeLight;
    await AppSettingsService.instance.setString(prefKey, normalized);
    _applyModeString(normalized);
  }

  void _applyModeString(String mode, {bool notify = true}) {
    _themeMode = mode == modeDark ? ThemeMode.dark : ThemeMode.light;
    _syncSystemChrome();
    if (notify) notifyListeners();
  }

  void _syncSystemChrome() {
    final isDark = _themeMode == ThemeMode.dark;
    SystemChrome.setSystemUIOverlayStyle(
      isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    );
  }
}
