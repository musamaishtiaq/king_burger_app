/// Billing tier — free users keep the existing offline POS experience.
enum AppTier {
  free,
  subscribed;

  String get dbValue => name;

  static AppTier fromDb(String? value) {
    return value == subscribed.name ? AppTier.subscribed : AppTier.free;
  }
}
