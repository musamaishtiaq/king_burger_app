import 'app_mode.dart';

class AppModeConfig {
  int? id;
  AppMode appMode;
  bool isConfigured;
  String? primaryRefKey;
  String deviceUuid;
  String? authToken;
  String? shopId;
  int? pairedLcdLocalId;
  String? pairedLcdServerDeviceId;
  String? secondaryPairingRefKey;
  String? secondaryIdentifierLetter;
  int? pairedSecondaryLocalId;
  String? pairedSecondaryAccountId;
  int? createdAtMs;

  AppModeConfig({
    this.id,
    this.appMode = AppMode.none,
    this.isConfigured = false,
    this.primaryRefKey,
    required this.deviceUuid,
    this.authToken,
    this.shopId,
    this.pairedLcdLocalId,
    this.pairedLcdServerDeviceId,
    this.secondaryPairingRefKey,
    this.secondaryIdentifierLetter,
    this.pairedSecondaryLocalId,
    this.pairedSecondaryAccountId,
    this.createdAtMs,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'app_mode': appMode.dbValue,
      'is_configured': isConfigured ? 1 : 0,
      'primary_ref_key': primaryRefKey,
      'device_uuid': deviceUuid,
      'auth_token': authToken,
      'shop_id': shopId,
      'paired_lcd_local_id': pairedLcdLocalId,
      'paired_lcd_server_device_id': pairedLcdServerDeviceId,
      'secondary_pairing_ref_key': secondaryPairingRefKey,
      'secondary_identifier_letter': secondaryIdentifierLetter,
      'paired_secondary_local_id': pairedSecondaryLocalId,
      'paired_secondary_account_id': pairedSecondaryAccountId,
      'created_at': createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory AppModeConfig.fromMap(Map<String, dynamic> map) {
    return AppModeConfig(
      id: map['id'] as int?,
      appMode: AppMode.fromDb(map['app_mode'] as String?),
      isConfigured: map['is_configured'] == 1,
      primaryRefKey: map['primary_ref_key'] as String?,
      deviceUuid: map['device_uuid'] as String,
      authToken: map['auth_token'] as String?,
      shopId: map['shop_id'] as String?,
      pairedLcdLocalId: map['paired_lcd_local_id'] as int?,
      pairedLcdServerDeviceId: map['paired_lcd_server_device_id'] as String?,
      secondaryPairingRefKey: map['secondary_pairing_ref_key'] as String?,
      secondaryIdentifierLetter: map['secondary_identifier_letter'] as String?,
      pairedSecondaryLocalId: map['paired_secondary_local_id'] as int?,
      pairedSecondaryAccountId: map['paired_secondary_account_id'] as String?,
      createdAtMs: map['created_at'] as int?,
    );
  }

  AppModeConfig copyWith({
    int? id,
    AppMode? appMode,
    bool? isConfigured,
    String? primaryRefKey,
    String? deviceUuid,
    String? authToken,
    String? shopId,
    int? pairedLcdLocalId,
    String? pairedLcdServerDeviceId,
    String? secondaryPairingRefKey,
    String? secondaryIdentifierLetter,
    int? pairedSecondaryLocalId,
    String? pairedSecondaryAccountId,
    int? createdAtMs,
    bool clearSecondaryPairing = false,
    bool clearLcdPairing = false,
  }) {
    return AppModeConfig(
      id: id ?? this.id,
      appMode: appMode ?? this.appMode,
      isConfigured: isConfigured ?? this.isConfigured,
      primaryRefKey: primaryRefKey ?? this.primaryRefKey,
      deviceUuid: deviceUuid ?? this.deviceUuid,
      authToken: authToken ?? this.authToken,
      shopId: shopId ?? this.shopId,
      pairedLcdLocalId:
          clearLcdPairing ? null : (pairedLcdLocalId ?? this.pairedLcdLocalId),
      pairedLcdServerDeviceId: clearLcdPairing
          ? null
          : (pairedLcdServerDeviceId ?? this.pairedLcdServerDeviceId),
      secondaryPairingRefKey: clearSecondaryPairing
          ? null
          : (secondaryPairingRefKey ?? this.secondaryPairingRefKey),
      secondaryIdentifierLetter: clearSecondaryPairing
          ? null
          : (secondaryIdentifierLetter ?? this.secondaryIdentifierLetter),
      pairedSecondaryLocalId: clearSecondaryPairing
          ? null
          : (pairedSecondaryLocalId ?? this.pairedSecondaryLocalId),
      pairedSecondaryAccountId: clearSecondaryPairing
          ? null
          : (pairedSecondaryAccountId ?? this.pairedSecondaryAccountId),
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }
}
