import '../api_client.dart';
import '../../models/device/lcd_device.dart';

class LcdDevicesApi {
  LcdDevicesApi(this._client);

  final ApiClient _client;

  Future<List<LcdDevice>> list(String shopId) async {
    return _client.requestData(
      () => _client.getJson('shops/$shopId/lcd-devices'),
      (json) {
        final items = json['items'] ?? json;
        if (items is! List) return <LcdDevice>[];
        return items
            .whereType<Map<String, dynamic>>()
            .map(LcdDevice.fromApiJson)
            .toList();
      },
    );
  }

  Future<LcdDevice> create({
    required String shopId,
    required LcdDevice device,
    required List<String> showCategoryServerIds,
  }) async {
    return _client.requestData(
      () => _client.postJson(
        'shops/$shopId/lcd-devices',
        body: device.toApiCreateJson(
          showCategoryServerIds: showCategoryServerIds,
        ),
      ),
      LcdDevice.fromApiJson,
    );
  }

  Future<LcdDevice> update({
    required String shopId,
    required LcdDevice device,
    required List<String> showCategoryServerIds,
  }) async {
    return _client.requestData(
      () => _client.putJson(
        'shops/$shopId/lcd-devices/${device.deviceId}',
        body: device.toApiUpdateJson(
          showCategoryServerIds: showCategoryServerIds,
        ),
      ),
      LcdDevice.fromApiJson,
    );
  }

  Future<void> deactivate({
    required String shopId,
    required String deviceId,
  }) async {
    await _client.deleteJson('shops/$shopId/lcd-devices/$deviceId');
  }
}
