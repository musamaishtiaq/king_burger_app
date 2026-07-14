import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/auth_session_service.dart';
import 'api_exception.dart';
import 'api_response.dart';
import 'endpoints/auth_api.dart';

typedef JsonMap = Map<String, dynamic>;

/// Shared HTTP client with bearer auth and automatic token refresh.
class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _http = http.Client();
  bool _refreshing = false;

  Future<JsonMap?> getJson(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final uri = _buildUri(path, query);
    final response = await _send(() async {
      return _http.get(uri, headers: await _headers(auth: auth));
    }, auth: auth);
    return _decodeBody(response);
  }

  Future<JsonMap?> postJson(
    String path, {
    JsonMap? body,
    bool auth = true,
  }) async {
    final uri = _buildUri(path, null);
    final response = await _send(() async {
      return _http.post(
        uri,
        headers: await _headers(auth: auth),
        body: body == null ? null : jsonEncode(body),
      );
    }, auth: auth);
    return _decodeBody(response);
  }

  Future<JsonMap?> putJson(
    String path, {
    JsonMap? body,
    bool auth = true,
  }) async {
    final uri = _buildUri(path, null);
    final response = await _send(() async {
      return _http.put(
        uri,
        headers: await _headers(auth: auth),
        body: body == null ? null : jsonEncode(body),
      );
    }, auth: auth);
    return _decodeBody(response);
  }

  Future<JsonMap?> patchJson(
    String path, {
    JsonMap? body,
    bool auth = true,
  }) async {
    final uri = _buildUri(path, null);
    final response = await _send(() async {
      return _http.patch(
        uri,
        headers: await _headers(auth: auth),
        body: body == null ? null : jsonEncode(body),
      );
    }, auth: auth);
    return _decodeBody(response);
  }

  Future<JsonMap?> deleteJson(String path, {bool auth = true}) async {
    final uri = _buildUri(path, null);
    final response = await _send(() async {
      return _http.delete(uri, headers: await _headers(auth: auth));
    }, auth: auth);
    return _decodeBody(response);
  }

  Future<T> requestData<T>(
    Future<JsonMap?> Function() call,
    T Function(JsonMap data) parse,
  ) async {
    final json = await call();
    if (json == null) {
      throw ApiException(message: 'Empty response from server');
    }
    final envelope = ApiResponse.fromJson(json, parse);
    return envelope.requireData();
  }

  Uri _buildUri(String path, Map<String, String>? query) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse('${ApiConfig.apiRoot}/$normalized').replace(
      queryParameters: query?.isEmpty ?? true ? null : query,
    );
  }

  Future<Map<String, String>> _headers({required bool auth}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (auth) {
      final token = AuthSessionService.instance.bearerToken;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<http.Response> _send(
    Future<http.Response> Function() request, {
    required bool auth,
  }) async {
    Future<http.Response> timed(Future<http.Response> Function() call) {
      return call().timeout(
        ApiConfig.requestTimeout,
        onTimeout: () => throw ApiException(
          message: 'Request timed out. Check your connection and try again.',
          statusCode: 408,
          code: 'REQUEST_TIMEOUT',
        ),
      );
    }

    var response = await timed(request);
    if (auth && response.statusCode == 401 && !_refreshing) {
      final refreshed = await _tryRefreshToken();
      if (refreshed) {
        response = await timed(request);
      }
    }
    _throwIfHttpError(response);
    return response;
  }

  Future<bool> _tryRefreshToken() async {
    if (_refreshing) return false;
    final session = AuthSessionService.instance;
    final refresh = session.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;

    _refreshing = true;
    try {
      final authApi = AuthApi(this);
      final updated = await authApi.refresh(refresh);
      await session.applyRefreshResult(updated);
      return true;
    } catch (_) {
      return false;
    } finally {
      _refreshing = false;
    }
  }

  JsonMap? _decodeBody(http.Response response) {
    if (response.body.isEmpty) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is JsonMap) return decoded;
    throw ApiException(message: 'Unexpected response format');
  }

  void _throwIfHttpError(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;

    JsonMap? json;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is JsonMap) json = decoded;
    } catch (_) {}

    if (json != null) {
      final envelope = ApiResponse<dynamic>.fromJson(json, (d) => d);
      throw ApiException(
        message: envelope.error?.message ?? 'HTTP ${response.statusCode}',
        statusCode: response.statusCode,
        code: envelope.error?.code,
        details: envelope.error?.details,
      );
    }

    throw ApiException(
      message: response.body.isNotEmpty
          ? response.body
          : 'HTTP ${response.statusCode}',
      statusCode: response.statusCode,
    );
  }

  void close() => _http.close();
}
