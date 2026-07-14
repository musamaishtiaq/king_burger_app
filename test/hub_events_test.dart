import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/order/order_status.dart';
import 'package:king_burger_app/models/realtime/hub_events.dart';

void main() {
  group('HubEventParser', () {
    test('mapFromArgs returns first map argument', () {
      final map = HubEventParser.mapFromArgs([
        {'shopId': 'abc', 'version': 3},
      ]);
      expect(map?['shopId'], 'abc');
      expect(map?['version'], 3);
    });

    test('mapFromArgs handles empty and non-map args', () {
      expect(HubEventParser.mapFromArgs(null), isNull);
      expect(HubEventParser.mapFromArgs([]), isNull);
      expect(HubEventParser.mapFromArgs(['text']), isNull);
    });

    test('utcToMs parses ISO-8601 UTC strings', () {
      final ms = HubEventParser.utcToMs('2026-06-20T10:30:00Z');
      expect(ms, DateTime.utc(2026, 6, 20, 10, 30).millisecondsSinceEpoch);
    });

    test('utcToMs returns null for invalid values', () {
      expect(HubEventParser.utcToMs(null), isNull);
      expect(HubEventParser.utcToMs(''), isNull);
      expect(HubEventParser.utcToMs('not-a-date'), isNull);
    });
  });

  group('MenuUpdatedEvent', () {
    test('fromJson parses version and shopId', () {
      final event = MenuUpdatedEvent.fromJson({
        'shopId': 'shop-1',
        'version': 13,
        'updatedAtUtc': '2026-06-20T10:30:00Z',
      });
      expect(event.shopId, 'shop-1');
      expect(event.version, 13);
      expect(event.updatedAtUtc, '2026-06-20T10:30:00Z');
    });

    test('fromJson defaults missing fields safely', () {
      final event = MenuUpdatedEvent.fromJson({});
      expect(event.shopId, '');
      expect(event.version, 0);
      expect(event.updatedAtUtc, isNull);
    });
  });

  group('OrderStatusChangedEvent', () {
    test('fromJson parses status and timer fields', () {
      final event = OrderStatusChangedEvent.fromJson({
        'orderId': 'srv-42',
        'orderNumber': 'A_0042',
        'status': 'processing',
        'processingEndsAtUtc': '2026-06-20T10:35:00Z',
        'readyAtUtc': null,
        'updatedAtUtc': '2026-06-20T10:30:05Z',
      });

      expect(event.orderId, 'srv-42');
      expect(event.orderNumber, 'A_0042');
      expect(event.status, OrderStatus.processing);
      expect(
        event.processingEndsAtMs,
        DateTime.utc(2026, 6, 20, 10, 35).millisecondsSinceEpoch,
      );
      expect(event.readyAtMs, isNull);
    });

    test('fromJson accepts serverId alias for orderId', () {
      final event = OrderStatusChangedEvent.fromJson({
        'serverId': 'uuid-1',
        'orderNumber': 'B_0001',
        'status': 'ready',
        'readyAtUtc': '2026-06-20T11:00:00Z',
      });
      expect(event.orderId, 'uuid-1');
      expect(event.status, OrderStatus.ready);
      expect(event.readyAtMs, isNotNull);
    });

    test('fromJson maps unknown status to completed default', () {
      final event = OrderStatusChangedEvent.fromJson({
        'orderId': 'x',
        'orderNumber': 'A_0001',
        'status': 'unknown-status',
      });
      expect(event.status, OrderStatus.completed);
    });
  });

  group('OrderCreatedEvent', () {
    test('fromJson parses full order DTO with items', () {
      final event = OrderCreatedEvent.fromJson({
        'serverId': 'order-1',
        'orderNumber': 'A_0099',
        'status': 'queued',
        'clientRequestId': 'req-1',
        'customerName': 'Ali',
        'orderType': 'delivery',
        'totalAmount': 900,
        'createdAtUtc': '2026-06-20T10:30:00Z',
        'items': [
          {
            'productId': 'prod-1',
            'productName': 'Zinger',
            'quantity': 2,
            'unitPrice': 450,
          },
        ],
      });

      expect(event.serverId, 'order-1');
      expect(event.orderNumber, 'A_0099');
      expect(event.status, OrderStatus.queued);
      expect(event.clientRequestId, 'req-1');
      expect(event.isDelivery, isTrue);
      expect(event.totalAmount, 900);
      expect(event.items.length, 1);
      expect(event.items.first.productName, 'Zinger');
      expect(event.items.first.quantity, 2);
    });

    test('fromJson handles missing items and empty serverId', () {
      final event = OrderCreatedEvent.fromJson({
        'orderNumber': 'A_0001',
        'status': 'queued',
      });
      expect(event.serverId, '');
      expect(event.items, isEmpty);
      expect(event.isDelivery, isFalse);
    });

    test('fromJson skips malformed item entries', () {
      final event = OrderCreatedEvent.fromJson({
        'serverId': 's1',
        'orderNumber': 'A_0002',
        'status': 'queued',
        'items': ['bad', 42],
      });
      expect(event.items, isEmpty);
    });
  });

  group('LcdConfigUpdatedEvent', () {
    test('fromJson parses lcdDeviceId and shopId', () {
      final event = LcdConfigUpdatedEvent.fromJson({
        'lcdDeviceId': 'lcd-9',
        'shopId': 'shop-1',
      });
      expect(event.lcdDeviceId, 'lcd-9');
      expect(event.shopId, 'shop-1');
    });

    test('fromJson accepts deviceId alias', () {
      final event = LcdConfigUpdatedEvent.fromJson({
        'deviceId': 'lcd-alt',
        'shopId': 'shop-1',
      });
      expect(event.lcdDeviceId, 'lcd-alt');
    });
  });

  group('DevicePairedEvent', () {
    test('fromJson parses deviceType', () {
      final event = DevicePairedEvent.fromJson({
        'deviceId': 'dev-1',
        'deviceType': 'secondary',
      });
      expect(event.deviceId, 'dev-1');
      expect(event.deviceType, 'secondary');
    });
  });

  group('DeviceUnpairedEvent', () {
    test('fromJson parses deviceId', () {
      final event = DeviceUnpairedEvent.fromJson({'deviceId': 'dev-2'});
      expect(event.deviceId, 'dev-2');
    });

    test('fromJson defaults missing deviceId to empty', () {
      final event = DeviceUnpairedEvent.fromJson({});
      expect(event.deviceId, '');
    });
  });
}
