/// Kitchen + pickup lifecycle for subscription multi-device flow.
enum OrderStatus {
  queued,
  processing,
  ready,
  completed,
  cancelled;

  String get dbValue => name;

  static OrderStatus fromDb(String? value) {
    switch (value) {
      case 'queued':
        return OrderStatus.queued;
      case 'processing':
        return OrderStatus.processing;
      case 'ready':
        return OrderStatus.ready;
      case 'cancelled':
        return OrderStatus.cancelled;
      case 'completed':
      default:
        return OrderStatus.completed;
    }
  }

  bool get isTerminal =>
      this == OrderStatus.completed || this == OrderStatus.cancelled;
}
