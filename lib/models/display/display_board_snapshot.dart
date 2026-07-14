import '../device/lcd_device.dart';
import '../order.dart';

class DisplayBoardSnapshot {
  const DisplayBoardSnapshot({
    required this.config,
    required this.queue,
    required this.processing,
    required this.ready,
    required this.itemAggregates,
  });

  final LcdDevice config;
  final List<Order> queue;
  final List<Order> processing;
  final List<Order> ready;
  final List<DisplayItemAggregate> itemAggregates;
}

class DisplayItemAggregate {
  const DisplayItemAggregate({
    required this.label,
    required this.quantity,
  });

  final String label;
  final int quantity;
}
