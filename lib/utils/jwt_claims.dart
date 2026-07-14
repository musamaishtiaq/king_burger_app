import 'dart:convert';

/// Reads unverified JWT payload claims (no signature check — client-side hints only).
class JwtClaims {
  JwtClaims._();

  static Map<String, dynamic>? decodePayload(String token) {
    final parts = token.split('.');
    if (parts.length < 2) return null;

    try {
      var payload = parts[1];
      switch (payload.length % 4) {
        case 0:
          break;
        case 2:
          payload += '==';
          break;
        case 3:
          payload += '=';
          break;
        default:
          return null;
      }
      payload = payload.replaceAll('-', '+').replaceAll('_', '/');
      final decoded = utf8.decode(base64.decode(payload));
      final json = jsonDecode(decoded);
      if (json is Map<String, dynamic>) return json;
      if (json is Map) {
        return json.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {}
    return null;
  }

  static String? claim(String token, String name) {
    final payload = decodePayload(token);
    if (payload == null) return null;
    final value = payload[name]?.toString();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  /// LCD config row id for GET /display-board — not the paired tablet registration id.
  static String? lcdDeviceId(String token) {
    for (final key in ['lcdDeviceId', 'lcdConfigId', 'linkedLcdDeviceId']) {
      final value = claim(token, key);
      if (value != null) return value;
    }
    return null;
  }

  static String? pairedRegistrationDeviceId(String token) =>
      claim(token, 'deviceId');
}
