import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../models/device/app_mode.dart';
import '../screens/launch/app_launch_screen.dart';
import '../screens/launch/mode_selection_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/primary/subscription_manage_screen.dart';
import '../services/app_mode_service.dart';
import '../services/app_subscription_service.dart';
import '../services/auth_service.dart';
import '../services/auth_session_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_theme_extensions.dart';
import '../utils/layout_breakpoints.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  String _appVersion = '';
  bool _devSimulateSubscription = false;

  static const List<String> _freeFeatures = [
    'Reporting access for the last 30 days only',
    'No reporting sent to your email',
    'No business analysis report',
    'No database backups',
    'No import & export menu when switching to a new mobile app',
  ];

  static const List<String> _subscriptionFeatures = [
    'Multi-device cloud sync (Primary, Secondary, Display)',
    'Device and usage billing managed on server',
    'Monthly subscription periods with billing history',
    'Reporting access for the last 1 year',
    'Reporting sent to your email',
    'Business analysis report included',
    'Database backups included',
  ];

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
    _loadDeveloperSettings();
    AppSubscriptionService.instance.addListener(_onSubscriptionChanged);
    AppModeService.instance.addListener(_onModeChanged);
  }

  @override
  void dispose() {
    AppSubscriptionService.instance.removeListener(_onSubscriptionChanged);
    AppModeService.instance.removeListener(_onModeChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onModeChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _loadDeveloperSettings() async {
    final enabled =
        await AppSubscriptionService.instance.devSimulateSubscriptionEnabled();
    if (!mounted) return;
    setState(() => _devSimulateSubscription = enabled);
  }

  Future<void> _loadAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() => _appVersion = packageInfo.version);
  }

  Future<void> _toggleDevSubscription(bool enabled) async {
    await AppSubscriptionService.instance.setDevSimulateSubscription(enabled);
    if (!mounted) return;
    setState(() => _devSimulateSubscription = enabled);
    AppLaunchController.instance.requestRestart();
  }

  Future<void> _openDeviceModeSelection() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ModeSelectionScreen(
          onModeSelected: () {
            Navigator.pop(context);
            AppLaunchController.instance.requestRestart();
          },
        ),
      ),
    );
  }

  Future<void> _openPrimarySignIn() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          onAuthenticated: () {
            Navigator.pop(context);
            AppLaunchController.instance.requestRestart();
          },
        ),
      ),
    );
  }

  String _modeSubtitle(AppModeService modeService) {
    if (!modeService.isConfigured) return 'Not configured yet';
    final lines = <String>['Device ID: ${modeService.deviceUuid}'];
    switch (modeService.appMode) {
      case AppMode.secondary:
        if (modeService.isSecondaryPaired) {
          lines.add('Paired: ${modeService.secondaryPairingRefKey}');
        } else {
          lines.add('Not paired to a secondary account');
        }
      case AppMode.display:
        if (modeService.pairedLcdLocalId != null) {
          lines.add('LCD paired');
        } else {
          lines.add('LCD not paired');
        }
      case AppMode.primary:
        if (!AuthSessionService.instance.hasOwnerSession) {
          lines.add('Sign in or register required');
        }
      case AppMode.none:
        break;
    }
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final subscription = AppSubscriptionService.instance;
    final modeService = AppModeService.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalScreenPadding(context),
              12,
              horizontalScreenPadding(context),
              rootTabBodyBottomScrollPadding(context),
            ),
            children: [
              Text(
                'Choose the plan that fits your business',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              const _PlanCard(
                title: 'Free',
                icon: Icons.person_outline,
                accentColor: null,
                features: _freeFeatures,
                showComingSoon: false,
              ),
              const SizedBox(height: 12),
              const _PlanCard(
                title: 'Subscription',
                icon: Icons.workspace_premium_outlined,
                accentColor: AppColors.primary,
                features: _subscriptionFeatures,
                showComingSoon: false,
              ),
              const SizedBox(height: 24),
              Text(
                'Device mode',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.devices_outlined),
                  title: Text(
                    modeService.isConfigured
                        ? modeService.appMode.label
                        : 'Not configured',
                  ),
                  subtitle: Text(
                    modeService.isConfigured
                        ? _modeSubtitle(modeService)
                        : 'Choose Primary, Secondary, or Display for this device.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openDeviceModeSelection,
                ),
              ),
              if (modeService.appMode == AppMode.primary &&
                  !AuthSessionService.instance.hasOwnerSession) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _openPrimarySignIn,
                  icon: const Icon(Icons.login),
                  label: const Text('Sign in or register'),
                ),
              ],
              if (AuthSessionService.instance.hasOwnerSession) ...[
                const SizedBox(height: 24),
                Text(
                  'Cloud account',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.cloud_done_outlined),
                    title: Text(
                      subscription.shopName ?? 'Signed in',
                    ),
                    subtitle: const Text('Shop owner account'),
                    trailing: TextButton(
                      onPressed: () async {
                        await AuthService.instance.logout();
                        if (!context.mounted) return;
                        AppLaunchController.instance.requestRestart();
                      },
                      child: const Text('Sign out'),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Subscription & billing',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: const Text('Manage subscription'),
                    subtitle: Text(
                      subscription.usageBillingModel?.label ??
                          'View devices, usage, and charges',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SubscriptionManageScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (kDebugMode) ...[
                const SizedBox(height: 24),
                Text(
                  'Developer',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: SwitchListTile(
                    title: const Text('Simulate subscription'),
                    subtitle: const Text(
                      'Test multi-device mode selection without billing.',
                    ),
                    value: _devSimulateSubscription,
                    onChanged: _toggleDevSubscription,
                  ),
                ),
              ],
              if (_appVersion.isNotEmpty) ...[
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    'Version $_appVersion',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.features,
    required this.showComingSoon,
  });

  final String title;
  final IconData icon;
  final Color? accentColor;
  final List<String> features;
  final bool showComingSoon;

  @override
  Widget build(BuildContext context) {
    final color =
        accentColor ?? Theme.of(context).colorScheme.onSurfaceVariant;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      if (showComingSoon) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Coming soon',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...features.map(
              (feature) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        feature,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
