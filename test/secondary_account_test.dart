import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/device/secondary_account.dart';
import 'package:king_burger_app/utils/device_pairing_payload.dart';

void main() {
  group('SecondaryAccount', () {
    test('fromMap parses letter and label', () {
      final account = SecondaryAccount.fromMap({
        'local_id': 1,
        'account_id': 'uuid-1',
        'identifier_letter': 'b',
        'reference_key': 'KB-SEC-8F3A2C',
        'display_name': 'Delivery',
        'is_active': 1,
      });

      expect(account.identifierLetter, 'B');
      expect(account.displayName, 'Delivery');
      expect(account.label, 'Delivery');
      expect(account.orderNumberExample, 'B_0001');
    });

    test('fromApiJson maps label and drops removed charge fields', () {
      final account = SecondaryAccount.fromApiJson({
        'accountId': 'uuid-2',
        'identifierLetter': 'C',
        'referenceKey': 'KB-SEC-ABCDEF',
        'label': 'Counter C',
        'isActive': true,
      });

      expect(account.identifierLetter, 'C');
      expect(account.displayName, 'Counter C');
      expect(account.referenceKey, 'KB-SEC-ABCDEF');
      expect(account.isActive, isTrue);
    });

    test('defaults isActive to true when missing locally', () {
      final account = SecondaryAccount.fromMap({
        'account_id': 'uuid-2',
        'identifier_letter': 'C',
        'reference_key': 'KB-SEC-KEY02',
      });

      expect(account.isActive, isTrue);
    });
  });

  group('DevicePairingPayload', () {
    test('extractReferenceKey parses QR JSON', () {
      const raw =
          '{"v":1,"type":"secondary_pair","referenceKey":"KB-SEC-8F3A2C","shopId":"shop-1"}';
      expect(
        DevicePairingPayload.extractReferenceKey(raw),
        'KB-SEC-8F3A2C',
      );
    });

    test('extractReferenceKey parses deep link', () {
      expect(
        DevicePairingPayload.extractReferenceKey(
          'kingburger://pair?key=KB-SEC-8F3A2C&type=secondary',
        ),
        'KB-SEC-8F3A2C',
      );
    });

    test('extractReferenceKey normalizes raw key', () {
      expect(
        DevicePairingPayload.extractReferenceKey(' kb-sec-abc123 '),
        'KB-SEC-ABC123',
      );
    });

    test('extractScannedInput keeps full device advertisement JSON', () {
      const raw =
          '{"v":1,"type":"secondary_device","deviceUuid":"33333333-3333-3333-3333-333333333333","pairingCode":"DEV-33333333"}';
      expect(
        DevicePairingPayload.extractScannedInput(raw),
        raw,
      );
    });

    test('encodeSecondaryDeviceAdvertisement matches shape', () {
      final payload = DevicePairingPayload.encodeSecondaryDeviceAdvertisement(
        deviceUuid: '33333333-3333-3333-3333-333333333333',
      );
      expect(payload, contains('"type":"secondary_device"'));
      expect(payload, contains('"deviceUuid":"33333333-3333-3333-3333-333333333333"'));
    });

    test('encodeSecondaryQr matches api_mobile_app_v1 shape', () {
      final payload = DevicePairingPayload.encodeSecondaryQr(
        referenceKey: 'KB-SEC-8F3A2C',
        shopId: 'shop-1',
      );
      expect(payload, contains('"v":1'));
      expect(payload, contains('"type":"secondary_pair"'));
      expect(payload, contains('"referenceKey":"KB-SEC-8F3A2C"'));
      expect(payload, contains('"shopId":"shop-1"'));
    });
  });
}
