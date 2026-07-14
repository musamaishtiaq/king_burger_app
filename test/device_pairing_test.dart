import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/auth/auth_models.dart';

void main() {
  group('DevicePairSession', () {
    test('fromJson parses secondary and lcd fields', () {
      final session = DevicePairSession.fromJson({
        'shopId': 'shop-1',
        'deviceToken': 'tok',
        'refreshToken': 'ref',
        'shopName': 'King Burger',
        'secondaryAccountId': 'sec-1',
        'identifierLetter': 'B',
        'menuVersion': 13,
        'deviceId': 'pair-device-1',
        'lcdDeviceId': 'lcd-1',
        'lcdConfig': {
          'refreshIntervalSeconds': 15,
          'showReadyColumn': true,
        },
      });

      expect(session.shopName, 'King Burger');
      expect(session.identifierLetter, 'B');
      expect(session.lcdDeviceId, 'lcd-1');
      expect(session.linkedLcdConfigId, 'lcd-1');
      expect(session.menuVersion, 13);
      expect(session.lcdConfig?['refreshIntervalSeconds'], 15);
    });

    test('fromJson uses lcdConfig deviceId for display pair legacy shape', () {
      final session = DevicePairSession.fromJson({
        'shopId': 'shop-1',
        'deviceToken': 'tok',
        'refreshToken': 'ref',
        'deviceId': 'pair-registration',
        'lcdConfig': {
          'deviceId': 'lcd-config-row',
          'deviceName': 'Kitchen Screen 1',
        },
      });

      expect(session.linkedLcdConfigId, 'lcd-config-row');
      expect(session.deviceId, 'pair-registration');
    });

    test('fromJson does not treat pair registration deviceId as lcd id', () {
      final session = DevicePairSession.fromJson({
        'shopId': 'shop-1',
        'deviceToken': 'tok',
        'refreshToken': 'ref',
        'deviceId': 'pair-registration',
        'lcdConfig': {
          'deviceName': 'Kitchen Screen 1',
        },
      });

      expect(session.linkedLcdConfigId, isNull);
      expect(session.lcdDeviceId, isNull);
    });
  });
}
