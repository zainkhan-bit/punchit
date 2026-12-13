import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import 'ui_kit.dart';

class OrderCard extends StatelessWidget {
  final PlacedOrder order;
  final VoidCallback? onTap;

  const OrderCard({super.key, required this.order, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final success = isDark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final warning = isDark ? AppColors.darkWarning : AppColors.lightWarning;
    final error = isDark ? AppColors.darkError : AppColors.lightError;
    final statusColors = switch (order.status) {
      OrderStatus.paid => success,
      OrderStatus.cancelled => error,
      OrderStatus.billed => warning,
      OrderStatus.open => switch (order.kitchenStatus) {
        KitchenStatus.ready => success,
        KitchenStatus.served => warning,
        _ => (
          foreground: scheme.onPrimaryContainer,
          background: scheme.primaryContainer,
        ),
      },
    };
    final time = order.closedAt ?? order.createdAt;

    return Semantics(
      button: onTap != null,
      child: InfoCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${countLabel(order.itemCount, 'item')} · ${timeLabel(time)} · ${order.server.name}',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: statusColors.background,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        order.statusLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: statusColors.foreground,
                        ),
                      ),
                    ),
                  ),
                  if (order.awaitsTable && order.isActive) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Table assign karo',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: warning.foreground,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    order.isPaid
                        ? rs(order.total)
                        : '${rs(order.subtotal)} + tax',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
  }
}
