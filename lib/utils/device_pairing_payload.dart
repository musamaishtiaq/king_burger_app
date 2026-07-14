import 'dart:convert';

import 'pairing_code_formatter.dart';

/// QR / deep-link pairing payloads per api_mobile_app_v1.md §5.3.
class DevicePairingPayload {
  DevicePairingPayload._();

  static const int version = 1;

  /// Parses a scanned QR or typed value for Primary link or Secondary pair flows.
  static String? extractScannedInput(String raw) {
    final referenceKey = extractReferenceKey(raw);
    if (referenceKey != null) return referenceKey;

    final advertisement = parseDeviceAdvertisement(raw);
    if (advertisement != null) {
      // Primary link needs the full JSON (deviceUuid). Do not reduce to DEV- code.
      return raw.trim();
    }

    final trimmed = raw.trim().toUpperCase();
    return trimmed.length >= 6 ? trimmed : null;
  }

  /// Parses QR JSON, deep link, or raw reference / device code.
  static String? extractReferenceKey(String raw) {
    final advertisement = parseDeviceAdvertisement(raw);
    if (advertisement != null) return null;

    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final key = decoded['referenceKey']?.toString().trim();
          if (key != null && key.isNotEmpty) return key.toUpperCase();
        }
      } catch (_) {}
    }

    if (trimmed.toLowerCase().startsWith('kingburger://')) {
      final uri = Uri.tryParse(trimmed);
      final key = uri?.queryParameters['key']?.trim();
      if (key != null && key.isNotEmpty) return key.toUpperCase();
    }

    final upper = trimmed.toUpperCase();
    if (upper.startsWith('KB-SEC-') || upper.startsWith('KB-LCD-')) {
      return upper;
    }
    return upper;
  }

  static DevicePairAdvertisement? parseDeviceAdvertisement(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final type = decoded['type']?.toString() ?? '';
          if (type == 'secondary_device' || type == 'display_device') {
            return DevicePairAdvertisement.fromJson(
              decoded.map((key, value) => MapEntry(key.toString(), value)),
            );
          }
        }
      } catch (_) {}
    }

    final deviceUuid = PairingCodeFormatter.deviceUuidFromCode(trimmed);
    if (deviceUuid != null && _looksLikeUuid(deviceUuid)) {
      return DevicePairAdvertisement(
        deviceUuid: deviceUuid,
        deviceType: 'secondary',
      );
    }

    return null;
  }

  static bool _looksLikeUuid(String value) {
    return RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(value);
  }

  static String encodeSecondaryDeviceAdvertisement({
    required String deviceUuid,
  }) {
    return jsonEncode({
      'v': version,
      'type': 'secondary_device',
      'deviceUuid': deviceUuid,
      'pairingCode': PairingCodeFormatter.fromDeviceUuid(deviceUuid),
    });
  }

  static String encodeDisplayDeviceAdvertisement({
    required String deviceUuid,
  }) {
    return jsonEncode({
      'v': version,
      'type': 'display_device',
      'deviceUuid': deviceUuid,
      'pairingCode': PairingCodeFormatter.fromDeviceUuid(deviceUuid),
    });
  }

  static String encodeSecondaryQr({
    required String referenceKey,
    required String shopId,
  }) {
    return jsonEncode({
      'v': version,
      'type': 'secondary_pair',
      'referenceKey': referenceKey.trim().toUpperCase(),
      'shopId': shopId,
    });
  }

  static String encodeDisplayQr({
    required String referenceKey,
    required String shopId,
  }) {
    return jsonEncode({
      'v': version,
      'type': 'display_pair',
      'referenceKey': referenceKey.trim().toUpperCase(),
      'shopId': shopId,
    });
  }
}

class DevicePairAdvertisement {
  const DevicePairAdvertisement({
    required this.deviceUuid,
    required this.deviceType,
    this.pairingCode,
  });

  final String deviceUuid;
  final String deviceType;
  final String? pairingCode;

  factory DevicePairAdvertisement.fromJson(Map<String, dynamic> json) {
    final type = json['type']?.toString() ?? '';
    final deviceType = type.contains('display') ? 'display' : 'secondary';
    final deviceUuid = json['deviceUuid']?.toString() ?? '';
    return DevicePairAdvertisement(
      deviceUuid: deviceUuid,
      deviceType: deviceType,
      pairingCode: json['pairingCode']?.toString(),
    );
  }
}
