import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/device/lcd_device.dart';

void main() {
  group('LcdDevice', () {
    test('round-trips category ids through JSON storage', () {
      const raw = '[1, 3, 5]';
      expect(LcdDevice.parseCategoryIds(raw), [1, 3, 5]);
      expect(LcdDevice.encodeCategoryIds([2, 4]), '[2,4]');
    });

    test('fromMap applies defaults for missing optional fields', () {
      final device = LcdDevice.fromMap({
        'local_id': 1,
        'device_id': 'uuid-1',
        'device_name': 'Kitchen 1',
        'reference_key': 'ABCD1234',
      });

      expect(device.refreshIntervalSeconds, 10);
      expect(device.processingDurationSeconds, 300);
      expect(device.maxConcurrentProcessingOrders, 3);
      expect(device.showItemAggregate, isTrue);
      expect(device.showReadyColumn, isFalse);
      expect(device.showCategoryIds, isEmpty);
    });
  });
}
