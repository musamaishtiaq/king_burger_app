import '../models/display/display_board_dto.dart';
import '../models/display/display_board_snapshot.dart';
import '../models/device/lcd_device.dart';
import '../models/order.dart';
import '../models/realtime/hub_events.dart';

class DisplayBoardMapper {
  DisplayBoardMapper._();

  static DisplayBoardSnapshot toSnapshot({
    required DisplayBoardDto dto,
    required LcdDevice baseConfig,
  }) {
    final config = _mergeConfig(baseConfig, dto.lcdConfig);
    final serverTimeMs = HubEventParser.utcToMs(dto.serverTimeUtc);

    return DisplayBoardSnapshot(
      config: config,
      queue: dto.queuedOrders
          .map((order) => _toOrder(order, serverTimeMs: serverTimeMs))
          .toList(),
      processing: dto.processingOrders
          .map((order) => _toOrder(order, serverTimeMs: serverTimeMs))
          .toList(),
      ready: dto.readyOrders
          .map((order) => _toOrder(order, serverTimeMs: serverTimeMs))
          .toList(),
      itemAggregates: dto.itemAggregate
          .where((item) => item.totalQty > 0)
          .map(
            (item) => DisplayItemAggregate(
              label: item.productName.trim().isNotEmpty
                  ? item.productName.trim()
                  : '(item)',
              quantity: item.totalQty,
            ),
          )
          .toList(),
    );
  }

  static LcdDevice _mergeConfig(
    LcdDevice base,
    DisplayLcdConfigDto apiConfig,
  ) {
    return base.copyWith(
      refreshIntervalSeconds: apiConfig.refreshIntervalSeconds,
      processingDurationSeconds: apiConfig.processingDurationSeconds,
      maxConcurrentProcessingOrders: apiConfig.maxConcurrentProcessingOrders,
      showItemAggregate: apiConfig.showItemAggregate,
      showReadyColumn: apiConfig.showReadyColumn,
    );
  }

  static Order _toOrder(
    DisplayBoardOrderDto dto, {
    int? serverTimeMs,
  }) {
    final createdAtMs = dto.createdAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final createdAt = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
    var processingEndsAtMs = dto.processingEndsAtMs;

    if (processingEndsAtMs == null &&
        dto.secondsRemaining != null &&
        serverTimeMs != null) {
      processingEndsAtMs = serverTimeMs + (dto.secondsRemaining! * 1000);
    }

    return Order(
      orderNumber: dto.orderNumber,
      customerDetails: '',
      dateTime: Order.formatStoredDateTime(createdAt),
      dateTimeEpoch: createdAtMs,
      totalPrice: 0,
      status: dto.status,
      processingStartedAtMs: dto.processingStartedAtMs,
      processingEndsAtMs: processingEndsAtMs,
      serverId: dto.serverId.isEmpty ? null : dto.serverId,
    );
  }
}
