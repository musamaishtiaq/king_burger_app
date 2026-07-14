import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/api/api_response.dart';

void main() {
  group('ApiResponse', () {
    test('parses success envelope', () {
      final response = ApiResponse.fromJson(
        {
          'success': true,
          'data': {'shopId': 'abc', 'accessToken': 'tok'},
          'error': null,
        },
        (data) => data,
      );

      expect(response.success, isTrue);
      expect(response.data?['shopId'], 'abc');
      expect(response.error, isNull);
    });

    test('parses error envelope', () {
      final response = ApiResponse<Map<String, dynamic>>.fromJson(
        {
          'success': false,
          'data': null,
          'error': {
            'code': 'ORDER_NUMBER_DUPLICATE',
            'message': 'Duplicate order number',
          },
        },
        (data) => data,
      );

      expect(response.success, isFalse);
      expect(response.error?.code, 'ORDER_NUMBER_DUPLICATE');
      expect(
        () => response.requireData(),
        throwsA(isA<Exception>()),
      );
    });

    test('requireData returns parsed value on success', () {
      final response = ApiResponse.fromJson(
        {
          'success': true,
          'data': {'version': 13},
        },
        (data) => (data['version'] as num).toInt(),
      );

      expect(response.requireData(), 13);
    });
  });
}
