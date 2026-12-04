import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import 'ui_kit.dart';

/// One unsent cart line: item, options, note, line total, qty +/- and remove.
/// Tap to edit; swipe left to remove. Used on Review and in the menu's cart panel.
class CartLine extends StatelessWidget {
  final CartItem cartItem;
  final VoidCallback? onEdit;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final VoidCallback? onDelete;

  const CartLine({
    super.key,
    required this.cartItem,
    required this.onEdit,
    required this.onMinus,
    required this.onPlus,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = cartItem;
    const target = BoxConstraints(
      minWidth: AppDimensions.minTouchTarget,
      minHeight: AppDimensions.minTouchTarget,
    );
    return Dismissible(
      key: ObjectKey(item),
      direction: onDelete == null ? DismissDirection.none : DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        ),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      onDismissed: (_) => onDelete?.call(),
      child: InfoCard(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${item.quantity} × ${item.item.name}', style: theme.textTheme.titleMedium),
            if (item.modifiers.isNotEmpty)
              Text(
                item.modifiers.map((modifier) => modifier.price > 0
                    ? '${modifier.name} (+${rs(modifier.price)})'
                    : modifier.name).join(' · '),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            if (item.note.isNotEmpty)
              Text(item.note, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(rs(item.lineTotal), style: theme.textTheme.titleSmall),
            Wrap(
              spacing: 4,
              children: [
                IconButton(
                  constraints: target,
                  tooltip: 'Decrease quantity',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: onMinus,
                ),
                IconButton(
                  constraints: target,
                  tooltip: 'Increase quantity',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: onPlus,
                ),
                IconButton(
                  constraints: target,
                  tooltip: 'Remove item',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
