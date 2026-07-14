import 'package:flutter/material.dart';

import '../models/device/app_mode.dart';
import '../services/app_mode_service.dart';
import '../utils/app_colors.dart';

/// Compact indicator of the current subscription device mode.
class ModeBanner extends StatelessWidget {
  const ModeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = AppModeService.instance.appMode;
    if (mode == AppMode.none) return const SizedBox.shrink();

    final (icon, label) = switch (mode) {
      AppMode.primary => (Icons.storefront_outlined, mode.label),
      AppMode.secondary => (Icons.tablet_android_outlined, mode.label),
      AppMode.display => (Icons.tv_outlined, mode.label),
      AppMode.none => (Icons.devices, mode.label),
    };

    return Material(
      color: AppColors.primary.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const Spacer(),
            Text(
              _pairingHint(mode),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.primary,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  static String _pairingHint(AppMode mode) {
    final service = AppModeService.instance;
    switch (mode) {
      case AppMode.secondary:
        return service.isSecondaryPaired ? 'Paired' : 'Not paired';
      case AppMode.display:
        return service.pairedLcdLocalId != null ? 'LCD paired' : 'Not paired';
      case AppMode.primary:
        return 'Shop owner';
      case AppMode.none:
        return '';
    }
  }
}
