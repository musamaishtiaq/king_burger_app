import '../models/device/app_mode.dart';
import '../models/order/order_status.dart';
import '../services/app_mode_service.dart';
import '../services/app_subscription_service.dart';

/// Decides whether new orders enter the kitchen queue or complete immediately.
class OrderLifecyclePolicy {
  OrderLifecyclePolicy._();

  static bool get usesKitchenFlow {
    return usesKitchenFlowFor(
      isSubscribed: AppSubscriptionService.instance.isSubscribed,
      mode: AppModeService.instance.appMode,
    );
  }

  static bool usesKitchenFlowFor({
    required bool isSubscribed,
    required AppMode mode,
  }) {
    if (!isSubscribed) return false;
    return mode == AppMode.primary || mode == AppMode.secondary;
  }

  static OrderStatus initialStatusForNewOrder() {
    return usesKitchenFlow ? OrderStatus.queued : OrderStatus.completed;
  }

  static OrderStatus initialStatusFor({
    required bool isSubscribed,
    required AppMode mode,
  }) {
    return usesKitchenFlowFor(isSubscribed: isSubscribed, mode: mode)
        ? OrderStatus.queued
        : OrderStatus.completed;
  }

  static bool get isProcessedForNewOrder => !usesKitchenFlow;
}
