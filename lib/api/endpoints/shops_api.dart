import '../api_client.dart';
import '../../models/auth/auth_models.dart';

class ShopsApi {
  ShopsApi(this._client);

  final ApiClient _client;

  Future<ShopProfile> getMyShop() async {
    return _client.requestData(
      () => _client.getJson('shops/me'),
      ShopProfile.fromJson,
    );
  }

  Future<MenuVersion> getMenuVersion(String shopId) async {
    return _client.requestData(
      () => _client.getJson('shops/$shopId/menu/version'),
      MenuVersion.fromJson,
    );
  }
}

class MenuVersion {
  const MenuVersion({required this.version, this.updatedAtUtc});

  final int version;
  final String? updatedAtUtc;

  factory MenuVersion.fromJson(Map<String, dynamic> json) {
    return MenuVersion(
      version: (json['version'] as num?)?.toInt() ?? 0,
      updatedAtUtc: json['updatedAtUtc']?.toString(),
    );
  }
}
