import 'order_status.dart';
import '../realtime/hub_events.dart';

class ApiOrderListResponse {
  const ApiOrderListResponse({required this.items});

  final List<ApiOrderSummaryDto> items;

  factory ApiOrderListResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['orders'] ?? json['data'];
    if (rawItems is List) {
      return ApiOrderListResponse(
        items: rawItems
            .whereType<Map>()
            .map(
              (entry) => ApiOrderSummaryDto.fromJson(
                entry.map((key, value) => MapEntry(key.toString(), value)),
              ),
            )
            .toList(),
      );
    }
    return const ApiOrderListResponse(items: []);
  }

  static ApiOrderListResponse fromEnvelope(dynamic data) {
    if (data is List) {
      return ApiOrderListResponse(
        items: data
            .whereType<Map>()
            .map(
              (entry) => ApiOrderSummaryDto.fromJson(
                entry.map((key, value) => MapEntry(key.toString(), value)),
              ),
            )
            .toList(),
      );
    }
    if (data is Map<String, dynamic>) {
      return ApiOrderListResponse.fromJson(data);
    }
    return const ApiOrderListResponse(items: []);
  }
}

class ApiOrderSummaryDto {
  const ApiOrderSummaryDto({
    required this.serverId,
    required this.orderNumber,
    required this.status,
    this.orderType,
    this.customerName,
    this.customerDetails,
    this.totalAmount,
    this.readyAtUtc,
    this.completedAtUtc,
    this.createdAtUtc,
    this.processingStartedAtUtc,
    this.processingEndsAtUtc,
    this.secondsRemaining,
    this.items = const [],
  });

  final String serverId;
  final String orderNumber;
  final OrderStatus status;
  final String? orderType;
  final String? customerName;
  final String? customerDetails;
  final double? totalAmount;
  final String? readyAtUtc;
  final String? completedAtUtc;
  final String? createdAtUtc;
  final String? processingStartedAtUtc;
  final String? processingEndsAtUtc;
  final int? secondsRemaining;
  final List<ApiOrderLineDto> items;

  bool get isDelivery => orderType?.toLowerCase() == 'delivery';
  int? get readyAtMs => HubEventParser.utcToMs(readyAtUtc);
  int? get completedAtMs => HubEventParser.utcToMs(completedAtUtc);
  int? get createdAtMs => HubEventParser.utcToMs(createdAtUtc);
  int? get processingStartedAtMs =>
      HubEventParser.utcToMs(processingStartedAtUtc);
  int? get processingEndsAtMs => HubEventParser.utcToMs(processingEndsAtUtc);

  String get displayCustomer =>
      (customerDetails ?? customerName ?? '').trim();

  factory ApiOrderSummaryDto.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <ApiOrderLineDto>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map) {
          items.add(
            ApiOrderLineDto.fromJson(
              entry.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        }
      }
    }

    return ApiOrderSummaryDto(
      serverId: json['serverId']?.toString() ??
          json['orderId']?.toString() ??
          '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: OrderStatus.fromDb(json['status']?.toString()),
      orderType: json['orderType']?.toString(),
      customerName: json['customerName']?.toString(),
      customerDetails: json['customerDetails']?.toString(),
      totalAmount: (json['totalAmount'] as num?)?.toDouble(),
      readyAtUtc: json['readyAtUtc']?.toString(),
      completedAtUtc: json['completedAtUtc']?.toString(),
      createdAtUtc: json['createdAtUtc']?.toString(),
      processingStartedAtUtc: json['processingStartedAtUtc']?.toString(),
      processingEndsAtUtc: json['processingEndsAtUtc']?.toString(),
      secondsRemaining: (json['secondsRemaining'] as num?)?.toInt(),
      items: items,
    );
  }
}

class ApiOrderLineDto {
  const ApiOrderLineDto({
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.productId,
  });

  final String? productId;
  final String productName;
  final int quantity;
  final double unitPrice;

  factory ApiOrderLineDto.fromJson(Map<String, dynamic> json) {
    return ApiOrderLineDto(
      productId: json['productId']?.toString(),
      productName: json['productName']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
    );
  }
}
