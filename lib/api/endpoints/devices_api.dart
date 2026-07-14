import 'package:package_info_plus/package_info_plus.dart';

import '../api_client.dart';
import '../../models/auth/auth_models.dart';
import '../../services/app_mode_service.dart';

class DevicesApi {
  DevicesApi(this._client);

  final ApiClient _client;

  Future<DevicePairSession> pair({
    required String referenceKey,
    required String deviceType,
    String? deviceName,
    String? deviceUuid,
  }) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final body = {
      'referenceKey': referenceKey.trim(),
      'deviceType': deviceType,
      'deviceUuid': deviceUuid ?? AppModeService.instance.deviceUuid,
      'deviceName': deviceName ?? 'King Burger Device',
      'appVersion': packageInfo.version,
    };

    return _client.requestData(
      () => _client.postJson('devices/pair', body: body, auth: false),
      DevicePairSession.fromJson,
    );
  }

  Future<void> unpair({required String refreshToken}) async {
    await _client.postJson(
      'devices/unpair',
      body: {'refreshToken': refreshToken},
    );
  }
}
