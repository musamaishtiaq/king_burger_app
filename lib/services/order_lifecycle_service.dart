import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/order.dart';
import '../models/order/order_status.dart';
import '../widgets/dbHelper.dart';

/// Local kitchen queue simulation until LCD display mode ships (Step 5).
class OrderLifecycleService {
  OrderLifecycleService._();

  static final OrderLifecycleService instance = OrderLifecycleService._();

  static const String prefMaxConcurrent = 'kitchenMaxConcurrentProcessing';
  static const String prefProcessingSeconds = 'kitchenProcessingDurationSeconds';

  static const int defaultMaxConcurrent = 3;
  static const int defaultProcessingSeconds = 300;

  final DbHelper _db = DbHelper();
  Timer? _timer;
  bool _ticking = false;

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 5), (_) => tick());
    tick();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> tick() async {
    if (_ticking) return;
    _ticking = true;
    try {
      await _expireProcessingOrders();
      await _promoteQueuedOrders();
    } finally {
      _ticking = false;
    }
  }

  Future<void> onOrderCreated(int orderId) async {
    await tick();
  }

  Future<void> markCompleted(Order order) async {
    order.status = OrderStatus.completed;
    order.isProcessed = true;
    await _db.updateOrderStatus(order);
  }

  Future<int> maxConcurrentProcessing() async {
    final lcd = await _db.getDefaultActiveLcdDevice();
    if (lcd != null && lcd.maxConcurrentProcessingOrders > 0) {
      return lcd.maxConcurrentProcessingOrders;
    }

    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(prefMaxConcurrent);
    if (value == null || value < 1) return defaultMaxConcurrent;
    return value;
  }

  Future<int> processingDurationSeconds() async {
    final lcd = await _db.getDefaultActiveLcdDevice();
    if (lcd != null && lcd.processingDurationSeconds > 0) {
      return lcd.processingDurationSeconds;
    }

    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(prefProcessingSeconds);
    if (value == null || value < 1) return defaultProcessingSeconds;
    return value;
  }

  Future<void> _expireProcessingOrders() async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final processing = await _db.getShiftOrdersByStatuses([
      OrderStatus.processing,
    ]);

    for (final order in processing) {
      final endsAt = order.processingEndsAtMs;
      if (endsAt != null && nowMs >= endsAt) {
        order.status = OrderStatus.ready;
        order.readyAtMs = nowMs;
        await _db.updateOrderStatus(order);
      }
    }
  }

  Future<void> _promoteQueuedOrders() async {
    final maxConcurrent = await maxConcurrentProcessing();
    final processingCount = await _db.countShiftOrdersByStatus(
      OrderStatus.processing,
    );
    final slots = maxConcurrent - processingCount;
    if (slots <= 0) return;

    final queued = await _db.getShiftOrdersByStatuses(
      [OrderStatus.queued],
      limit: slots,
      oldestFirst: true,
    );

    final durationSeconds = await processingDurationSeconds();
    final now = DateTime.now();
    final endsAt = now.add(Duration(seconds: durationSeconds));

    for (final order in queued) {
      order.status = OrderStatus.processing;
      order.processingStartedAtMs = now.millisecondsSinceEpoch;
      order.processingEndsAtMs = endsAt.millisecondsSinceEpoch;
      await _db.updateOrderStatus(order);
    }
  }
}
