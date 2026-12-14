import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/layout.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui_kit.dart';

enum _QueueFilter { all, pending, preparing }

/// One KOT on screen: the ticket and the order it belongs to.
typedef _Kot = ({PlacedOrder order, KitchenTicket ticket});

String _kotKey(_Kot k) => '${k.order.id}-${k.ticket.batch}';

class KitchenQueueScreen extends StatefulWidget {
  const KitchenQueueScreen({super.key});

  @override
  State<KitchenQueueScreen> createState() => _KitchenQueueScreenState();
}

class _KitchenQueueScreenState extends State<KitchenQueueScreen> {
  List<_Kot> _tickets = [];
  List<_Kot> _history = [];
  int _tab = 0;
  _QueueFilter _filter = _QueueFilter.all;
  String? _banner;
  NoteType _bannerType = NoteType.success;
  String? _busyKey;
  bool _loading = true;
  bool _loadFailed = false;
  int _loadRevision = 0;
  Timer? _timer;
  DateTime? _lastUpdated;
  late final PosRepository _repository;

  @override
  void initState() {
    super.initState();
    _repository = context.read<PosRepository>();
    _repository.changes.addListener(_load);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _repository.changes.removeListener(_load);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final revision = ++_loadRevision;
    try {
      final orders = await _repository.getOrders();
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _lastUpdated = DateTime.now();
        // Cancelled orders stay until the kitchen dismisses their open tickets.
        _tickets = [
          for (final order in orders)
            if (order.isActive || order.status == OrderStatus.cancelled)
              for (final ticket in order.tickets)
                if (ticket.status != KitchenStatus.served) (order: order, ticket: ticket),
        ]..sort((a, b) => a.ticket.createdAt.compareTo(b.ticket.createdAt));
        _history = [
          for (final order in orders)
            for (final ticket in order.tickets)
              if (ticket.status == KitchenStatus.served)
                (order: order, ticket: ticket),
        ]..sort((a, b) => b.ticket.createdAt.compareTo(a.ticket.createdAt));
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Iterable<_Kot> _withStatus(KitchenStatus status) =>
      _tickets.where((k) => k.ticket.status == status);

  Future<void> _setStatus(_Kot kot, KitchenStatus expected) async {
    if (_busyKey != null || !_canAct) return;
    final order = kot.order;
    final batch = kot.ticket.batch;
    final orderId = order.id;
    final ref = batch == 1 ? 'Order #$orderId' : 'Order #$orderId add-on #$batch';
    final current = _tickets.where((k) => _kotKey(k) == _kotKey(kot)).firstOrNull;
    if (current == null || current.ticket.status != expected) {
      setState(() {
        _banner = 'This ticket has changed. Refresh the queue before trying again.';
        _bannerType = NoteType.warning;
      });
      await _load();
      return;
    }
    // A cancelled or fully voided ticket only needs to be cleared away.
    final dismiss = _isDismiss(kot);
    final status = dismiss
        ? KitchenStatus.served
        : switch (expected) {
            KitchenStatus.pending => KitchenStatus.preparing,
            KitchenStatus.preparing => KitchenStatus.ready,
            KitchenStatus.ready => KitchenStatus.served,
            KitchenStatus.served => null,
          };
    if (status == null) return;

    setState(() {
      _busyKey = _kotKey(kot);
      _banner = null;
    });
    try {
      final actor = context.read<OrderProvider>().loggedInStaff!;
      await _repository.updateKitchenStatus(orderId, batch, status, actorId: actor.id);
      if (!mounted) return;
      setState(() {
        _banner = dismiss
            ? '$ref dismissed.'
            : switch (status) {
                KitchenStatus.preparing => '$ref is preparing.',
                KitchenStatus.ready => '$ref ready hai. ${order.server.name} ko pata chal jayega.',
                KitchenStatus.served => order.isDineIn ? '$ref marked served.' : '$ref handed over.',
                KitchenStatus.pending => null,
              };
        _bannerType = NoteType.success;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _banner = 'Could not update order #$orderId. Check its current status before retrying.';
        _bannerType = NoteType.error;
      });
    } finally {
      if (mounted) {
        await _load();
        if (mounted) setState(() => _busyKey = null);
      }
    }
  }

  void _onNav(int index) {
    if (_tab == index) return;
    setState(() {
      _tab = index;
      _banner = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<OrderProvider>().loggedInStaff;
    final pending = _withStatus(KitchenStatus.pending);
    final preparing = _withStatus(KitchenStatus.preparing);
    final shown = switch (_tab) {
      1 => _withStatus(KitchenStatus.ready),
      2 => _history.where((kot) =>
          staff != null && kot.ticket.completedById == staff.id),
      _ => switch (_filter) {
            _QueueFilter.all => _tickets.where((k) =>
                k.ticket.status == KitchenStatus.pending ||
                k.ticket.status == KitchenStatus.preparing),
            _QueueFilter.pending => pending,
            _QueueFilter.preparing => preparing,
          },
    };

    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: RoleBottomNav(
        items: kitchenNavItems,
        currentIndex: _tab,
        onTap: _onNav,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: switch (_tab) {
                1 => 'Ready for pickup',
                2 => 'Order history',
                _ => 'Kitchen queue',
              },
              subtitle: [
                if (staff != null) staff.name,
                if (_lastUpdated case final updated?) 'Updated ${timeLabel(updated)}',
              ].join(' · '),
              showBack: false,
              showDrawer: true,
              trailing: IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: _load,
              ),
            ),
            if (_tab == 0)
              PillScroller(
                options: [
                  'All',
                  'New · ${pending.length}',
                  'Preparing · ${preparing.length}',
                ],
                selectedIndex: _filter.index,
                onChanged: (index) {
                  setState(() => _filter = _QueueFilter.values[index]);
                },
              ),
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                // Landscape and tablets show tickets side by side.
                final columns = columnsFor(constraints.maxWidth - 2 * AppDimensions.screenPadding);
                return RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    if (_loadFailed) ...[
                      const NoteBanner(
                        text: 'Could not refresh. Showing the last available tickets.',
                        type: NoteType.warning,
                      ),
                      TextButton(onPressed: _load, child: const Text('Try again')),
                    ],
                    if (_banner case final message?) ...[
                      NoteBanner(text: message, type: _bannerType),
                      const SizedBox(height: 12),
                    ],
                    if (_loading)
                      const SkeletonList(count: 2, itemHeight: 164)
                    else if (shown.isEmpty && !_loadFailed)
                      Text(switch (_tab) {
                        1 => 'No orders ready yet.',
                        2 => 'No completed kitchen tickets yet.',
                        _ => 'No tickets in this view.',
                      })
                    else
                      CardColumns(
                        columns: columns,
                        children: [
                          for (final kot in shown)
                            Padding(
                              key: ValueKey(_kotKey(kot)),
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _ticketCard(kot),
                            ),
                        ],
                      ),
                  ],
                ),
              );
              }),
            ),
          ],
        ),
      ),
    );
  }

  // Other roles may still reach this screen; they get a read-only queue.
  bool get _canAct => context.read<OrderProvider>().loggedInStaff?.canRunKitchen == true;

  static bool _isDismiss(_Kot kot) =>
      kot.order.status == OrderStatus.cancelled ||
      kot.order.linesOf(kot.ticket.batch).every((line) => line.isVoided);

  Widget _ticketCard(_Kot kot) {
    final status = kot.ticket.status;
    return _TicketCard(
      kot: kot,
      dismiss: _isDismiss(kot),
      busy: _busyKey == _kotKey(kot),
      showAction: status != KitchenStatus.served && _canAct,
      onAction: _busyKey == null && !_loadFailed
          ? () => _setStatus(kot, status)
          : null,
    );
  }
}

class _TicketCard extends StatelessWidget {
  final _Kot kot;
  final bool dismiss;
  final bool busy;
  final bool showAction;
  final VoidCallback? onAction;

  const _TicketCard({
    required this.kot,
    required this.dismiss,
    required this.busy,
    required this.showAction,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final order = kot.order;
    final ticket = kot.ticket;
    final cancelled = order.status == OrderStatus.cancelled;
    final minutes = DateTime.now().difference(ticket.createdAt).inMinutes;
    final (status, actionLabel) = switch (ticket.status) {
      KitchenStatus.pending => ('New', 'Start preparing'),
      KitchenStatus.preparing => ('Preparing', 'Mark ready'),
      KitchenStatus.ready => ('Ready', order.isDineIn ? 'Mark served' : 'Handed over'),
      KitchenStatus.served => (dismiss ? 'Dismissed' : order.isDineIn ? 'Served' : 'Handed over', ''),
    };
    final ticketTime = ticket.status == KitchenStatus.served
        ? '${shortDateLabel(ticket.createdAt)} · ${timeLabel(ticket.createdAt)}'
        : '${minutes < 0 ? 0 : minutes} min';
    final place = order.awaitsTable
        ? 'Table: waiting'
        : order.isDineIn
            ? 'Table ${order.table?.tableNumber ?? '-'}'
            : order.label;
    final badges = [
      if (ticket.isAddOn) 'ADD-ON #${ticket.batch} · $place',
      if (cancelled) 'CANCELLED',
    ];

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('#${order.id} / ${order.label}', style: theme.textTheme.titleMedium),
          for (final badge in badges) ...[
            const SizedBox(height: 6),
            NoteBanner(
              text: badge,
              type: badge == 'CANCELLED' ? NoteType.error : NoteType.warning,
            ),
          ],
          const SizedBox(height: 4),
          Text(
            '$ticketTime · $status · ${ticket.addedByName}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          for (final line in order.linesOf(ticket.batch)) ...[
            const Divider(height: 20),
            Text(
              '${line.isVoided ? 'VOID · ' : ''}${line.quantity} × ${line.item.name}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: line.isVoided ? scheme.error : null,
                decoration: line.isVoided ? TextDecoration.lineThrough : null,
              ),
            ),
            if (line.modifiers.isNotEmpty)
              Text(
                line.modifiers.map((modifier) => modifier.name).join(' · '),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            if (line.note.isNotEmpty) ...[
              const SizedBox(height: 4),
              NoteBanner(text: 'Note: ${line.note}', type: NoteType.warning),
            ],
          ],
          const SizedBox(height: 12),
          if (showAction)
            PrimaryButton(
              label: dismiss ? 'Dismiss' : actionLabel,
              loading: busy,
              onPressed: onAction,
            ),
        ],
      ),
    );
  }
}
