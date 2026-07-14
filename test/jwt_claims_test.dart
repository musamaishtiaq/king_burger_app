import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/utils/jwt_claims.dart';

void main() {
  group('JwtClaims', () {
    test('lcdDeviceId reads claim from payload', () {
      final payload = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'shopId': 'shop-1',
            'role': 'display',
            'deviceId': 'paired-tablet-id',
            'lcdDeviceId': 'lcd-config-row-id',
          }),
        ),
      );
      final token = 'header.$payload.signature';

      expect(JwtClaims.lcdDeviceId(token), 'lcd-config-row-id');
      expect(
        JwtClaims.pairedRegistrationDeviceId(token),
        'paired-tablet-id',
      );
    });

    test('lcdDeviceId returns null when claim missing', () {
      final payload = base64Url.encode(
        utf8.encode(jsonEncode({'deviceId': 'paired-tablet-id'})),
      );
      final token = 'header.$payload.signature';

      expect(JwtClaims.lcdDeviceId(token), isNull);
    });
  });
}
