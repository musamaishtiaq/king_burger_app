import '../api_client.dart';
import '../../models/order/order_list_dto.dart';
import '../../models/sync/order_sync_payload.dart';

class OrdersApi {
  OrdersApi(this._client);

  final ApiClient _client;

  Future<OrderCreateResponse> createOrder({
    required String shopId,
    required OrderSyncPayload payload,
  }) async {
    return _client.requestData(
      () => _client.postJson(
        'shops/$shopId/orders',
        body: payload.toJson(),
      ),
      OrderCreateResponse.fromJson,
    );
  }

  Future<List<OrderBatchSyncResult>> batchCreateOrders({
    required String shopId,
    required List<OrderSyncPayload> payloads,
  }) async {
    final json = await _client.postJson(
      'shops/$shopId/orders/batch',
      body: {
        'orders': payloads.map((p) => p.toJson()).toList(),
      },
    );
    if (json == null) return [];

    final data = json['data'];
    if (data is Map<String, dynamic>) {
      return _parseBatchResults(data['results']);
    }
    return _parseBatchResults(json['results']);
  }

  Future<List<ApiOrderSummaryDto>> listOrders({
    required String shopId,
    required String status,
    String? fromUtc,
    String? toUtc,
    String? sinceUtc,
    int page = 1,
    int pageSize = 100,
  }) async {
    final query = <String, String>{
      'status': status,
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (fromUtc != null && fromUtc.isNotEmpty) {
      query['fromUtc'] = fromUtc;
    }
    if (toUtc != null && toUtc.isNotEmpty) {
      query['toUtc'] = toUtc;
    }
    if (sinceUtc != null && sinceUtc.isNotEmpty) {
      query['sinceUtc'] = sinceUtc;
    }

    final json = await _client.getJson(
      'shops/$shopId/orders',
      query: query,
    );
    if (json == null) return [];

    final data = json['data'];
    return ApiOrderListResponse.fromEnvelope(data).items;
  }

  Future<ApiOrderSummaryDto> updateOrderStatus({
    required String shopId,
    required String orderId,
    required String status,
  }) async {
    return _client.requestData(
      () => _client.patchJson(
        'shops/$shopId/orders/$orderId/status',
        body: {'status': status},
      ),
      ApiOrderSummaryDto.fromJson,
    );
  }

  List<OrderBatchSyncResult> _parseBatchResults(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(OrderBatchSyncResult.fromJson)
        .toList();
  }
}

class OrderCreateResponse {
  const OrderCreateResponse({
    required this.serverId,
    required this.orderNumber,
    required this.status,
    this.syncedAtUtc,
  });

  final String serverId;
  final String orderNumber;
  final String status;
  final String? syncedAtUtc;

  factory OrderCreateResponse.fromJson(Map<String, dynamic> json) {
    return OrderCreateResponse(
      serverId: json['serverId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: json['status']?.toString() ?? 'queued',
      syncedAtUtc: json['syncedAtUtc']?.toString(),
    );
  }
}
