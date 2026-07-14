/// Display helpers for API-provided billing amounts (no pricing logic).
class SubscriptionFormat {
  SubscriptionFormat._();

  static String money(double amount, {String currency = 'PKR'}) {
    final prefix = currency == 'PKR' ? 'Rs. ' : '$currency ';
    if (amount == amount.roundToDouble()) {
      return '$prefix${amount.toInt()}';
    }
    return '$prefix${amount.toStringAsFixed(2)}';
  }

  static String periodRange(String start, String end) {
    if (start.isEmpty && end.isEmpty) return '—';
    if (start.isEmpty) return end;
    if (end.isEmpty) return start;
    return '$start – $end';
  }
}
