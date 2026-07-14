import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/device/app_mode_config.dart';

void main() {
  group('AppModeConfig pairing fields', () {
    test('clearSecondaryPairing nulls secondary columns', () {
      final config = AppModeConfig(
        deviceUuid: 'device-1',
        secondaryPairingRefKey: 'ABC123',
        secondaryIdentifierLetter: 'B',
        pairedSecondaryLocalId: 9,
      );

      final cleared = config.copyWith(clearSecondaryPairing: true);

      expect(cleared.secondaryPairingRefKey, isNull);
      expect(cleared.secondaryIdentifierLetter, isNull);
      expect(cleared.pairedSecondaryLocalId, isNull);
      expect(cleared.pairedSecondaryAccountId, isNull);
    });

    test('clearLcdPairing nulls lcd pairing ids', () {
      final config = AppModeConfig(
        deviceUuid: 'device-1',
        pairedLcdLocalId: 3,
        pairedLcdServerDeviceId: 'lcd-server-1',
      );

      final cleared = config.copyWith(clearLcdPairing: true);
      expect(cleared.pairedLcdLocalId, isNull);
      expect(cleared.pairedLcdServerDeviceId, isNull);
    });
  });
}
