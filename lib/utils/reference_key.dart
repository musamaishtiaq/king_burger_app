import 'dart:math';

import '../widgets/dbHelper.dart';

/// Reference keys for device pairing (api_mobile_app_v1.md §5.3).
class ReferenceKeyGenerator {
  ReferenceKeyGenerator._();

  static const _chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static Future<String> generateSecondaryKey(DbHelper db) async {
    return _generateUnique(
      db: db,
      prefix: 'KB-SEC-',
      exists: (key) => db.getSecondaryAccountByReferenceKey(key),
    );
  }

  static Future<String> generateLcdKey(DbHelper db) async {
    return _generateUnique(
      db: db,
      prefix: 'KB-LCD-',
      exists: (key) => db.getLcdDeviceByReferenceKey(key),
    );
  }

  static Future<String> _generateUnique({
    required DbHelper db,
    required String prefix,
    required Future<dynamic> Function(String key) exists,
  }) async {
    for (var attempt = 0; attempt < 20; attempt++) {
      final key = _generate(prefix);
      final existing = await exists(key);
      if (existing == null) return key;
    }
    throw StateError('Could not generate a unique reference key.');
  }

  static String _generate(String prefix) {
    final random = Random.secure();
    final suffix = List.generate(
      6,
      (_) => _chars[random.nextInt(_chars.length)],
    ).join();
    return '$prefix$suffix';
  }
}
