import 'api_exception.dart';

class ApiResponse<T> {
  const ApiResponse({
    required this.success,
    this.data,
    this.error,
    this.meta,
  });

  final bool success;
  final T? data;
  final ApiErrorBody? error;
  final Map<String, dynamic>? meta;

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> data) parseData,
  ) {
    final success = json['success'] == true;
    final errorJson = json['error'];
    ApiErrorBody? error;
    if (errorJson is Map<String, dynamic>) {
      error = ApiErrorBody.fromJson(errorJson);
    }

    T? data;
    if (success && json['data'] != null) {
      final raw = json['data'];
      if (raw is Map<String, dynamic>) {
        data = parseData(raw);
      }
    }

    final meta = json['meta'];
    return ApiResponse(
      success: success,
      data: data,
      error: error,
      meta: meta is Map<String, dynamic> ? meta : null,
    );
  }

  T requireData() {
    if (!success || data == null) {
      throw ApiException(
        message: error?.message ?? 'Request failed',
        code: error?.code,
        details: error?.details,
      );
    }
    return data as T;
  }
}

class ApiErrorBody {
  const ApiErrorBody({
    required this.code,
    required this.message,
    this.details,
  });

  final String code;
  final String message;
  final Map<String, dynamic>? details;

  factory ApiErrorBody.fromJson(Map<String, dynamic> json) {
    final details = json['details'];
    return ApiErrorBody(
      code: json['code']?.toString() ?? 'UNKNOWN',
      message: json['message']?.toString() ?? 'Unknown error',
      details: details is Map<String, dynamic> ? details : null,
    );
  }
}
