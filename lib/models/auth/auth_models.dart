import '../subscription/billing_models.dart';

class AuthSession {
  const AuthSession({
    required this.shopId,
    required this.accessToken,
    required this.refreshToken,
    this.userId,
    this.email,
    this.role,
  });

  final String shopId;
  final String accessToken;
  final String refreshToken;
  final String? userId;
  final String? email;
  final String? role;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    return AuthSession(
      shopId: json['shopId']?.toString() ?? '',
      accessToken: json['accessToken']?.toString() ?? '',
      refreshToken: json['refreshToken']?.toString() ?? '',
      userId: user is Map ? user['userId']?.toString() : null,
      email: user is Map ? user['email']?.toString() : null,
      role: user is Map ? user['role']?.toString() : null,
    );
  }
}

class DevicePairSession {
  const DevicePairSession({
    required this.shopId,
    required this.deviceToken,
    required this.refreshToken,
    this.deviceId,
    this.secondaryAccountId,
    this.lcdDeviceId,
    this.identifierLetter,
    this.shopName,
    this.menuVersion,
    this.lcdConfig,
  });

  final String shopId;
  final String deviceToken;
  final String refreshToken;
  final String? deviceId;
  final String? secondaryAccountId;
  final String? lcdDeviceId;
  final String? identifierLetter;
  final String? shopName;
  final int? menuVersion;
  final Map<String, dynamic>? lcdConfig;

  factory DevicePairSession.fromJson(Map<String, dynamic> json) {
    final lcdConfig = json['lcdConfig'];
    return DevicePairSession(
      shopId: json['shopId']?.toString() ?? '',
      deviceToken: json['deviceToken']?.toString() ?? '',
      refreshToken: json['refreshToken']?.toString() ?? '',
      deviceId: json['deviceId']?.toString(),
      secondaryAccountId: json['secondaryAccountId']?.toString(),
      lcdDeviceId: _parseLinkedLcdDeviceId(json, lcdConfig),
      identifierLetter: json['identifierLetter']?.toString(),
      shopName: json['shopName']?.toString(),
      menuVersion: (json['menuVersion'] as num?)?.toInt(),
      lcdConfig: lcdConfig is Map<String, dynamic> ? lcdConfig : null,
    );
  }

  /// LCD config row id for GET /display-board — not the paired tablet registration id.
  String? get linkedLcdConfigId {
    if (lcdDeviceId != null && lcdDeviceId!.isNotEmpty) return lcdDeviceId;
    final config = lcdConfig;
    if (config != null) {
      final fromConfig = config['deviceId']?.toString() ??
          config['lcdDeviceId']?.toString();
      if (fromConfig != null && fromConfig.isNotEmpty) return fromConfig;
    }
    return null;
  }

  static String? _parseLinkedLcdDeviceId(
    Map<String, dynamic> json,
    dynamic lcdConfig,
  ) {
    final explicit = json['lcdDeviceId']?.toString();
    if (explicit != null && explicit.isNotEmpty) return explicit;

    final linked = json['linkedLcdDeviceId']?.toString();
    if (linked != null && linked.isNotEmpty) return linked;

    if (lcdConfig is Map) {
      final fromConfig = lcdConfig['deviceId']?.toString() ??
          lcdConfig['lcdDeviceId']?.toString();
      if (fromConfig != null && fromConfig.isNotEmpty) return fromConfig;
    }

    return null;
  }
}

class ShopProfile {
  const ShopProfile({
    required this.shopId,
    required this.name,
    required this.subscriptionStatus,
    this.shiftStartTime = '09:00',
    this.orderNumberPadding = 4,
    this.timezone,
    this.usageBillingModel,
  });

  final String shopId;
  final String name;
  final String subscriptionStatus;
  final String shiftStartTime;
  final int orderNumberPadding;
  final String? timezone;
  final UsageBillingModel? usageBillingModel;

  bool get isSubscriptionActive {
    final s = subscriptionStatus.toLowerCase();
    return s == 'active' || s == 'trial';
  }

  factory ShopProfile.fromJson(Map<String, dynamic> json) {
    return ShopProfile(
      shopId: json['shopId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      subscriptionStatus: json['subscriptionStatus']?.toString() ?? 'expired',
      shiftStartTime: json['shiftStartTime']?.toString() ?? '09:00',
      orderNumberPadding: (json['orderNumberPadding'] as num?)?.toInt() ?? 4,
      timezone: json['timezone']?.toString(),
      usageBillingModel: UsageBillingModel.fromApi(
        json['usageBillingModel']?.toString(),
      ),
    );
  }
}

class RegisterRequest {
  const RegisterRequest({
    required this.shopName,
    required this.ownerName,
    required this.email,
    required this.password,
    required this.usageBillingModel,
    this.phone,
  });

  final String shopName;
  final String ownerName;
  final String email;
  final String password;
  final UsageBillingModel usageBillingModel;
  final String? phone;

  Map<String, dynamic> toJson() => {
        'shopName': shopName,
        'ownerName': ownerName,
        'email': email,
        'password': password,
        'usageBillingModel': usageBillingModel.apiValue,
        if (phone != null && phone!.isNotEmpty) 'phone': phone,
      };
}

class LoginRequest {
  const LoginRequest({required this.email, required this.password});

  final String email;
  final String password;

  Map<String, dynamic> toJson() => {
        'email': email,
        'password': password,
      };
}
