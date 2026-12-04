import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../widgets/ui_kit.dart';
import 'server_nav.dart';

class PaymentCompleteScreen extends StatelessWidget {
  final PlacedOrder order;
  final AppSettings settings;

  const PaymentCompleteScreen({
    super.key,
    required this.order,
    required this.settings,
  });

  String _pct(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final method = order.paymentMethod?.name;
    final isCash = method?.trim().toLowerCase() == 'cash';

    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(AppDimensions.screenPadding),
        child: PrimaryButton(
          label: 'Back to home',
          onPressed: () => openServerTab(context, 0),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: 'Payment successful',
              subtitle: 'Order #${order.id} · Paid',
              onBack: () => openServerTab(context, 0),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.screenPadding),
                children: [
                  const NoteBanner(text: 'All settled.', type: NoteType.success),
                  const SizedBox(height: 12),
                  InfoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Amount paid', style: theme.textTheme.titleMedium),
                        Text(rs(order.total), style: theme.textTheme.headlineSmall),
                        if (method != null) ...[
                          const SizedBox(height: 8),
                          Text('Payment method', style: theme.textTheme.labelLarge),
                          Text(method),
                        ],
                        if (isCash) ...[
                          AmountRow('Cash received', rs(order.amountReceived)),
                          AmountRow('Change returned', rs(order.change)),
                        ] else if (order.paymentReference.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('Reference', style: theme.textTheme.labelLarge),
                          Text(order.paymentReference),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  InfoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(settings.restaurantName, style: theme.textTheme.titleMedium),
                        Text(
                          'Receipt #${order.id} · ${order.label}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        if (order.closedAt case final date?)
                          Text(
                            shortDateLabel(date),
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        const Divider(),
                        for (final line in order.liveItems)
                          AmountRow('${line.quantity} × ${line.item.name}', rs(line.lineTotal)),
                        AmountRow('Subtotal', rs(order.subtotal)),
                        if (order.discount > 0) AmountRow('Discount', '- ${rs(order.discount)}'),
                        if (order.serviceCharge > 0)
                          AmountRow('Service charge', rs(order.serviceCharge)),
                        AmountRow('Tax · ${_pct(order.taxPercent)}%', rs(order.tax)),
                        const Divider(),
                        AmountRow('Total', rs(order.total), bold: true),
                        const SizedBox(height: 8),
                        Text(
                          'Served by ${order.server.name}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        if (settings.receiptFooter.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            settings.receiptFooter,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
