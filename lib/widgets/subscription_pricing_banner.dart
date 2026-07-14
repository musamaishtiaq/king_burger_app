import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Short note on device-management screens — full rates from Manage subscription.
class SubscriptionPricingBanner extends StatelessWidget {
  const SubscriptionPricingBanner({
    super.key,
    this.fixedPricingSummary,
    this.estimateLine,
  });

  /// From API pricing plan or catalog; when null a generic message is shown.
  final String? fixedPricingSummary;
  final String? estimateLine;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      color: AppColors.primary.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: 20,
                  color: AppColors.primary.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 8),
                Text(
                  'Device billing',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              fixedPricingSummary ??
                  'Device fees are managed on the server. '
                  'Open Profile → Manage subscription to view your shop rates.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (estimateLine != null && estimateLine!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                estimateLine!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
