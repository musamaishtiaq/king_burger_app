import '../api_client.dart';
import '../../models/auth/auth_models.dart';

class AuthApi {
  AuthApi(this._client);

  final ApiClient _client;

  Future<AuthSession> register(RegisterRequest request) async {
    return _client.requestData(
      () => _client.postJson(
        'auth/register',
        body: request.toJson(),
        auth: false,
      ),
      AuthSession.fromJson,
    );
  }

  Future<AuthSession> login(LoginRequest request) async {
    return _client.requestData(
      () => _client.postJson(
        'auth/login',
        body: request.toJson(),
        auth: false,
      ),
      AuthSession.fromJson,
    );
  }

  Future<AuthSession> refresh(String refreshToken) async {
    return _client.requestData(
      () => _client.postJson(
        'auth/refresh',
        body: {'refreshToken': refreshToken},
        auth: false,
      ),
      AuthSession.fromJson,
    );
  }

  Future<bool> healthCheck() async {
    final json = await _client.getJson('health', auth: false);
    if (json == null) return false;
    return json['success'] == true || json['status'] == 'ok';
  }
}
