import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/bill_calculator.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/ui_kit.dart';
import 'choose_table_screen.dart';
import 'item_options_screen.dart';
import 'order_sent_screen.dart';
import 'order_type_screen.dart';

class OrderSummaryScreen extends StatefulWidget {
  const OrderSummaryScreen({super.key});

  @override
  State<OrderSummaryScreen> createState() => _OrderSummaryScreenState();
}

class _OrderSummaryScreenState extends State<OrderSummaryScreen> {
  bool _sending = false;
  bool _reviewingRetry = false;
  bool _submissionUnverified = false;
  bool _estimateUnavailable = false;
  String? _error;

  AppSettings? _settings;
  List<PaymentMethod> _methods = [];

  @override
  void initState() {
    super.initState();
    _loadTaxInfo();
  }

  Future<void> _loadTaxInfo() async {
    final repo = context.read<PosRepository>();
    try {
      final (settings, methods, menu) =
          await (repo.getSettings(), repo.getPaymentMethods(), repo.getMenuItems()).wait;
      if (!mounted) return;
      if (!_sending) context.read<OrderProvider>().syncPrices(menu);
      setState(() {
        _settings = settings;
        _methods = methods.where((method) => method.isActive).toList();
      });
    } catch (_) {
      if (mounted) setState(() => _estimateUnavailable = true);
    }
  }

  Future<void> _editItem(int index) async {
    final order = context.read<OrderProvider>();
    final current = order.cart[index];
    final updated = await ItemOptionsScreen.open(context, current.item, existing: current);
    if (!mounted || updated == null || _sending) return;
    final currentIndex = order.cart.indexOf(current);
    if (currentIndex != -1) order.updateCartItem(currentIndex, updated);
  }

  Future<void> _clearCart() async {
    final order = context.read<OrderProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Saare items hata dein?'),
        content: const Text('Cart khali ho jayega. Table aur customer wahi rahenge.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nahi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Haan, clear')),
        ],
      ),
    );
    if (mounted && !_sending && ok == true) order.clearCart();
  }

  Future<bool> _confirmRetry() async {
    _reviewingRetry = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Send this order again?'),
        content: const Text(
          'The previous attempt may have been saved. Check active orders '
          'before trying again to avoid sending a duplicate.',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send again'),
          ),
        ],
      ),
    );
    _reviewingRetry = false;
    return confirmed == true;
  }

  Future<void> _sendToKitchen() async {
    if (_sending || _reviewingRetry) return;
    final order = context.read<OrderProvider>();
    final repo = context.read<PosRepository>();
    final type = order.orderType;
    final server = order.server ?? order.loggedInStaff;
    final addOn = order.addOnTo;
    final actor = order.loggedInStaff;
    if (type == null || server == null || order.cart.isEmpty ||
        (addOn != null && actor == null) ||
        (addOn == null && order.isDineIn && order.table == null)) {
      setState(() => _error = 'Check the order items, table, and server before sending.');
      return;
    }
    if (_submissionUnverified && (!await _confirmRetry() || !mounted)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });

    final int orderId;
    int? batch;
    try {
      if (addOn != null) {
        orderId = addOn.id;
        batch = await repo.addItems(addOn.id, List.of(order.cart), actorId: actor!.id);
      } else {
        orderId = await repo.placeOrder(
          type: type,
          tableId: order.table?.id,
          serverId: server.id,
          customerName: order.customerName.isEmpty ? null : order.customerName,
          customerPhone: order.customerPhone.isEmpty ? null : order.customerPhone,
          items: List.of(order.cart),
        );
      }
    } on PosRuleException catch (e) {
      // Rejected by a rule (e.g. table taken on another phone): not saved, so no retry check.
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _submissionUnverified = true;
        _error = 'Could not verify that the order was sent. '
            'Your draft is still here. Check active orders before retrying.';
      });
      return;
    }

    if (!mounted) return;
    order.resetOrder();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => OrderSentScreen(orderId: orderId, type: type, addOnBatch: batch),
      ),
      ModalRoute.withName(OrderTypeScreen.routeName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = context.watch<OrderProvider>();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final addOn = order.addOnTo;
    final subtitle = addOn != null
        ? 'Add-on · Order #${addOn.id}'
        : order.isDineIn
        ? '${order.hall?.name ?? 'Dine-in'} · T${order.table?.tableNumber ?? '-'}'
        : 'Takeaway';

    return PopScope(
      canPop: !_sending,
      child: Scaffold(
        bottomNavigationBar: keyboardOpen
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.all(AppDimensions.screenPadding),
                child: Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Add items',
                        onPressed: _sending ? null : () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: PrimaryButton(
                        label: _submissionUnverified
                            ? 'Review and retry'
                            : addOn != null
                                ? 'Send add-on'
                                : 'Send to kitchen',
                        loading: _sending,
                        onPressed: order.cart.isEmpty ? null : _sendToKitchen,
                      ),
                    ),
                  ],
                ),
              ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ScreenHeader(
                title: 'Review order',
                subtitle: subtitle,
                trailing: _sending
                    ? const SizedBox.shrink()
                    : order.isDineIn && addOn == null
                        ? IconButton(
                            tooltip: 'Table badlo',
                            icon: const Icon(Icons.table_restaurant_outlined),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const ChooseTableScreen(changeOnly: true),
                              ),
                            ),
                          )
                        : null,
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    if (_error case final message?) ...[
                      NoteBanner(text: message, type: NoteType.error),
                      const SizedBox(height: 12),
                    ],
                    if (!order.isDineIn && addOn == null) ...[
                      TextFormField(
                        initialValue: order.customerName,
                        readOnly: _sending,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Customer name (optional)'),
                        onChanged: (value) => order.setCustomer(value.trim(), order.customerPhone),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        initialValue: order.customerPhone,
                        readOnly: _sending,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone (optional)'),
                        onChanged: (value) => order.setCustomer(order.customerName, value.trim()),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (order.cart.isEmpty)
                      const NoteBanner(text: 'Cart khali hai. Wapas ja kar items add karo.')
                    else
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _sending ? null : _clearCart,
                          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                          label: const Text('Clear cart'),
                        ),
                      ),
                    for (var index = 0; index < order.cart.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _CartLine(
                          cartItem: order.cart[index],
                          onEdit: _sending ? null : () => _editItem(index),
                          onMinus: _sending ? null : () => order.changeQty(index, -1),
                          onPlus: _sending ? null : () => order.changeQty(index, 1),
                          onDelete: _sending ? null : () => order.removeFromCart(index),
                        ),
                      ),
                    if (order.cart.isNotEmpty) ...[
                      InfoCard(child: AmountRow('Subtotal', rs(order.subtotal), bold: true)),
                      if (_settings != null && _methods.isNotEmpty)
                        _TaxPreview(
                          subtotal: order.subtotal,
                          isDineIn: order.isDineIn,
                          settings: _settings!,
                          methods: _methods,
                        ),
                      if (_estimateUnavailable) ...[
                        const SizedBox(height: 8),
                        const NoteBanner(text: 'Bill estimate is temporarily unavailable.'),
                      ],
                    ],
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

class _CartLine extends StatelessWidget {
  final CartItem cartItem;
  final VoidCallback? onEdit;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final VoidCallback? onDelete;

  const _CartLine({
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

class _TaxPreview extends StatelessWidget {
  final double subtotal;
  final bool isDineIn;
  final AppSettings settings;
  final List<PaymentMethod> methods;

  const _TaxPreview({
    required this.subtotal,
    required this.isDineIn,
    required this.settings,
    required this.methods,
  });

  String _pct(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bill estimate (payment ke hisaab se)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            for (final m in methods)
              Builder(builder: (_) {
                final b = BillCalculator.calculate(
                  subtotal: subtotal,
                  method: m,
                  settings: settings,
                  isDineIn: isDineIn,
                );
                final service =
                b.serviceCharge > 0 ? ' + service ${rs(b.serviceCharge)}' : '';
                return AmountRow(
                  '${m.name} (tax ${_pct(m.taxPercent)}% = ${rs(b.tax)}$service)',
                  rs(b.total),
                );
              }),
          ],
        ),
      ),
    );
  }
}
