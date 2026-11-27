/// Preference / app_settings keys used across settings and order flows.
class AppPrefs {
  AppPrefs._();

  /// Marker written to [app_settings] after a one-time SharedPreferences copy.
  static const String settingsMigratedToDb = 'settingsMigratedToDb';

  // Printer / store
  static const String storeName = 'storeName';
  static const String receiptLogoPath = 'receiptLogoPath';
  static const String printerIp = 'printerIp';
  static const String timeLimit = 'timeLimit';
  static const String enableDelete = 'enableDelete';
  static const String enableReporting = 'enableReporting';
  static const String defaultHomeDeliveryEnabled = 'defaultHomeDeliveryEnabled';
  static const String appThemeMode = 'appThemeMode';
  static const String appLetter = 'appLetter';
  static const String orderNoMaxLength = 'orderNoMaxLength';

  // Slip toggles (Settings screen)
  static const String customerSlipEnabled = 'customerSlipEnabled';
  static const String internalSlipEnabled = 'internalSlipEnabled';
  static const String custOrderDetails = 'custOrderDetails';
  static const String custOrderItemsFull = 'custOrderItemsFull';
  static const String custOrderItemsCount = 'custOrderItemsCount';
  static const String custPayment = 'custPayment';
  static const String intOrderDetails = 'intOrderDetails';
  static const String intOrderItemsFull = 'intOrderItemsFull';
  static const String intOrderItemsCount = 'intOrderItemsCount';
  static const String intPayment = 'intPayment';

  /// Runtime anchor for shift order-number dedup window (not a UI setting).
  static const String orderDedupAnchorEpochMs = 'orderDedupAnchorEpochMs';

  /// Operational keys copied from SharedPreferences → SQLite on upgrade.
  static const List<String> operationalKeys = [
    storeName,
    receiptLogoPath,
    printerIp,
    timeLimit,
    enableDelete,
    enableReporting,
    defaultHomeDeliveryEnabled,
    appThemeMode,
    appLetter,
    orderNoMaxLength,
    customerSlipEnabled,
    internalSlipEnabled,
    custOrderDetails,
    custOrderItemsFull,
    custOrderItemsCount,
    custPayment,
    intOrderDetails,
    intOrderItemsFull,
    intOrderItemsCount,
    intPayment,
    orderDedupAnchorEpochMs,
  ];
}
