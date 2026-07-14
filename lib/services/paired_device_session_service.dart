import '../models/device/app_mode.dart';
import 'app_mode_service.dart';
import 'auth_session_service.dart';
import 'menu_sync_service.dart';
import 'shop_hub_service.dart';
import 'sync_manager.dart';

class PairedBootstrapResult {
  const PairedBootstrapResult({required this.menuPull});

  final MenuPullResult menuPull;

  bool get menuReady => menuPull.success;
}

/// Boots cloud menu + order sync for Secondary/Display after pair or app launch.
class PairedDeviceSessionService {
  PairedDeviceSessionService._();

  static final PairedDeviceSessionService instance =
      PairedDeviceSessionService._();

  bool get appliesToCurrentMode {
    final mode = AppModeService.instance.appMode;
    return mode == AppMode.secondary || mode == AppMode.display;
  }

  Future<PairedBootstrapResult> bootstrap({
    bool forceMenuPull = true,
    bool afterRecentPair = false,
  }) async {
    if (!appliesToCurrentMode) {
      return const PairedBootstrapResult(
        menuPull: MenuPullResult(outcome: MenuPullOutcome.skipped),
      );
    }
    if (!AuthSessionService.instance.hasDeviceSession) {
      return const PairedBootstrapResult(
        menuPull: MenuPullResult(outcome: MenuPullOutcome.skipped),
      );
    }

    await AuthSessionService.instance.useDeviceTokenForRequests();

    final mode = AppModeService.instance.appMode;
    final isDisplay = mode == AppMode.display;
    final shouldPullMenu = !isDisplay || forceMenuPull;

    final menuPull = shouldPullMenu
        ? await MenuSyncService.instance.pullMenuForPairedDevice(
            force: forceMenuPull,
            afterRecentPair: afterRecentPair,
          )
        : const MenuPullResult(outcome: MenuPullOutcome.skipped);

    // Display reads live orders from GET /display-board — never block hub on menu.
    if (menuPull.success || !forceMenuPull || isDisplay) {
      SyncManager.instance.start();
      ShopHubService.instance.start();
    }

    return PairedBootstrapResult(menuPull: menuPull);
  }
}

/// Shared gate for paired Secondary/Display device JWT sessions.
bool hasPairedDeviceCloudSession({
  required AppMode appMode,
  required bool hasDeviceSession,
  required AuthTokenKind? activeTokenKind,
}) {
  if (!hasDeviceSession || activeTokenKind != AuthTokenKind.device) {
    return false;
  }
  return appMode == AppMode.secondary || appMode == AppMode.display;
}
