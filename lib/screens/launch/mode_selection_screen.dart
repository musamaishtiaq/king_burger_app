import 'package:flutter/material.dart';

import '../../models/device/app_mode.dart';
import '../../services/app_mode_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_theme_extensions.dart';
import '../../utils/layout_breakpoints.dart';

/// Subscription-only entry: pick Primary, Secondary, or Display for this device.
class ModeSelectionScreen extends StatelessWidget {
  const ModeSelectionScreen({
    super.key,
    required this.onModeSelected,
  });

  final VoidCallback onModeSelected;

  Future<void> _selectMode(BuildContext context, AppMode mode) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Use ${mode.label}?'),
          content: Text(
            '${mode.description}\n\n'
            '${mode == AppMode.primary ? 'You will sign in or register after choosing Primary.' : 'No owner sign-in is required — pair this device from Primary.'}\n\n'
            'You can change device mode later from Profile.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    await AppModeService.instance.setMode(mode);
    onModeSelected();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentMaxWidth(context)),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalScreenPadding(context),
                24,
                horizontalScreenPadding(context),
                24,
              ),
              children: [
                Text(
                  'Choose device mode',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Select how this device will be used in your shop. '
                  'You can change this later from Profile.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 24),
                _ModeOptionCard(
                  icon: Icons.storefront_outlined,
                  title: AppMode.primary.label,
                  description: AppMode.primary.description,
                  onTap: () => _selectMode(context, AppMode.primary),
                ),
                const SizedBox(height: 12),
                _ModeOptionCard(
                  icon: Icons.tablet_android_outlined,
                  title: AppMode.secondary.label,
                  description: AppMode.secondary.description,
                  onTap: () => _selectMode(context, AppMode.secondary),
                ),
                const SizedBox(height: 12),
                _ModeOptionCard(
                  icon: Icons.tv_outlined,
                  title: AppMode.display.label,
                  description: AppMode.display.description,
                  onTap: () => _selectMode(context, AppMode.display),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colorScheme.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.primary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: context.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
