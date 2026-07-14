import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/models/display/display_board_dto.dart';
import 'package:king_burger_app/models/device/lcd_device.dart';
import 'package:king_burger_app/models/order/order_list_dto.dart';
import 'package:king_burger_app/models/order/order_status.dart';
import 'package:king_burger_app/services/display_board_mapper.dart';

void main() {
  group('DisplayBoardDto', () {
    test('fromJson parses board columns and aggregates', () {
      final dto = DisplayBoardDto.fromJson({
        'serverTimeUtc': '2026-06-20T10:32:00Z',
        'lcdConfig': {
          'refreshIntervalSeconds': 15,
          'processingDurationSeconds': 240,
          'maxConcurrentProcessingOrders': 2,
          'showItemAggregate': true,
          'showReadyColumn': true,
        },
        'queuedOrders': [
          {
            'serverId': 'q1',
            'orderNumber': 'A_0043',
            'status': 'queued',
            'createdAtUtc': '2026-06-20T10:31:00Z',
          },
        ],
        'processingOrders': [
          {
            'serverId': 'p1',
            'orderNumber': 'A_0042',
            'status': 'processing',
            'processingEndsAtUtc': '2026-06-20T10:35:00Z',
            'secondsRemaining': 178,
          },
        ],
        'readyOrders': [],
        'itemAggregate': [
          {
            'productId': 'prod-1',
            'productName': 'Zinger Burger',
            'totalQty': 3,
          },
        ],
      });

      expect(dto.lcdConfig.refreshIntervalSeconds, 15);
      expect(dto.queuedOrders.length, 1);
      expect(dto.processingOrders.first.secondsRemaining, 178);
      expect(dto.itemAggregate.first.totalQty, 3);
    });

    test('fromJson defaults missing lists to empty', () {
      final dto = DisplayBoardDto.fromJson({});
      expect(dto.queuedOrders, isEmpty);
      expect(dto.processingOrders, isEmpty);
      expect(dto.readyOrders, isEmpty);
      expect(dto.itemAggregate, isEmpty);
      expect(dto.lcdConfig.maxConcurrentProcessingOrders, 3);
    });
  });

  group('DisplayBoardMapper', () {
    test('toSnapshot maps orders and derives timer from secondsRemaining', () {
      final base = LcdDevice(
        deviceId: 'lcd-1',
        deviceName: 'Kitchen',
        referenceKey: 'AB12CD34',
      );
      final dto = DisplayBoardDto.fromJson({
        'serverTimeUtc': '2026-06-20T10:32:00Z',
        'lcdConfig': {
          'refreshIntervalSeconds': 20,
          'showReadyColumn': true,
        },
        'queuedOrders': [],
        'processingOrders': [
          {
            'serverId': 'p1',
            'orderNumber': 'A_0042',
            'status': 'processing',
            'secondsRemaining': 120,
          },
        ],
        'readyOrders': [
          {
            'serverId': 'r1',
            'orderNumber': 'A_0040',
            'status': 'ready',
          },
        ],
        'itemAggregate': [
          {'productName': 'Fries', 'totalQty': 2},
        ],
      });

      final snapshot = DisplayBoardMapper.toSnapshot(dto: dto, baseConfig: base);

      expect(snapshot.config.refreshIntervalSeconds, 20);
      expect(snapshot.config.showReadyColumn, isTrue);
      expect(snapshot.processing.length, 1);
      expect(snapshot.processing.first.orderNumber, 'A_0042');
      expect(snapshot.processing.first.processingEndsAtMs, isNotNull);
      expect(snapshot.ready.length, 1);
      expect(snapshot.itemAggregates.first.label, 'Fries');
      expect(snapshot.itemAggregates.first.quantity, 2);
    });
  });

  group('ApiOrderListResponse', () {
    test('fromEnvelope parses list in data.items', () {
      final response = ApiOrderListResponse.fromEnvelope({
        'items': [
          {
            'serverId': 'o1',
            'orderNumber': 'A_0042',
            'status': 'ready',
            'customerName': 'Ali',
            'totalAmount': 900,
            'items': [
              {
                'productName': 'Zinger',
                'quantity': 2,
                'unitPrice': 450,
              },
            ],
          },
        ],
      });

      expect(response.items.length, 1);
      expect(response.items.first.status, OrderStatus.ready);
      expect(response.items.first.displayCustomer, 'Ali');
      expect(response.items.first.items.first.productName, 'Zinger');
    });

    test('fromEnvelope parses bare list envelope', () {
      final response = ApiOrderListResponse.fromEnvelope([
        {
          'serverId': 'o2',
          'orderNumber': 'B_0001',
          'status': 'completed',
          'orderType': 'delivery',
        },
      ]);
      expect(response.items.length, 1);
      expect(response.items.first.isDelivery, isTrue);
      expect(response.items.first.status, OrderStatus.completed);
    });

    test('fromJson accepts orders alias key', () {
      final response = ApiOrderListResponse.fromJson({
        'orders': [
          {
            'serverId': 'o3',
            'orderNumber': 'A_0003',
            'status': 'ready',
          },
        ],
      });
      expect(response.items.length, 1);
      expect(response.items.first.orderNumber, 'A_0003');
    });
  });

  group('ApiOrderSummaryDto', () {
    test('fromJson prefers customerDetails over customerName', () {
      final dto = ApiOrderSummaryDto.fromJson({
        'serverId': 'x',
        'orderNumber': 'A_0001',
        'status': 'ready',
        'customerName': 'Ali',
        'customerDetails': 'Ali · Table 4',
      });
      expect(dto.displayCustomer, 'Ali · Table 4');
    });

    test('fromJson maps unknown status to completed default', () {
      final dto = ApiOrderSummaryDto.fromJson({
        'serverId': 'x',
        'orderNumber': 'A_0001',
        'status': 'invalid',
      });
      expect(dto.status, OrderStatus.completed);
    });
  });
}
