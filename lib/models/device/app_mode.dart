/// Operational mode for subscription multi-device deployments.
enum AppMode {
  none,
  primary,
  secondary,
  display;

  String get dbValue => name;

  static AppMode fromDb(String? value) {
    switch (value) {
      case 'primary':
        return AppMode.primary;
      case 'secondary':
        return AppMode.secondary;
      case 'display':
        return AppMode.display;
      default:
        return AppMode.none;
    }
  }

  String get label {
    switch (this) {
      case AppMode.primary:
        return 'Primary Account';
      case AppMode.secondary:
        return 'Secondary Account';
      case AppMode.display:
        return 'Order Display Screen';
      case AppMode.none:
        return 'Not configured';
    }
  }

  String get description {
    switch (this) {
      case AppMode.primary:
        return 'Full shop management, menu, orders, devices, and reports.';
      case AppMode.secondary:
        return 'Order taking on an additional device paired to your shop.';
      case AppMode.display:
        return 'Kitchen LCD board for queue, prep, and item totals.';
      case AppMode.none:
        return '';
    }
  }
}
