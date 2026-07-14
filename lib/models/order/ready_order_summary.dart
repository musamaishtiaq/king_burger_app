import 'order_status.dart';

class ReadyOrderLine {
  const ReadyOrderLine({
    required this.productName,
    required this.quantity,
    required this.unitPrice,
  });

  final String productName;
  final int quantity;
  final double unitPrice;

  String get displayLabel {
    final name = productName.trim();
    return name.isNotEmpty ? name : '(removed item)';
  }
}

/// Unified ready/completed order row for local DB or API sources.
class ReadyOrderSummary {
  const ReadyOrderSummary({
    this.localId,
    required this.serverId,
    required this.orderNumber,
    required this.status,
    required this.customerDetails,
    required this.totalPrice,
    required this.lines,
    this.readyAtMs,
  });

  final int? localId;
  final String serverId;
  final String orderNumber;
  final OrderStatus status;
  final String customerDetails;
  final double totalPrice;
  final List<ReadyOrderLine> lines;
  final int? readyAtMs;

  int get totalItems => lines.fold<int>(0, (sum, line) => sum + line.quantity);
}
