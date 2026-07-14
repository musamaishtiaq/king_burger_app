/// Formats device UUID as a short human-readable pairing code.
class PairingCodeFormatter {
  PairingCodeFormatter._();

  static String fromDeviceUuid(String deviceUuid) {
    final compact = deviceUuid.replaceAll('-', '').toUpperCase();
    if (compact.length >= 8) {
      return 'DEV-${compact.substring(0, 8)}';
    }
    return compact.isEmpty ? 'DEV-UNKNOWN' : 'DEV-$compact';
  }

  static String? deviceUuidFromCode(String raw) {
    final trimmed = raw.trim().toUpperCase();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('DEV-')) {
      final suffix = trimmed.substring(4).replaceAll('-', '');
      if (suffix.length == 8) {
        return _uuidFromCompact8(suffix);
      }
    }

  if (_looksLikeUuid(trimmed)) {
      return trimmed.toLowerCase();
    }
    return null;
  }

  static bool _looksLikeUuid(String value) {
    final uuidPattern = RegExp(
      r'^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$',
      caseSensitive: false,
    );
    return uuidPattern.hasMatch(value);
  }

  static String _uuidFromCompact8(String compact8) {
    // Best-effort reverse of first 8 hex chars — full UUID match uses payload QR.
    return compact8.toLowerCase();
  }
}
