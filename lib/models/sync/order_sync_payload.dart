import '../order.dart';
import '../orderItem.dart';
import '../device/app_mode.dart';
import '../../services/app_mode_service.dart';

/// REST body for POST /orders and batch sync (matches KingBurgerApi.http).
class OrderSyncPayload {
  OrderSyncPayload({
    required this.clientRequestId,
    required this.orderNumber,
    required this.orderType,
    required this.customerName,
    required this.createdBy,
    required this.deviceId,
    required this.items,
    required this.totalAmount,
    this.secondaryAccountId,
    this.customerDetails,
    this.discount = 0,
    this.tax = 0,
    required this.createdAtUtc,
  });

  final String clientRequestId;
  final String orderNumber;
  final String orderType;
  final String customerName;
  final String? customerDetails;
  final String createdBy;
  final String? secondaryAccountId;
  final String deviceId;
  final List<OrderSyncItemPayload> items;
  final double discount;
  final double tax;
  final double totalAmount;
  final String createdAtUtc;

  Map<String, dynamic> toJson() => {
        'clientRequestId': clientRequestId,
        'orderNumber': orderNumber,
        'orderType': orderType,
        'customerName': customerName,
        if (customerDetails != null && customerDetails!.isNotEmpty)
          'customerDetails': customerDetails,
        'createdBy': createdBy,
        if (secondaryAccountId != null) 'secondaryAccountId': secondaryAccountId,
        'deviceId': deviceId,
        'items': items.map((e) => e.toJson()).toList(),
        'discount': discount,
        'tax': tax,
        'totalAmount': totalAmount,
        'createdAtUtc': createdAtUtc,
      };

  factory OrderSyncPayload.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <OrderSyncItemPayload>[];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map<String, dynamic>) {
          items.add(OrderSyncItemPayload.fromJson(item));
        }
      }
    }
    return OrderSyncPayload(
      clientRequestId: json['clientRequestId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      orderType: json['orderType']?.toString() ?? 'dine-in',
      customerName: json['customerName']?.toString() ?? '',
      customerDetails: json['customerDetails']?.toString(),
      createdBy: json['createdBy']?.toString() ?? 'primary',
      secondaryAccountId: json['secondaryAccountId']?.toString(),
      deviceId: json['deviceId']?.toString() ?? '',
      items: items,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
      tax: (json['tax'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0,
      createdAtUtc: json['createdAtUtc']?.toString() ?? '',
    );
  }

  static OrderSyncPayload fromLocalOrder({
    required Order order,
    required List<OrderItem> items,
    required String clientRequestId,
    String? secondaryAccountId,
    AppMode? appMode,
  }) {
    final mode = appMode ?? AppModeService.instance.appMode;
    final createdBy =
        mode == AppMode.secondary ? 'secondary' : 'primary';

    final epoch = order.dateTimeEpoch ??
        Order.parseStoredDateTime(order.dateTime)?.millisecondsSinceEpoch;
    final createdAt = epoch != null
        ? DateTime.fromMillisecondsSinceEpoch(epoch).toUtc().toIso8601String()
        : DateTime.now().toUtc().toIso8601String();

    return OrderSyncPayload(
      clientRequestId: clientRequestId,
      orderNumber: order.orderNumber,
      orderType: order.isCashOnDelivery ? 'delivery' : 'dine-in',
      customerName: order.customerDetails,
      customerDetails: order.customerDetails,
      createdBy: createdBy,
      secondaryAccountId: secondaryAccountId,
      deviceId: AppModeService.instance.deviceUuid,
      items: items
          .map(
            (i) => OrderSyncItemPayload(
              productId: i.productId.toString(),
              productName: i.productName,
              quantity: i.quantity,
              unitPrice: i.price,
              totalPrice: i.quantity * i.price,
            ),
          )
          .toList(),
      totalAmount: order.totalPrice,
      createdAtUtc: createdAt,
    );
  }
}

class OrderSyncItemPayload {
  const OrderSyncItemPayload({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.specialInstructions,
  });

  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final String? specialInstructions;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'totalPrice': totalPrice,
        if (specialInstructions != null) 'specialInstructions': specialInstructions,
      };

  factory OrderSyncItemPayload.fromJson(Map<String, dynamic> json) {
    return OrderSyncItemPayload(
      productId: json['productId']?.toString() ?? '',
      productName: json['productName']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ?? 0,
      specialInstructions: json['specialInstructions']?.toString(),
    );
  }
}

class OrderBatchSyncResult {
  const OrderBatchSyncResult({
    required this.clientRequestId,
    required this.success,
    this.serverId,
    this.errorCode,
    this.message,
  });

  final String clientRequestId;
  final bool success;
  final String? serverId;
  final String? errorCode;
  final String? message;

  factory OrderBatchSyncResult.fromJson(Map<String, dynamic> json) {
    return OrderBatchSyncResult(
      clientRequestId: json['clientRequestId']?.toString() ?? '',
      success: json['success'] == true,
      serverId: json['serverId']?.toString(),
      errorCode: json['errorCode']?.toString(),
      message: json['message']?.toString(),
    );
  }
}

/// Applies batch API results to local sync state (pure, testable).
class SyncResultProcessor {
  static Map<String, OrderBatchSyncResult> indexResults(
    List<OrderBatchSyncResult> results,
  ) {
    return {for (final r in results) r.clientRequestId: r};
  }
}
