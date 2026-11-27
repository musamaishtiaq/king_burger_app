import 'dart:io';

import 'package:flutter/material.dart';

import 'config/api_config.dart';
import 'helper/strings.dart' as string;
import 'screens/launch/app_launch_screen.dart';
import 'services/app_mode_service.dart';
import 'services/app_settings_service.dart';
import 'services/app_subscription_service.dart';
import 'services/auth_session_service.dart';
import 'services/catalog_seed_service.dart';
import 'services/sync_manager.dart';
import 'services/shop_hub_service.dart';
import 'utils/app_orientation.dart';
import 'utils/app_theme.dart';
import 'utils/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ApiConfig.setBaseUrl(ApiConfig.hostForPlatform(isAndroid: Platform.isAndroid));
  await CatalogSeedService.instance.seedIfNeeded();
  await AppSettingsService.instance.migrateFromSharedPreferencesIfNeeded();
  await AppThemeController.instance.load();
  await AuthSessionService.instance.load();
  await AppSubscriptionService.instance.load();
  await AppModeService.instance.load();
  SyncManager.instance.start();
  ShopHubService.instance.start();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    AppThemeController.instance.addListener(_onThemeChanged);
    AppLaunchController.instance.restartTick.addListener(_onLaunchRestart);
    AuthSessionService.instance.addListener(_onSyncServicesChanged);
    AppSubscriptionService.instance.addListener(_onSyncServicesChanged);
  }

  @override
  void dispose() {
    AppThemeController.instance.removeListener(_onThemeChanged);
    AppLaunchController.instance.restartTick.removeListener(_onLaunchRestart);
    AuthSessionService.instance.removeListener(_onSyncServicesChanged);
    AppSubscriptionService.instance.removeListener(_onSyncServicesChanged);
    SyncManager.instance.stop();
    ShopHubService.instance.stop();
    super.dispose();
  }

  void _onSyncServicesChanged() {
    if (SyncManager.instance.canSync) {
      SyncManager.instance.start();
      ShopHubService.instance.start();
    } else {
      SyncManager.instance.stop();
      ShopHubService.instance.stop();
    }
  }

  void _onThemeChanged() => setState(() {});

  void _onLaunchRestart() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final themeController = AppThemeController.instance;
    return OrientationPolicy(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: string.AppStrings.appName,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeController.themeMode,
        home: AppLaunchScreen(
          key: ValueKey(AppLaunchController.instance.restartTick.value),
        ),
      ),
    );
  }
}
