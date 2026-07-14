import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/endpoints/subscription_api.dart';
import '../../models/device/app_mode.dart';
import '../../models/subscription/billing_models.dart';
import '../../services/app_mode_service.dart';
import '../../services/app_subscription_service.dart';
import '../../services/auth_session_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';
import '../../utils/subscription_format.dart';

/// Primary owner view — displays subscription data from API only.
class SubscriptionManageScreen extends StatefulWidget {
  const SubscriptionManageScreen({super.key});

  @override
  State<SubscriptionManageScreen> createState() =>
      _SubscriptionManageScreenState();
}

class _SubscriptionManageScreenState extends State<SubscriptionManageScreen> {
  final SubscriptionApi _subscriptionApi =
      SubscriptionApi(ApiClient.instance);

  SubscriptionOverview? _overview;
  List<SubscriptionPeriodRecord> _periods = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    SubscriptionOverview? overview;
    List<SubscriptionPeriodRecord> periods = [];
    String? error;

    if (AuthSessionService.instance.hasOwnerSession) {
      try {
        overview = await _subscriptionApi.getSubscriptionOverview();
        periods = await _subscriptionApi.getSubscriptionPeriods();
      } on ApiException catch (e) {
        error = e.message;
      } catch (_) {
        error = 'Could not load subscription from server.';
      }
    } else {
      error = 'Sign in with your shop owner account to view subscription.';
    }

    if (!mounted) return;
    setState(() {
      _overview = overview;
      _periods = periods;
      _error = error;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    final plan = overview?.pricingPlan;
    final current = overview?.currentPeriod;
    final lifecycle = overview?.lifecycle;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscription & billing'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalScreenPadding(context),
                    12,
                    horizontalScreenPadding(context),
                    24,
                  ),
                  children: [
                    if (AppModeService.instance.appMode != AppMode.primary)
                      Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: const ListTile(
                          leading: Icon(Icons.info_outline),
                          title: Text('Primary device only'),
                          subtitle: Text(
                            'Sign in on the Primary device to manage subscription.',
                          ),
                        ),
                      ),
                    if (lifecycle?.message != null) ...[
                      Card(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        child: ListTile(
                          leading: const Icon(Icons.schedule_outlined),
                          title: Text(_lifecycleTitle(lifecycle!.phase)),
                          subtitle: Text(lifecycle.message!),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _SectionHeader(title: 'Account'),
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.workspace_premium_outlined,
                          color: AppColors.primary,
                        ),
                        title: Text(
                          overview?.shopName ??
                              AppSubscriptionService.instance.shopName ??
                              'Shop subscription',
                        ),
                        subtitle: Text(
                          overview != null
                              ? 'Status: ${overview.subscriptionStatus}'
                              : 'Status unavailable',
                        ),
                      ),
                    ),
                    if (plan != null) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(title: 'Pricing plan (from server)'),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (plan.fixedPricingSummary != null &&
                                  plan.fixedPricingSummary!.isNotEmpty)
                                Text(plan.fixedPricingSummary!),
                              if (plan.usagePricingSummary != null &&
                                  plan.usagePricingSummary!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(plan.usagePricingSummary!),
                              ],
                              const SizedBox(height: 12),
                              _BillingRow(
                                label: 'Usage model',
                                value: plan.usageBillingModel.apiValue,
                              ),
                              if (plan.perOrderRate != null)
                                _BillingRow(
                                  label: 'Per-order rate',
                                  value: SubscriptionFormat.money(
                                    plan.perOrderRate!,
                                    currency: plan.currency,
                                  ),
                                ),
                              if (plan.salesPercentRate != null)
                                _BillingRow(
                                  label: 'Sales rate',
                                  value:
                                      '${(plan.salesPercentRate! * 100).toStringAsFixed(2)}%',
                                ),
                              _BillingRow(
                                label: 'On-demand minimum',
                                value: SubscriptionFormat.money(
                                  plan.onDemandMinimum,
                                  currency: plan.currency,
                                ),
                              ),
                              if (plan.effectiveFromUtc != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    'Effective from ${plan.effectiveFromUtc}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: context
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (current != null) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(title: 'Current billing period'),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _BillingRow(
                                label: 'Period',
                                value: SubscriptionFormat.periodRange(
                                  current.periodStart,
                                  current.periodEnd,
                                ),
                              ),
                              _BillingRow(
                                label: 'Status',
                                value: current.status.label,
                              ),
                              _BillingRow(
                                label: 'Synced orders',
                                value: '${current.syncedOrderCount}',
                              ),
                              _BillingRow(
                                label: 'Synced sales',
                                value: SubscriptionFormat.money(
                                  current.syncedSalesTotal,
                                  currency: current.currency,
                                ),
                              ),
                              _BillingRow(
                                label: 'Fixed device charge',
                                value: SubscriptionFormat.money(
                                  current.fixedDeviceCharge,
                                  currency: current.currency,
                                ),
                              ),
                              _BillingRow(
                                label: 'On-demand charge',
                                value: SubscriptionFormat.money(
                                  current.onDemandCharge,
                                  currency: current.currency,
                                ),
                              ),
                              if (current.onDemandMinimumApplied)
                                Text(
                                  'On-demand minimum applied this period',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: context
                                            .colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              const Divider(height: 20),
                              _BillingRow(
                                label: 'Period total',
                                value: SubscriptionFormat.money(
                                  current.totalCharge,
                                  currency: current.currency,
                                ),
                                emphasized: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (_periods.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(title: 'Billing history'),
                      ..._periods.map(
                        (period) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              SubscriptionFormat.periodRange(
                                period.periodStart,
                                period.periodEnd,
                              ),
                            ),
                            subtitle: Text(
                              '${period.status.label} · '
                              '${SubscriptionFormat.money(period.totalCharge, currency: period.currency)}',
                            ),
                            trailing: period.paidAtUtc != null
                                ? const Icon(Icons.check_circle_outline)
                                : null,
                          ),
                        ),
                      ),
                    ],
                    if (overview == null && _error == null)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No subscription data from server.'),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Rates and billing periods are managed on the server. '
                      'Contact support if your plan or usage model needs to change.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  String _lifecycleTitle(SubscriptionLifecyclePhase phase) {
    switch (phase) {
      case SubscriptionLifecyclePhase.beforePeriodEnd:
        return 'Current period';
      case SubscriptionLifecyclePhase.atPeriodEnd:
        return 'Period ending';
      case SubscriptionLifecyclePhase.gracePeriod:
        return 'Payment grace period';
      case SubscriptionLifecyclePhase.afterExpiry:
        return 'Subscription expired';
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _BillingRow extends StatelessWidget {
  const _BillingRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = emphasized
        ? Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            )
        : Theme.of(context).textTheme.bodyMedium;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
