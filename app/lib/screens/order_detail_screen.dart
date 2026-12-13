import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/approval_dialog.dart';
import '../widgets/motion.dart';
import '../widgets/ui_kit.dart';
import 'collect_payment_screen.dart';
import 'menu_screen.dart';

/// One order: its KOTs and lines, with add-on and payment actions.
class OrderDetailScreen extends StatefulWidget {
  final int orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  PlacedOrder? _order;
  bool _loading = true;
  bool _loadFailed = false;
  String? _done;
  int _revision = 0;
  late final PosRepository _repository;
  late final Staff? _staff;

  /// This device holds the order's lock; others see it read-only meanwhile.
  bool _lockedHere = false;
  bool _locking = false;
  Timer? _heartbeat;

  @override
  void initState() {
    super.initState();
    _repository = context.read<PosRepository>();
    _staff = context.read<OrderProvider>().loggedInStaff;
    _repository.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _repository.changes.removeListener(_load);
    if (_lockedHere) {
      _repository.releaseOrder(widget.orderId).catchError((Object _) {});
    }
    super.dispose();
  }

  /// Another device holds a live lock on this order.
  OrderLock? _otherLock(PlacedOrder order) {
    final lock = order.lock;
    if (lock == null || lock.session == _repository.sessionId) return null;
    return lock.isLiveAt(DateTime.now()) ? lock : null;
  }

  bool get _canEdit {
    final staff = _staff;
    return staff != null && staff.role != StaffRoles.kitchen;
  }

  Future<void> _acquireLock(PlacedOrder order) async {
    final staff = _staff;
    if (_locking || _lockedHere || staff == null || !_canEdit || !order.isActive) return;
    if (_otherLock(order) != null) return;
    _locking = true;
    try {
      await _repository.lockOrder(order.id, staffId: staff.id);
      if (!mounted) return;
      _lockedHere = true;
      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(const Duration(seconds: 30), (_) => _renewLock());
    } catch (_) {
      // Another device opened it first: stay read-only; a later refresh tries again.
    } finally {
      _locking = false;
    }
  }

  Future<void> _renewLock() async {
    final staff = _staff;
    if (!_lockedHere || staff == null) return;
    try {
      await _repository.lockOrder(widget.orderId, staffId: staff.id);
    } catch (_) {
      // Lost it (paid, cancelled, or unlocked by a manager): show the order read-only.
      _heartbeat?.cancel();
      if (mounted) setState(() => _lockedHere = false);
    }
  }

  Future<void> _forceUnlock(PlacedOrder order) async {
    final staff = _staff;
    if (staff == null) return;
    try {
      await _repository.forceUnlockOrder(order.id, actorId: staff.id);
      if (mounted) setState(() => _done = 'Order unlock ho gaya.');
    } catch (e) {
      if (mounted) setState(() => _done = e is PosRuleException ? e.message : 'Unlock nahi hua. Dobara koshish karo.');
    }
  }

  Future<void> _assignTable(PlacedOrder order) async {
    final staff = _staff;
    if (staff == null) return;
    final List<(Hall, DiningTable)> free = [];
    try {
      for (final hall in await _repository.getHalls()) {
        for (final table in await _repository.getTables(hall.id)) {
          if (table.status == TableStatus.free) free.add((hall, table));
        }
      }
    } catch (_) {
      if (mounted) setState(() => _done = 'Tables load nahi huin. Dobara koshish karo.');
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<DiningTable>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: free.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(AppDimensions.screenPadding),
                child: Text('Abhi koi table free nahi. Thori der baad dobara dekho.'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  const ListTile(title: Text('Free table chuno')),
                  for (final (hall, table) in free)
                    ListTile(
                      leading: const Icon(Icons.table_restaurant_outlined),
                      title: Text('${hall.name} · T${table.tableNumber}'),
                      subtitle: Text('${table.capacity} seats'),
                      onTap: () => Navigator.pop(context, table),
                    ),
                ],
              ),
      ),
    );
    if (picked == null || !mounted) return;
    try {
      await _repository.assignTable(order.id, picked.id, actorId: staff.id);
      if (mounted) setState(() => _done = 'Table T${picked.tableNumber} assign ho gayi.');
    } catch (e) {
      if (mounted) setState(() => _done = e is PosRuleException ? e.message : 'Table assign nahi hui. Dobara koshish karo.');
    }
  }

  Future<void> _load() async {
    final revision = ++_revision;
    try {
      final orders = await _repository.getOrders();
      if (!mounted || revision != _revision) return;
      final order = orders.where((o) => o.id == widget.orderId).firstOrNull;
      setState(() {
        _order = order;
        _loading = false;
        _loadFailed = false;
        // Paid, cancelled or unlocked by a manager: this device no longer holds the order.
        if (_lockedHere &&
            (order == null || !order.isActive || order.lock?.session != _repository.sessionId)) {
          _lockedHere = false;
          _heartbeat?.cancel();
        }
      });
      if (order != null) unawaited(_acquireLock(order));
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _addItems(PlacedOrder order) async {
    context.read<OrderProvider>().startAddOn(order);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MenuScreen()));
    if (mounted) _load();
  }

  Future<void> _collect(PlacedOrder order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CollectPaymentScreen(order: order),
    ));
    if (mounted) _load();
  }

  Future<void> _void(PlacedOrder order, CartItem line) async {
    final ok = await showApprovalDialog(
      context,
      title: 'Void ${line.item.name}',
      actionLabel: 'Void',
      maxQuantity: line.quantity,
      onApprove: (approverId, reason, quantity) => _repository.voidItem(
        order.id,
        line.lineId,
        approverId: approverId,
        reason: reason,
        quantity: quantity,
      ),
    );
    if (ok && mounted) setState(() => _done = '${line.item.name} voided.');
  }

  Future<void> _cancel(PlacedOrder order) async {
    final ok = await showApprovalDialog(
      context,
      title: 'Cancel order #${order.id}?',
      actionLabel: 'Cancel order',
      onApprove: (approverId, reason, _) =>
          _repository.cancelOrder(order.id, approverId: approverId, reason: reason),
    );
    if (ok && mounted) setState(() => _done = 'Order cancelled.');
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final otherLock = order == null ? null : _otherLock(order);
    final canAdd = context.watch<OrderProvider>().loggedInStaff?.role != StaffRoles.kitchen &&
        otherLock == null;
    final canVoid = canAdd && order != null && order.isActive;
    final isAdmin = _staff?.isAdmin ?? false;
    return Scaffold(
      bottomNavigationBar: order == null || !order.isActive || otherLock != null
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.all(AppDimensions.screenPadding),
              child: Row(
                children: [
                  if (canAdd) ...[
                    Expanded(
                      child: SecondaryButton(label: 'Add items', onPressed: () => _addItems(order)),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    flex: 2,
                    child: order.awaitsTable
                        ? PrimaryButton(
                            label: 'Assign table',
                            onPressed: canAdd ? () => _assignTable(order) : null,
                          )
                        : PrimaryButton(label: 'Collect payment', onPressed: () => _collect(order)),
                  ),
                ],
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(title: 'Order #${widget.orderId}', subtitle: order?.label),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    if (_loadFailed) ...[
                      const NoteBanner(
                        text: 'Could not refresh this order. Showing the last available details.',
                        type: NoteType.warning,
                      ),
                      TextButton(onPressed: _load, child: const Text('Try again')),
                    ],
                    if (_loading)
                      const SkeletonList(count: 2)
                    else if (order == null)
                      const Text('Order not found.')
                    else ...[
                      if (_done case final message?) ...[
                        NoteBanner(text: message, type: NoteType.success),
                        const SizedBox(height: 8),
                      ],
                      if (otherLock != null) ...[
                        NoteBanner(
                          text: 'Order #${order.id} abhi ${otherLock.staffName} ke paas khula hai. '
                              'Yahan sirf dekh sakte ho.',
                          type: NoteType.warning,
                        ),
                        if (isAdmin)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => _forceUnlock(order),
                              icon: const Icon(Icons.lock_open_outlined),
                              label: const Text('Force unlock'),
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],
                      if (order.awaitsTable && order.isActive) ...[
                        const NoteBanner(
                          text: 'Table abhi assign nahi hui. Payment se pehle table assign karo.',
                          type: NoteType.info,
                        ),
                        const SizedBox(height: 8),
                      ],
                      NoteBanner(text: order.statusLabel),
                      if (order.cancelled case final c?) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Cancelled by ${c.approverName} · ${c.reason} · ${timeLabel(c.at)}',
                          style: TextStyle(color: Theme.of(context).colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 12),
                      for (final ticket in order.tickets) ...[
                        _TicketSection(
                          order: order,
                          ticket: ticket,
                          onVoid: canVoid ? (line) => _void(order, line) : null,
                        ),
                        const SizedBox(height: 12),
                      ],
                      InfoCard(child: AmountRow('Subtotal', rs(order.subtotal), bold: true)),
                      if (canVoid) ...[
                        const SizedBox(height: 12),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.error,
                          ),
                          onPressed: () => _cancel(order),
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Cancel order'),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketSection extends StatelessWidget {
  final PlacedOrder order;
  final KitchenTicket ticket;
  final void Function(CartItem line)? onVoid;

  const _TicketSection({required this.order, required this.ticket, required this.onVoid});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = switch (ticket.status) {
      KitchenStatus.pending => 'Sent',
      KitchenStatus.preparing => 'Preparing',
      KitchenStatus.ready => 'Ready',
      KitchenStatus.served => 'Served',
    };
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ticket.isAddOn ? 'Add-on #${ticket.batch}' : 'KOT #1'} · $status',
            style: theme.textTheme.titleSmall,
          ),
          Text(
            'Added by ${ticket.addedByName} · ${timeLabel(ticket.createdAt)}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          for (final line in order.linesOf(ticket.batch)) ...[
            const Divider(height: 20),
            _SentLine(
              line: line,
              onVoid: onVoid == null || line.isVoided ? null : () => onVoid!(line),
            ),
          ],
        ],
      ),
    );
  }
}

class _SentLine extends StatelessWidget {
  final CartItem line;
  final VoidCallback? onVoid;

  const _SentLine({required this.line, required this.onVoid});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final voided = line.voided;
    final strike = voided == null ? null : TextDecoration.lineThrough;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                '${line.quantity} × ${line.item.name}',
                style: theme.textTheme.titleSmall?.copyWith(decoration: strike),
              ),
            ),
            const SizedBox(width: 8),
            Text(rs(line.lineTotal), style: TextStyle(decoration: strike)),
          ],
        ),
        if (line.modifiers.isNotEmpty)
          Text(
            line.modifiers.map((m) => m.name).join(' · '),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        if (line.note.isNotEmpty) Text('Note: ${line.note}', style: TextStyle(color: scheme.onSurfaceVariant)),
        if (voided != null)
          Text(
            'VOID · ${voided.reason} · ${voided.approverName}, ${timeLabel(voided.at)}',
            style: TextStyle(color: scheme.error, fontSize: 12),
          ),
        if (onVoid != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onVoid,
              icon: const Icon(Icons.block, size: 18),
              label: const Text('Void'),
            ),
          ),
      ],
    );
  }
}
