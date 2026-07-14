import 'package:flutter/foundation.dart';

/// REST + SignalR base URLs. Override in debug via SharedPreferences if needed.
class ApiConfig {
  ApiConfig._();

  /// Default from [KingBurgerApi.http] — ASP.NET dev certificate on localhost.
  static const String defaultHost = 'https://desktop-63que3e.tailb8b727.ts.net/';

  static String _baseUrl = defaultHost;

  static String get baseUrl => _baseUrl;

  static String get apiRoot => '$_baseUrl/api/v1';

  /// Per-request HTTP timeout. Prevents Secondary menu sync from spinning forever
  /// when the API hangs (e.g. EF transient failure on GET /menu).
  static const Duration requestTimeout = Duration(seconds: 15);

  static String get signalRHubUrl {
    final wsBase = _baseUrl
        .replaceFirst('https://', 'wss://')
        .replaceFirst('http://', 'ws://');
    return '$wsBase/hubs/shop';
  }

  /// Android emulator maps host machine localhost to 10.0.2.2.
  static String hostForPlatform({required bool isAndroid}) {
    if (!kDebugMode) return defaultHost;
    if (isAndroid && defaultHost.contains('localhost')) {
      return defaultHost.replaceFirst('localhost', '10.0.2.2');
    }
    return defaultHost;
  }

  static void setBaseUrl(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    _baseUrl = trimmed.isEmpty ? defaultHost : trimmed;
  }
}
