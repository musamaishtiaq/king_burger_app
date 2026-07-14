import 'package:flutter/material.dart';

import '../models/order/order_status.dart';
import '../utils/app_colors.dart';
import '../utils/app_theme_extensions.dart';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = _style(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  static (String, Color) _style(OrderStatus status) {
    switch (status) {
      case OrderStatus.queued:
        return ('Queued', AppColors.primary);
      case OrderStatus.processing:
        return ('Processing', const Color(0xFFE65100));
      case OrderStatus.ready:
        return ('Ready', const Color(0xFF1565C0));
      case OrderStatus.completed:
        return ('Completed', const Color(0xFF1B5E20));
      case OrderStatus.cancelled:
        return ('Cancelled', AppColors.error);
    }
  }
}

String orderStatusLabel(OrderStatus status) {
  switch (status) {
    case OrderStatus.queued:
      return 'Queued';
    case OrderStatus.processing:
      return 'Processing';
    case OrderStatus.ready:
      return 'Ready for pickup';
    case OrderStatus.completed:
      return 'Completed';
    case OrderStatus.cancelled:
      return 'Cancelled';
  }
}

Color orderStatusColor(BuildContext context, OrderStatus status) {
  switch (status) {
    case OrderStatus.queued:
      return AppColors.primary;
    case OrderStatus.processing:
      return const Color(0xFFE65100);
    case OrderStatus.ready:
      return const Color(0xFF1565C0);
    case OrderStatus.completed:
      return context.extras.success;
    case OrderStatus.cancelled:
      return AppColors.error;
  }
}
