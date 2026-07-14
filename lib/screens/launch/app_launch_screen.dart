import 'package:flutter/material.dart';

import '../../models/device/app_mode.dart';
import '../../screens/mainScreen.dart';
import '../../screens/primary/primary_mode_shell.dart';
import '../../screens/secondary/secondary_mode_shell.dart';
import '../../services/app_mode_service.dart';
import '../../services/app_subscription_service.dart';
import '../../services/auth_service.dart';
import '../../services/auth_session_service.dart';
import '../display/display_mode_shell.dart';
import '../auth/login_screen.dart';

/// Resolves the first screen based on tier, auth, and configured device mode.
class AppLaunchScreen extends StatefulWidget {
  const AppLaunchScreen({super.key});

  @override
  State<AppLaunchScreen> createState() => _AppLaunchScreenState();
}

class _AppLaunchScreenState extends State<AppLaunchScreen> {
  bool _loading = true;
  Key _destinationKey = UniqueKey();
  String _routingSignature = '';

  @override
  void initState() {
    super.initState();
    AppSubscriptionService.instance.addListener(_onServicesChanged);
    AppModeService.instance.addListener(_onServicesChanged);
    AuthSessionService.instance.addListener(_onServicesChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    AppSubscriptionService.instance.removeListener(_onServicesChanged);
    AppModeService.instance.removeListener(_onServicesChanged);
    AuthSessionService.instance.removeListener(_onServicesChanged);
    super.dispose();
  }

  String _computeRoutingSignature() {
    final subscription = AppSubscriptionService.instance;
    final modeService = AppModeService.instance;

    if (!modeService.isConfigured) return 'main';

    switch (modeService.appMode) {
      case AppMode.primary:
        final needsLogin = AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: subscription.isSubscribed,
          appMode: AppMode.primary,
        );
        return needsLogin ? 'primary:login' : 'primary:shell';
      case AppMode.secondary:
        return 'secondary';
      case AppMode.display:
        return 'display';
      case AppMode.none:
        return 'main';
    }
  }

  void _onServicesChanged() {
    if (!mounted) return;
    final signature = _computeRoutingSignature();
    if (signature != _routingSignature) {
      _routingSignature = signature;
      _destinationKey = UniqueKey();
    }
    setState(() {});
  }

  Future<void> _bootstrap() async {
    await AppSubscriptionService.instance.load();
    await AuthSessionService.instance.load();
    await AppModeService.instance.load();
    if (!mounted) return;
    _routingSignature = _computeRoutingSignature();
    setState(() => _loading = false);
  }

  Future<void> _refreshRouting() async {
    await AppSubscriptionService.instance.load();
    await AuthSessionService.instance.load();
    await AppModeService.instance.load();
    if (!mounted) return;
    final signature = _computeRoutingSignature();
    if (signature != _routingSignature) {
      _routingSignature = signature;
      _destinationKey = UniqueKey();
    }
    setState(() {});
  }

  Widget _buildDestination() {
    final subscription = AppSubscriptionService.instance;
    final modeService = AppModeService.instance;

    if (!modeService.isConfigured) {
      return MainScreen();
    }

    switch (modeService.appMode) {
      case AppMode.primary:
        if (AuthService.instance.needsOwnerLoginForLaunch(
          isSubscribed: subscription.isSubscribed,
          appMode: AppMode.primary,
        )) {
          return LoginScreen(onAuthenticated: _refreshRouting);
        }
        return const PrimaryModeShell();
      case AppMode.secondary:
        return const SecondaryModeShell();
      case AppMode.display:
        return const DisplayModeShell();
      case AppMode.none:
        return MainScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return KeyedSubtree(
      key: _destinationKey,
      child: _buildDestination(),
    );
  }
}

/// Allows Profile / settings to restart routing after mode, tier, or auth changes.
class AppLaunchController {
  AppLaunchController._();

  static final AppLaunchController instance = AppLaunchController._();

  final ValueNotifier<int> restartTick = ValueNotifier<int>(0);

  void requestRestart() {
    restartTick.value++;
  }
}
