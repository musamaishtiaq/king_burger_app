import '../order/order_status.dart';

/// Parses SignalR hub payloads from [KingBurgerApi.http] §10.3.
class HubEventParser {
  HubEventParser._();

  static Map<String, dynamic>? mapFromArgs(List<Object?>? args) {
    if (args == null || args.isEmpty) return null;
    final first = args.first;
    if (first is Map<String, dynamic>) return first;
    if (first is Map) {
      return first.map((key, value) => MapEntry(key.toString(), value));
    }
    return null;
  }

  static int? utcToMs(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    final dt = DateTime.tryParse(text);
    return dt?.toUtc().millisecondsSinceEpoch;
  }
}

class MenuUpdatedEvent {
  const MenuUpdatedEvent({
    required this.shopId,
    required this.version,
    this.updatedAtUtc,
  });

  final String shopId;
  final int version;
  final String? updatedAtUtc;

  factory MenuUpdatedEvent.fromJson(Map<String, dynamic> json) {
    return MenuUpdatedEvent(
      shopId: json['shopId']?.toString() ?? '',
      version: (json['version'] as num?)?.toInt() ?? 0,
      updatedAtUtc: json['updatedAtUtc']?.toString(),
    );
  }
}

class OrderStatusChangedEvent {
  const OrderStatusChangedEvent({
    required this.orderId,
    required this.orderNumber,
    required this.status,
    this.processingStartedAtUtc,
    this.processingEndsAtUtc,
    this.readyAtUtc,
    this.updatedAtUtc,
  });

  final String orderId;
  final String orderNumber;
  final OrderStatus status;
  final String? processingStartedAtUtc;
  final String? processingEndsAtUtc;
  final String? readyAtUtc;
  final String? updatedAtUtc;

  int? get processingStartedAtMs => HubEventParser.utcToMs(processingStartedAtUtc);
  int? get processingEndsAtMs => HubEventParser.utcToMs(processingEndsAtUtc);
  int? get readyAtMs => HubEventParser.utcToMs(readyAtUtc);

  factory OrderStatusChangedEvent.fromJson(Map<String, dynamic> json) {
    return OrderStatusChangedEvent(
      orderId: json['orderId']?.toString() ??
          json['serverId']?.toString() ??
          '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: OrderStatus.fromDb(json['status']?.toString()),
      processingStartedAtUtc: json['processingStartedAtUtc']?.toString(),
      processingEndsAtUtc: json['processingEndsAtUtc']?.toString(),
      readyAtUtc: json['readyAtUtc']?.toString(),
      updatedAtUtc: json['updatedAtUtc']?.toString(),
    );
  }
}

class LcdConfigUpdatedEvent {
  const LcdConfigUpdatedEvent({
    required this.lcdDeviceId,
    required this.shopId,
  });

  final String lcdDeviceId;
  final String shopId;

  factory LcdConfigUpdatedEvent.fromJson(Map<String, dynamic> json) {
    return LcdConfigUpdatedEvent(
      lcdDeviceId: json['lcdDeviceId']?.toString() ??
          json['deviceId']?.toString() ??
          '',
      shopId: json['shopId']?.toString() ?? '',
    );
  }
}

class DevicePairedEvent {
  const DevicePairedEvent({
    required this.deviceId,
    required this.deviceType,
  });

  final String deviceId;
  final String deviceType;

  factory DevicePairedEvent.fromJson(Map<String, dynamic> json) {
    return DevicePairedEvent(
      deviceId: json['deviceId']?.toString() ?? '',
      deviceType: json['deviceType']?.toString() ?? '',
    );
  }
}

class DeviceUnpairedEvent {
  const DeviceUnpairedEvent({required this.deviceId});

  final String deviceId;

  factory DeviceUnpairedEvent.fromJson(Map<String, dynamic> json) {
    return DeviceUnpairedEvent(
      deviceId: json['deviceId']?.toString() ?? '',
    );
  }
}

/// Full order DTO pushed on [OrderCreated].
class OrderCreatedEvent {
  const OrderCreatedEvent({
    required this.serverId,
    required this.orderNumber,
    required this.status,
    this.clientRequestId,
    this.customerName,
    this.customerDetails,
    this.orderType,
    this.totalAmount,
    this.createdAtUtc,
    this.processingStartedAtUtc,
    this.processingEndsAtUtc,
    this.readyAtUtc,
    this.items = const [],
  });

  final String serverId;
  final String orderNumber;
  final OrderStatus status;
  final String? clientRequestId;
  final String? customerName;
  final String? customerDetails;
  final String? orderType;
  final double? totalAmount;
  final String? createdAtUtc;
  final String? processingStartedAtUtc;
  final String? processingEndsAtUtc;
  final String? readyAtUtc;
  final List<OrderCreatedItemEvent> items;

  int? get createdAtMs => HubEventParser.utcToMs(createdAtUtc);
  int? get processingStartedAtMs =>
      HubEventParser.utcToMs(processingStartedAtUtc);
  int? get processingEndsAtMs => HubEventParser.utcToMs(processingEndsAtUtc);
  int? get readyAtMs => HubEventParser.utcToMs(readyAtUtc);

  bool get isDelivery => orderType?.toLowerCase() == 'delivery';

  factory OrderCreatedEvent.fromJson(Map<String, dynamic> json) {
    final itemsRaw = json['items'];
    final items = <OrderCreatedItemEvent>[];
    if (itemsRaw is List) {
      for (final entry in itemsRaw) {
        if (entry is Map) {
          items.add(
            OrderCreatedItemEvent.fromJson(
              entry.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        }
      }
    }

    return OrderCreatedEvent(
      serverId: json['serverId']?.toString() ??
          json['orderId']?.toString() ??
          '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: OrderStatus.fromDb(json['status']?.toString()),
      clientRequestId: json['clientRequestId']?.toString(),
      customerName: json['customerName']?.toString(),
      customerDetails: json['customerDetails']?.toString(),
      orderType: json['orderType']?.toString(),
      totalAmount: (json['totalAmount'] as num?)?.toDouble(),
      createdAtUtc: json['createdAtUtc']?.toString(),
      processingStartedAtUtc: json['processingStartedAtUtc']?.toString(),
      processingEndsAtUtc: json['processingEndsAtUtc']?.toString(),
      readyAtUtc: json['readyAtUtc']?.toString(),
      items: items,
    );
  }
}

class OrderCreatedItemEvent {
  const OrderCreatedItemEvent({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
  });

  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;

  factory OrderCreatedItemEvent.fromJson(Map<String, dynamic> json) {
    return OrderCreatedItemEvent(
      productId: json['productId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
    );
  }
}
