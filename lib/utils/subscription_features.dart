import '../models/device/app_mode.dart';
import '../services/app_mode_service.dart';
import '../services/app_subscription_service.dart';

class SubscriptionFeatures {
  SubscriptionFeatures._();

  static bool get canManageLcdDevices {
    if (!AppSubscriptionService.instance.isSubscribed) return false;
    return AppModeService.instance.appMode == AppMode.primary;
  }

  static bool get canUseDisplayBoard {
    if (!AppSubscriptionService.instance.isSubscribed) return false;
    return AppModeService.instance.appMode == AppMode.display;
  }

  static bool get canManageSecondaryAccounts {
    if (!AppSubscriptionService.instance.isSubscribed) return false;
    return AppModeService.instance.appMode == AppMode.primary;
  }

  static bool get canUseSecondaryDevice {
    if (!AppSubscriptionService.instance.isSubscribed) return false;
    return AppModeService.instance.appMode == AppMode.secondary;
  }
}
