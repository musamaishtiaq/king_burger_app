import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/endpoints/subscription_api.dart';
import '../../models/subscription/billing_models.dart';
import '../../services/auth_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.onAuthenticated});

  final VoidCallback onAuthenticated;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final SubscriptionApi _subscriptionApi =
      SubscriptionApi(ApiClient.instance);

  bool _obscurePassword = true;
  bool _loadingCatalog = true;
  UsageBillingModel _usageBillingModel = UsageBillingModel.perOrder;
  PricingCatalog? _catalog;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _ownerNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    try {
      final catalog = await _subscriptionApi.getPricingCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        if (catalog.usageOptions.isNotEmpty) {
          _usageBillingModel = catalog.usageOptions.first.usageBillingModel;
        }
        _loadingCatalog = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCatalog = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);

    try {
      await AuthService.instance.register(
        shopName: _shopNameController.text,
        ownerName: _ownerNameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        phone: _phoneController.text,
        usageBillingModel: _usageBillingModel,
      );
      if (!mounted) return;
      widget.onAuthenticated();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = 'Could not create account. Check your connection.',
      );
    }
  }

  List<UsageBillingCatalogOption> get _usageOptions {
    final catalog = _catalog;
    if (catalog != null && catalog.usageOptions.isNotEmpty) {
      return catalog.usageOptions;
    }
    return [
      const UsageBillingCatalogOption(
        usageBillingModel: UsageBillingModel.perOrder,
        label: 'Per order',
        description:
            'Usage billed per synced order. Minimum monthly usage charge applies.',
      ),
      const UsageBillingCatalogOption(
        usageBillingModel: UsageBillingModel.salesPercent,
        label: 'Sales percentage',
        description:
            'Usage billed as a percentage of synced sales. Minimum monthly usage charge applies.',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final busy = AuthService.instance.isBusy;
    final catalog = _catalog;

    return Scaffold(
      appBar: AppBar(title: const Text('Register shop')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalScreenPadding(context),
                16,
                horizontalScreenPadding(context),
                24,
              ),
              children: [
                Text(
                  'Set up King Burger cloud',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Register on the Primary device. Pricing is loaded from the server.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 20),
                if (_loadingCatalog)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  _PricingInfoCard(
                    title: 'Fixed device fees',
                    body: catalog?.fixedPricingSummary.isNotEmpty == true
                        ? catalog!.fixedPricingSummary
                        : 'Loading pricing from server…',
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'On-demand usage billing',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose your usage model at registration. '
                    'Rates and minimums are set on the server and may be updated for your shop by support.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 12),
                  ..._usageOptions.map(
                    (option) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _UsageBillingOptionCard(
                        option: option,
                        groupValue: _usageBillingModel,
                        onSelected: (value) =>
                            setState(() => _usageBillingModel = value),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _shopNameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Shop name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _ownerNameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Owner name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Required';
                          if (!v.contains('@')) return 'Invalid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone (optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.length < 8) {
                            return 'At least 8 characters';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy || _loadingCatalog ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Create account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PricingInfoCard extends StatelessWidget {
  const _PricingInfoCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.primary.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(body, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _UsageBillingOptionCard extends StatelessWidget {
  const _UsageBillingOptionCard({
    required this.option,
    required this.groupValue,
    required this.onSelected,
  });

  final UsageBillingCatalogOption option;
  final UsageBillingModel groupValue;
  final ValueChanged<UsageBillingModel> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = groupValue == option.usageBillingModel;

    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.08)
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => onSelected(option.usageBillingModel),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected ? AppColors.primary : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      option.description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
