import 'package:flutter_test/flutter_test.dart';
import 'package:king_burger_app/config/app_tier.dart';
import 'package:king_burger_app/models/device/app_mode.dart';
import 'package:king_burger_app/models/order.dart';
import 'package:king_burger_app/models/order/order_status.dart';
import 'package:king_burger_app/utils/order_lifecycle_policy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Order', () {
    test('defaults new completed order from isProcessed flag', () {
      final order = Order(
        orderNumber: 'A_0001',
        customerDetails: '',
        dateTime: '2026-01-01 10:00:00 AM',
        totalPrice: 100,
        isProcessed: true,
      );

      expect(order.status, OrderStatus.completed);
      expect(order.toMap()['status'], 'completed');
      expect(order.toMap()['isProcessed'], 1);
    });

    test('defaults queued order when not processed', () {
      final order = Order(
        orderNumber: 'A_0002',
        customerDetails: '',
        dateTime: '2026-01-01 10:00:00 AM',
        totalPrice: 100,
      );

      expect(order.status, OrderStatus.queued);
      expect(order.toMap()['isProcessed'], 0);
    });

    test('fromMap prefers status column over legacy isProcessed', () {
      final order = Order.fromMap({
        'id': 1,
        'orderNumber': 'A_0003',
        'customerDetails': '',
        'dateTime': '2026-01-01 10:00:00 AM',
        'totalPrice': 50.0,
        'isProcessed': 1,
        'isCashOnDelivery': 0,
        'status': 'ready',
      });

      expect(order.status, OrderStatus.ready);
      expect(order.isProcessed, false);
    });

    test('fromMap falls back to isProcessed when status missing', () {
      final completed = Order.fromMap({
        'orderNumber': 'A_0004',
        'customerDetails': '',
        'dateTime': '2026-01-01 10:00:00 AM',
        'totalPrice': 50.0,
        'isProcessed': 1,
        'isCashOnDelivery': 0,
      });
      expect(completed.status, OrderStatus.completed);

      final queued = Order.fromMap({
        'orderNumber': 'A_0005',
        'customerDetails': '',
        'dateTime': '2026-01-01 10:00:00 AM',
        'totalPrice': 50.0,
        'isProcessed': 0,
        'isCashOnDelivery': 0,
      });
      expect(queued.status, OrderStatus.queued);
    });

    test('processingTimeRemaining returns null outside processing', () {
      final order = Order(
        orderNumber: 'A_0006',
        customerDetails: '',
        dateTime: '2026-01-01 10:00:00 AM',
        totalPrice: 10,
        status: OrderStatus.queued,
      );
      expect(order.processingTimeRemaining, isNull);
    });

    test('processingTimeRemaining counts down during processing', () {
      final endsAt = DateTime.now().add(const Duration(minutes: 2));
      final order = Order(
        orderNumber: 'A_0007',
        customerDetails: '',
        dateTime: '2026-01-01 10:00:00 AM',
        totalPrice: 10,
        status: OrderStatus.processing,
        processingEndsAtMs: endsAt.millisecondsSinceEpoch,
      );

      final remaining = order.processingTimeRemaining;
      expect(remaining, isNotNull);
      expect(remaining!.inSeconds, greaterThan(110));
      expect(remaining.inSeconds, lessThanOrEqualTo(120));
    });
  });

  group('OrderStatus', () {
    test('fromDb maps known values and defaults unknown to completed', () {
      expect(OrderStatus.fromDb('queued'), OrderStatus.queued);
      expect(OrderStatus.fromDb('processing'), OrderStatus.processing);
      expect(OrderStatus.fromDb('ready'), OrderStatus.ready);
      expect(OrderStatus.fromDb('cancelled'), OrderStatus.cancelled);
      expect(OrderStatus.fromDb(null), OrderStatus.completed);
      expect(OrderStatus.fromDb('unexpected'), OrderStatus.completed);
    });

    test('isTerminal covers completed and cancelled only', () {
      expect(OrderStatus.completed.isTerminal, isTrue);
      expect(OrderStatus.cancelled.isTerminal, isTrue);
      expect(OrderStatus.ready.isTerminal, isFalse);
      expect(OrderStatus.processing.isTerminal, isFalse);
      expect(OrderStatus.queued.isTerminal, isFalse);
    });
  });

  group('OrderLifecyclePolicy', () {
    test('free tier completes orders immediately', () {
      expect(
        OrderLifecyclePolicy.usesKitchenFlowFor(
          isSubscribed: false,
          mode: AppMode.primary,
        ),
        isFalse,
      );
      expect(
        OrderLifecyclePolicy.initialStatusFor(
          isSubscribed: false,
          mode: AppMode.primary,
        ),
        OrderStatus.completed,
      );
    });

    test('subscribed primary or secondary uses kitchen queue', () {
      expect(
        OrderLifecyclePolicy.usesKitchenFlowFor(
          isSubscribed: true,
          mode: AppMode.primary,
        ),
        isTrue,
      );
      expect(
        OrderLifecyclePolicy.initialStatusFor(
          isSubscribed: true,
          mode: AppMode.secondary,
        ),
        OrderStatus.queued,
      );
    });

    test('subscribed display mode does not use kitchen queue', () {
      expect(
        OrderLifecyclePolicy.usesKitchenFlowFor(
          isSubscribed: true,
          mode: AppMode.display,
        ),
        isFalse,
      );
    });
  });

  group('AppTier', () {
    test('fromDb maps subscribed tier', () {
      expect(AppTier.fromDb('subscribed'), AppTier.subscribed);
      expect(AppTier.fromDb('free'), AppTier.free);
      expect(AppTier.fromDb(null), AppTier.free);
    });
  });

  group('AppMode', () {
    test('fromDb maps operational modes', () {
      expect(AppMode.fromDb('primary'), AppMode.primary);
      expect(AppMode.fromDb('secondary'), AppMode.secondary);
      expect(AppMode.fromDb('display'), AppMode.display);
      expect(AppMode.fromDb(null), AppMode.none);
    });
  });
}
