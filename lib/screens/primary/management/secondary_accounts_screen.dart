import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/device/secondary_account.dart';
import '../../../services/app_mode_service.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/app_theme_extensions.dart';
import '../../../utils/layout_breakpoints.dart';
import '../../../utils/subscription_features.dart';
import '../../../services/secondary_accounts_service.dart';
import '../../../services/shop_hub_service.dart';
import '../../../widgets/subscription_pricing_banner.dart';
import 'secondary_account_form_screen.dart';
import '../pairing/primary_link_device_screen.dart';

class SecondaryAccountsScreen extends StatefulWidget {
  const SecondaryAccountsScreen({super.key});

  @override
  State<SecondaryAccountsScreen> createState() => _SecondaryAccountsScreenState();
}

class _SecondaryAccountsScreenState extends State<SecondaryAccountsScreen> {
  List<SecondaryAccount> _accounts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    ShopHubService.instance.addListener(_onHubEvent);
    _loadAccounts();
  }

  @override
  void dispose() {
    ShopHubService.instance.removeListener(_onHubEvent);
    super.dispose();
  }

  void _onHubEvent() {
    if (mounted) _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    setState(() => _loading = true);
    final accounts = await SecondaryAccountsService.instance.listAccounts();
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _loading = false;
    });
  }

  Future<void> _openForm([SecondaryAccount? account]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SecondaryAccountFormScreen(account: account),
      ),
    );
    if (saved == true) await _loadAccounts();
  }

  Future<void> _openPairing(SecondaryAccount account) async {
    final linked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PrimaryLinkDeviceScreen.secondary(account: account),
      ),
    );
    if (linked == true) await _loadAccounts();
  }

  Future<void> _toggleActive(SecondaryAccount account) async {
    await SecondaryAccountsService.instance.updateAccount(
      account.copyWith(isActive: !account.isActive, pairedAtMs: null),
    );
    if (AppModeService.instance.pairedSecondaryLocalId == account.localId) {
      await AppModeService.instance.clearSecondaryPairing();
    }
    await _loadAccounts();
  }

  Future<void> _deleteAccount(SecondaryAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove secondary account'),
        content: Text(
          'Remove letter ${account.identifierLetter}? '
          'Paired devices will need to pair again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || account.localId == null) return;

    if (AppModeService.instance.pairedSecondaryLocalId == account.localId) {
      await AppModeService.instance.clearSecondaryPairing();
    }
    await SecondaryAccountsService.instance.deactivateAccount(account);
    await _loadAccounts();
  }

  @override
  Widget build(BuildContext context) {
    if (!SubscriptionFeatures.canManageSecondaryAccounts) {
      return Scaffold(
        appBar: AppBar(title: const Text('Secondary accounts')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Secondary account management is available on a subscription Primary account.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Secondary accounts'),
        actions: [
          IconButton(onPressed: _loadAccounts, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_secondary_accounts',
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add account'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const SubscriptionPricingBanner(),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(maxWidth: contentMaxWidth(context)),
                      child: _accounts.isEmpty
                          ? _EmptyAccounts(onAdd: () => _openForm())
                          : ListView.builder(
                              padding: EdgeInsets.fromLTRB(
                                horizontalScreenPadding(context),
                                12,
                                horizontalScreenPadding(context),
                                96,
                              ),
                              itemCount: _accounts.length,
                              itemBuilder: (context, index) {
                                final account = _accounts[index];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: account.isActive
                                          ? AppColors.primary
                                              .withValues(alpha: 0.12)
                                          : context.extras.mutedFill,
                                      child: Text(
                                        account.identifierLetter,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: account.isActive
                                              ? AppColors.primary
                                              : context
                                                  .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      account.displayName?.isNotEmpty == true
                                          ? account.displayName!
                                          : 'Counter ${account.identifierLetter}',
                                    ),
                                    subtitle: Text(
                                      'Orders: ${account.orderNumberExample} · Ref ${account.referenceKey}'
                                      '${account.isActive ? '' : ' · Inactive'}',
                                    ),
                                    trailing: PopupMenuButton<String>(
                                      onSelected: (value) async {
                                        switch (value) {
                                          case 'edit':
                                            await _openForm(account);
                                            break;
                                          case 'pairing':
                                            await _openPairing(account);
                                            break;
                                          case 'copy':
                                            await Clipboard.setData(
                                              ClipboardData(
                                                text: account.referenceKey,
                                              ),
                                            );
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Reference key copied',
                                                  ),
                                                ),
                                              );
                                            }
                                            break;
                                          case 'toggle':
                                            await _toggleActive(account);
                                            break;
                                          case 'delete':
                                            await _deleteAccount(account);
                                            break;
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit'),
                                        ),
                                        const PopupMenuItem(
                                          value: 'pairing',
                                          child: Text('Link tablet'),
                                        ),
                                        const PopupMenuItem(
                                          value: 'copy',
                                          child: Text('Copy reference key'),
                                        ),
                                        PopupMenuItem(
                                          value: 'toggle',
                                          child: Text(
                                            account.isActive
                                                ? 'Deactivate'
                                                : 'Activate',
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Remove'),
                                        ),
                                      ],
                                    ),
                                    onTap: () => _openForm(account),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _EmptyAccounts extends StatelessWidget {
  const _EmptyAccounts({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.tablet_android_outlined,
              size: 64,
              color: AppColors.primary.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 12),
            Text(
              'No secondary accounts',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Add order-taking counters (B, C, …) and pair extra devices using each reference key.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onAdd, child: const Text('Add secondary account')),
          ],
        ),
      ),
    );
  }
}
