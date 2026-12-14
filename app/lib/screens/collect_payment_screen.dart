import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/layout.dart';
import '../core/bill_calculator.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../widgets/ui_kit.dart';
import 'payment_complete_screen.dart';

class CollectPaymentScreen extends StatefulWidget {
  final PlacedOrder order;

  const CollectPaymentScreen({super.key, required this.order});

  @override
  State<CollectPaymentScreen> createState() => _CollectPaymentScreenState();
}

class _CollectPaymentScreenState extends State<CollectPaymentScreen> {
  AppSettings? _settings;
  List<PaymentMethod> _methods = [];
  int _methodIndex = 0;
  final _cashCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  String? _preset;
  bool _cashEdited = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _paying = false;
  bool _needsStatusCheck = false;
  bool _orderUnavailable = false;
  String? _error;

  PlacedOrder get _order => widget.order;
  PaymentMethod? get _method => _methods.isEmpty ? null : _methods[_methodIndex];
  bool get _isCash => _method?.name.trim().toLowerCase() == 'cash';

  double? _amount(String input) {
    final value = double.tryParse(input.replaceAll(',', '').trim());
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  double? get _discount =>
      _discountCtrl.text.trim().isEmpty ? 0 : _amount(_discountCtrl.text);

  double? get _cashReceived => _amount(_cashCtrl.text);

  BillBreakdown? get _bill {
    final method = _method;
    final settings = _settings;
    if (method == null || settings == null) return null;
    return BillCalculator.calculate(
      subtotal: _order.subtotal,
      discount: _discount ?? 0,
      method: method,
      settings: settings,
      isDineIn: _order.isDineIn,
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _refCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repository = context.read<PosRepository>();
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final (settings, methods) = await (
        repository.getSettings(),
        repository.getPaymentMethods(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _methods = methods.where((method) => method.isActive).toList();
        _methodIndex = 0;
        _loading = false;
        _suggestCash();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  void _suggestCash() {
    if (!_isCash || _cashEdited) return;
    final total = _bill?.total ?? 0;
    _cashCtrl.text = ((total / 500).ceil() * 500).toStringAsFixed(0);
  }

  void _onMethodChanged(int index) {
    if (_paying || index == _methodIndex) return;
    setState(() {
      _methodIndex = index;
      _refCtrl.clear();
      if (!_needsStatusCheck) _error = null;
      _suggestCash();
    });
  }

  void _applyDiscount(String? preset, double amount) {
    if (_paying) return;
    setState(() {
      _preset = preset;
      _discountCtrl.text = preset == null ? '' : amount.toStringAsFixed(0);
      _suggestCash();
    });
  }

  bool get _canPay {
    final bill = _bill;
    final discount = _discount;
    if (bill == null || discount == null || discount > _order.subtotal ||
        _orderUnavailable || !_order.isActive || _needsStatusCheck) {
      return false;
    }
    final cash = _cashReceived;
    return _isCash ? cash != null && cash >= bill.total : _refCtrl.text.trim().isNotEmpty;
  }

  Future<void> _pay() async {
    if (_paying || !_canPay) return;
    final repository = context.read<PosRepository>();
    FocusScope.of(context).unfocus();
    setState(() {
      _paying = true;
      _error = null;
    });
    try {
      final paid = await repository.payOrder(
        orderId: _order.id,
        method: _method!,
        discount: _discount!,
        amountReceived: _isCash ? _cashReceived! : _bill!.total,
        reference: _isCash ? '' : _refCtrl.text.trim(),
      );
      if (mounted) _openReceipt(paid);
    } on PosRuleException catch (e) {
      // Rejected by a rule (e.g. method turned off on another phone): show why.
      if (mounted) await _checkStatus(repository, rejected: e.message);
    } catch (_) {
      if (mounted) await _checkStatus(repository);
    }
  }

  Future<void> _checkStatus(PosRepository repository, {String? rejected}) async {
    try {
      final orders = await repository.getOrders();
      if (!mounted) return;
      final current = orders.where((order) => order.id == _order.id).firstOrNull;
      if (current?.isPaid == true) {
        _openReceipt(current!);
      } else {
        setState(() {
          _paying = false;
          _needsStatusCheck = current == null;
          _orderUnavailable = current != null && !current.isActive;
          _error = current == null
              ? 'Could not find this order. Check its status before recording payment.'
              : _orderUnavailable
                  ? 'This order is closed.'
                  : rejected ??
                      'Payment was not confirmed. Check the payment before trying again.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _paying = false;
        _needsStatusCheck = true;
        _error = 'Could not verify payment status. Check the order before trying again.';
      });
    }
  }

  void _openReceipt(PlacedOrder order) {
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => PaymentCompleteScreen(order: order, settings: _settings!),
    ));
  }

  String _pct(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final bill = _bill;
    final method = _method;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final cash = _cashReceived;
    final discount = _discount;

    return PopScope(
      canPop: !_paying,
      child: Scaffold(
        bottomNavigationBar: keyboardOpen || bill == null || method == null
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.all(AppDimensions.screenPadding),
                child: PrimaryButton(
                  label: _needsStatusCheck
                      ? 'Check order status'
                      : _isCash
                          ? 'Confirm cash payment'
                          : 'Record ${method.name} payment',
                  loading: _paying,
                  onPressed: _needsStatusCheck
                      ? () {
                          if (_paying) return;
                          final repository = context.read<PosRepository>();
                          setState(() => _paying = true);
                          _checkStatus(repository);
                        }
                      : _canPay ? _pay : null,
                ),
              ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ScreenHeader(
                title: 'Order #${_order.id}',
                subtitle: '${_order.label} · Bill summary',
                trailing: _paying ? const SizedBox.shrink() : null,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const padding = EdgeInsets.all(AppDimensions.screenPadding);
                    final ready = !_loading && !_loadFailed && bill != null && method != null;
                    final summary = <Widget>[
                      if (_loading)
                        const Center(child: CircularProgressIndicator(
                          semanticsLabel: 'Loading payment settings',
                        ))
                      else if (_loadFailed) ...[
                        const NoteBanner(
                          text: 'Could not load payment settings.',
                          type: NoteType.error,
                        ),
                        TextButton(onPressed: _load, child: const Text('Try again')),
                      ] else if (bill == null || method == null)
                        const NoteBanner(
                          text: 'No active payment methods are configured.',
                          type: NoteType.warning,
                        )
                      else ...[
                        if (_error case final message?) ...[
                          NoteBanner(text: message, type: NoteType.error),
                          const SizedBox(height: 12),
                        ] else if (!_order.isActive) ...[
                          const NoteBanner(text: 'This order is already closed.', type: NoteType.warning),
                          const SizedBox(height: 12),
                        ],
                        InfoCard(
                          color: scheme.primaryContainer,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Amount due', style: TextStyle(color: scheme.onPrimaryContainer)),
                              Text(
                                rs(bill.total),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        InfoCard(
                          child: Column(
                            children: [
                              AmountRow('Subtotal', rs(bill.subtotal)),
                              if (bill.discount > 0) AmountRow('Discount', '- ${rs(bill.discount)}'),
                              if (bill.serviceCharge > 0)
                                AmountRow('Service charge', rs(bill.serviceCharge)),
                              AmountRow(
                                'Tax · ${_pct(bill.taxPercent)}% (${method.name})',
                                rs(bill.tax),
                              ),
                              const Divider(),
                              AmountRow('Total', rs(bill.total), bold: true),
                            ],
                          ),
                        ),
                      ],
                    ];
                    final inputs = <Widget>[
                      if (ready) ...[
                        TextFormField(
                          controller: _discountCtrl,
                          readOnly: _paying,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Discount (Rs)',
                            hintText: '0',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                          ),
                          onChanged: (_) => setState(() => _preset = null),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Pill(
                              label: 'No discount',
                              selected: _preset == null && discount == 0,
                              onTap: _paying ? null : () => _applyDiscount(null, 0),
                            ),
                            for (final percent in [5, 10, 15])
                              Pill(
                                label: '$percent% off',
                                selected: _preset == '$percent%',
                                onTap: _paying ? null : () => _applyDiscount(
                                  '$percent%', (_order.subtotal * percent / 100).roundToDouble(),
                                ),
                              ),
                            Pill(
                              label: 'Rs 100 off',
                              selected: _preset == 'Rs 100',
                              onTap: _paying ? null : () => _applyDiscount('Rs 100', 100),
                            ),
                          ],
                        ),
                        if (discount == null || discount > _order.subtotal) ...[
                          const SizedBox(height: 8),
                          NoteBanner(
                            text: discount == null
                                ? 'Enter a valid discount.'
                                : 'Discount cannot be more than the subtotal',
                            type: NoteType.error,
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text('Payment method', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (index, method) in _methods.indexed)
                              Pill(
                                label: method.name,
                                selected: index == _methodIndex,
                                onTap: _paying ? null : () => _onMethodChanged(index),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_isCash) ...[
                          TextFormField(
                            key: const ValueKey('cash-received'),
                            controller: _cashCtrl,
                            readOnly: _paying,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Cash received'),
                            onChanged: (_) => setState(() => _cashEdited = true),
                          ),
                          const SizedBox(height: 8),
                          if (cash == null)
                            const NoteBanner(text: 'Enter the cash received.', type: NoteType.warning)
                          else if (cash < bill.total)
                            NoteBanner(
                              text: 'Cash still due: ${rs(bill.total - cash)}',
                              type: NoteType.warning,
                            )
                          else
                            InfoCard(child: AmountRow('Change to return', rs(cash - bill.total))),
                        ] else
                          TextFormField(
                            key: ValueKey(method.id),
                            controller: _refCtrl,
                            readOnly: _paying,
                            decoration: InputDecoration(
                              labelText: '${method.name} reference',
                              helperText: 'Enter the reference from the payment terminal or receipt.',
                              helperMaxLines: 3,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                      ],
                    ];
                    // Phone on its side: bill on the left, payment entry on the right.
                    if (ready && isLandscape(constraints)) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: ListView(padding: padding, children: summary)),
                          Expanded(
                            child: ListView(
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: padding,
                              children: inputs,
                            ),
                          ),
                        ],
                      );
                    }
                    return ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: padding,
                      children: [
                        ...summary,
                        if (ready) const SizedBox(height: 12),
                        ...inputs,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
