import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/order.dart';
import 'package:king_burger_app/models/orderItem.dart';
import 'package:king_burger_app/models/order.dart';
import 'package:king_burger_app/models/sync/order_sync_payload.dart';
import 'package:king_burger_app/models/sync/sync_queue_item.dart';
import 'package:king_burger_app/models/sync/sync_status.dart';
import 'package:king_burger_app/services/sync_manager.dart';

void main() {
  group('OrderSyncPayload', () {
    test('toJson round-trip preserves clientRequestId and items', () {
      final payload = OrderSyncPayload(
        clientRequestId: '11111111-1111-1111-1111-111111111111',
        orderNumber: 'A_0001',
        orderType: 'dine-in',
        customerName: 'Ali',
        createdBy: 'primary',
        deviceId: '22222222-2222-2222-2222-222222222222',
        items: [
          OrderSyncItemPayload(
            productId: 'p1',
            productName: 'Zinger',
            quantity: 2,
            unitPrice: 450,
            totalPrice: 900,
          ),
        ],
        totalAmount: 900,
        createdAtUtc: '2026-06-20T10:30:00Z',
      );

      final restored = OrderSyncPayload.fromJson(payload.toJson());
      expect(restored.clientRequestId, payload.clientRequestId);
      expect(restored.items.length, 1);
      expect(restored.items.first.productName, 'Zinger');
    });

    test('fromLocalOrder maps delivery and customer fields', () {
      final order = Order(
        orderNumber: 'B_0002',
        customerDetails: 'Sara',
        dateTime: '2026-06-20 10:30:00 AM',
        dateTimeEpoch: DateTime.utc(2026, 6, 20, 10, 30).millisecondsSinceEpoch,
        totalPrice: 500,
        isCashOnDelivery: true,
      );
      final items = [
        OrderItem(
          orderId: 1,
          productId: 3,
          quantity: 1,
          price: 500,
          productName: 'Deal',
        ),
      ];

      final payload = OrderSyncPayload.fromLocalOrder(
        order: order,
        items: items,
        clientRequestId: 'abc-def',
        appMode: null,
      );

      expect(payload.orderType, 'delivery');
      expect(payload.customerName, 'Sara');
      expect(payload.orderNumber, 'B_0002');
      expect(payload.items.first.productId, '3');
    });
  });

  group('SyncQueueItem', () {
    test('fromMap decodes JSON payload string', () {
      final item = SyncQueueItem.fromMap({
        'id': 1,
        'entity_type': 'order',
        'entity_local_id': 5,
        'operation': 'create',
        'payload': '{"clientRequestId":"x","orderNumber":"A_0001"}',
        'status': 0,
        'attempts': 0,
        'max_attempts': 3,
      });

      expect(item.entityType, SyncEntityType.order);
      expect(item.payload['orderNumber'], 'A_0001');
    });
  });

  group('SyncResultProcessor', () {
    test('indexResults maps by clientRequestId', () {
      final map = SyncResultProcessor.indexResults([
        const OrderBatchSyncResult(
          clientRequestId: 'a',
          success: true,
          serverId: 's1',
        ),
        const OrderBatchSyncResult(
          clientRequestId: 'b',
          success: false,
          errorCode: 'ORDER_NUMBER_DUPLICATE',
        ),
      ]);

      expect(map['a']!.serverId, 's1');
      expect(map['b']!.errorCode, 'ORDER_NUMBER_DUPLICATE');
    });
  });

  group('OrderSyncResult', () {
    test('userMessage for duplicate order number', () {
      const result = OrderSyncResult(
        outcome: OrderSyncOutcome.failed,
        errorCode: 'ORDER_NUMBER_DUPLICATE',
      );
      expect(
        result.userMessage,
        contains('order number already exists'),
      );
    });

    test('userMessage for pending offline save', () {
      const result = OrderSyncResult(outcome: OrderSyncOutcome.pending);
      expect(result.userMessage, contains('sync when'));
    });
  });

  group('Order cloud sync fields', () {
    test('toMap includes clientRequestId and sync_status', () {
      final order = Order(
        orderNumber: 'A_0001',
        customerDetails: '',
        dateTime: '2026-06-20 10:00:00 AM',
        totalPrice: 100,
        clientRequestId: 'req-uuid',
        syncStatus: EntitySyncStatus.pending,
      );
      final map = order.toMap();
      expect(map['client_request_id'], 'req-uuid');
      expect(map['sync_status'], EntitySyncStatus.pending.dbValue);
    });
  });
}
