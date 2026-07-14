import '../order/order_status.dart';
import '../../models/realtime/hub_events.dart';

class DisplayBoardDto {
  const DisplayBoardDto({
    this.serverTimeUtc,
    required this.lcdConfig,
    required this.queuedOrders,
    required this.processingOrders,
    required this.readyOrders,
    required this.itemAggregate,
  });

  final String? serverTimeUtc;
  final DisplayLcdConfigDto lcdConfig;
  final List<DisplayBoardOrderDto> queuedOrders;
  final List<DisplayBoardOrderDto> processingOrders;
  final List<DisplayBoardOrderDto> readyOrders;
  final List<DisplayItemAggregateDto> itemAggregate;

  factory DisplayBoardDto.fromJson(Map<String, dynamic> json) {
    return DisplayBoardDto(
      serverTimeUtc: json['serverTimeUtc']?.toString(),
      lcdConfig: DisplayLcdConfigDto.fromJson(
        json['lcdConfig'] is Map<String, dynamic>
            ? json['lcdConfig'] as Map<String, dynamic>
            : {},
      ),
      queuedOrders: _parseOrders(json['queuedOrders']),
      processingOrders: _parseOrders(json['processingOrders']),
      readyOrders: _parseOrders(json['readyOrders']),
      itemAggregate: _parseAggregates(json['itemAggregate']),
    );
  }

  static List<DisplayBoardOrderDto> _parseOrders(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map(
          (entry) => DisplayBoardOrderDto.fromJson(
            entry.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList();
  }

  static List<DisplayItemAggregateDto> _parseAggregates(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map(
          (entry) => DisplayItemAggregateDto.fromJson(
            entry.map((key, value) => MapEntry(key.toString(), value)),
          ),
        )
        .toList();
  }
}

class DisplayLcdConfigDto {
  const DisplayLcdConfigDto({
    this.refreshIntervalSeconds = 10,
    this.processingDurationSeconds = 300,
    this.maxConcurrentProcessingOrders = 3,
    this.showItemAggregate = true,
    this.showReadyColumn = false,
  });

  final int refreshIntervalSeconds;
  final int processingDurationSeconds;
  final int maxConcurrentProcessingOrders;
  final bool showItemAggregate;
  final bool showReadyColumn;

  factory DisplayLcdConfigDto.fromJson(Map<String, dynamic> json) {
    return DisplayLcdConfigDto(
      refreshIntervalSeconds:
          (json['refreshIntervalSeconds'] as num?)?.toInt() ?? 10,
      processingDurationSeconds:
          (json['processingDurationSeconds'] as num?)?.toInt() ?? 300,
      maxConcurrentProcessingOrders:
          (json['maxConcurrentProcessingOrders'] as num?)?.toInt() ?? 3,
      showItemAggregate: json['showItemAggregate'] != false,
      showReadyColumn: json['showReadyColumn'] == true,
    );
  }
}

class DisplayBoardOrderDto {
  const DisplayBoardOrderDto({
    required this.serverId,
    required this.orderNumber,
    required this.status,
    this.createdAtUtc,
    this.processingStartedAtUtc,
    this.processingEndsAtUtc,
    this.secondsRemaining,
  });

  final String serverId;
  final String orderNumber;
  final OrderStatus status;
  final String? createdAtUtc;
  final String? processingStartedAtUtc;
  final String? processingEndsAtUtc;
  final int? secondsRemaining;

  int? get createdAtMs => HubEventParser.utcToMs(createdAtUtc);
  int? get processingStartedAtMs =>
      HubEventParser.utcToMs(processingStartedAtUtc);
  int? get processingEndsAtMs => HubEventParser.utcToMs(processingEndsAtUtc);

  factory DisplayBoardOrderDto.fromJson(Map<String, dynamic> json) {
    return DisplayBoardOrderDto(
      serverId: json['serverId']?.toString() ??
          json['orderId']?.toString() ??
          '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: OrderStatus.fromDb(json['status']?.toString()),
      createdAtUtc: json['createdAtUtc']?.toString(),
      processingStartedAtUtc: json['processingStartedAtUtc']?.toString(),
      processingEndsAtUtc: json['processingEndsAtUtc']?.toString(),
      secondsRemaining: (json['secondsRemaining'] as num?)?.toInt(),
    );
  }
}

class DisplayItemAggregateDto {
  const DisplayItemAggregateDto({
    required this.productName,
    required this.totalQty,
    this.productId,
  });

  final String? productId;
  final String productName;
  final int totalQty;

  factory DisplayItemAggregateDto.fromJson(Map<String, dynamic> json) {
    return DisplayItemAggregateDto(
      productId: json['productId']?.toString(),
      productName: json['productName']?.toString() ?? '',
      totalQty: (json['totalQty'] as num?)?.toInt() ??
          (json['quantity'] as num?)?.toInt() ??
          0,
    );
  }
}
