class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.details,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, dynamic>? details;

  bool get isUnauthorized => statusCode == 401 || code == 'UNAUTHORIZED';
  bool get isForbidden => statusCode == 403 || code == 'FORBIDDEN';
  bool get isNotFound => statusCode == 404 || code == 'NOT_FOUND';
  bool get isDeviceRevoked => code == 'DEVICE_REVOKED';
  bool get isMenuLoadFailed => code == 'MENU_LOAD_FAILED';
  bool get isPairingAssignmentExpired => code == 'PAIRING_ASSIGNMENT_EXPIRED';
  bool get isDeviceTypeMismatch => code == 'DEVICE_TYPE_MISMATCH';
  bool get isSubscriptionExpired => code == 'SUBSCRIPTION_EXPIRED';
  bool get isSubscriptionSuspended => code == 'SUBSCRIPTION_SUSPENDED';
  bool get isSubscriptionInGrace => code == 'SUBSCRIPTION_IN_GRACE';

  bool get blocksCloudSync =>
      isSubscriptionExpired || isSubscriptionSuspended || isSubscriptionInGrace;

  @override
  String toString() =>
      'ApiException($statusCode, $code): $message';
}
