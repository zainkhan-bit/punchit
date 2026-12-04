import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui_kit.dart';

enum _QueueFilter { all, pending, preparing }

class KitchenQueueScreen extends StatefulWidget {
  const KitchenQueueScreen({super.key});

  @override
  State<KitchenQueueScreen> createState() => _KitchenQueueScreenState();
}

class _KitchenQueueScreenState extends State<KitchenQueueScreen> {
  List<PlacedOrder> _orders = [];
  int _tab = 0;
  _QueueFilter _filter = _QueueFilter.all;
  String? _banner;
  NoteType _bannerType = NoteType.success;
  int? _busyId;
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
      final orders = await _repository.getOrders(activeOnly: true);
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _lastUpdated = DateTime.now();
        _orders = orders.where((order) => order.status == OrderStatus.open).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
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

  Iterable<PlacedOrder> _withStatus(KitchenStatus status) =>
      _orders.where((order) => order.kitchenStatus == status);

  Future<void> _setStatus(int orderId, KitchenStatus expected) async {
    if (_busyId != null || !_canAct) return;
    final order = _orders.where((order) => order.id == orderId).firstOrNull;
    if (order == null || order.kitchenStatus != expected) {
      setState(() {
        _banner = 'This ticket has changed. Refresh the queue before trying again.';
        _bannerType = NoteType.warning;
      });
      await _load();
      return;
    }
    final status = switch (expected) {
      KitchenStatus.pending => KitchenStatus.preparing,
      KitchenStatus.preparing => KitchenStatus.ready,
      KitchenStatus.ready => KitchenStatus.served,
      KitchenStatus.served => null,
    };
    if (status == null) return;

    setState(() {
      _busyId = orderId;
      _banner = null;
    });
    try {
      final actor = context.read<OrderProvider>().loggedInStaff!;
      await _repository.updateKitchenStatus(orderId, status, actorId: actor.id);
      if (!mounted) return;
      setState(() {
        _banner = switch (status) {
          KitchenStatus.preparing => 'Order #$orderId is preparing.',
          KitchenStatus.ready => 'Order #$orderId ready hai. ${order.server.name} ko pata chal jayega.',
          KitchenStatus.served => order.isDineIn
              ? 'Order #$orderId marked served.'
              : 'Order #$orderId handed over.',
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
        if (mounted) setState(() => _busyId = null);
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
    final isReadyTab = _tab == 1;
    final pending = _withStatus(KitchenStatus.pending);
    final preparing = _withStatus(KitchenStatus.preparing);
    final shown = isReadyTab
        ? _withStatus(KitchenStatus.ready)
        : switch (_filter) {
            _QueueFilter.all => _orders.where((order) =>
                order.kitchenStatus == KitchenStatus.pending ||
                order.kitchenStatus == KitchenStatus.preparing),
            _QueueFilter.pending => pending,
            _QueueFilter.preparing => preparing,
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
              title: isReadyTab ? 'Ready for pickup' : 'Kitchen queue',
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
            if (!isReadyTab)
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
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    if (_loadFailed) ...[
                      const NoteBanner(
                        text: 'Could not refresh the queue. Showing the last available tickets.',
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
                      Text(isReadyTab ? 'No orders ready yet.' : 'No tickets in this view.')
                    else
                      for (final order in shown)
                        Padding(
                          key: ValueKey(order.id),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ticket(order),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Other roles may still reach this screen; they get a read-only queue.
  bool get _canAct => context.read<OrderProvider>().loggedInStaff?.canRunKitchen == true;

  Widget _ticket(PlacedOrder order) {
    final status = order.kitchenStatus;
    return _TicketCard(
      order: order,
      busy: _busyId == order.id,
      showAction: _canAct,
      onAction: _busyId == null && !_loadFailed
          ? () => _setStatus(order.id, status)
          : null,
    );
  }
}

class _TicketCard extends StatelessWidget {
  final PlacedOrder order;
  final bool busy;
  final bool showAction;
  final VoidCallback? onAction;

  const _TicketCard({
    required this.order,
    required this.busy,
    required this.showAction,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final minutes = DateTime.now().difference(order.createdAt).inMinutes;
    final (status, actionLabel) = switch (order.kitchenStatus) {
      KitchenStatus.pending => ('New', 'Start preparing'),
      KitchenStatus.preparing => ('Preparing', 'Mark ready'),
      _ => ('Ready', order.isDineIn ? 'Mark served' : 'Handed over'),
    };

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('#${order.id} / ${order.label}', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${minutes < 0 ? 0 : minutes} min · $status · ${order.server.name}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          for (final line in order.items) ...[
            const Divider(height: 20),
            Text(
              '${line.quantity} × ${line.item.name}',
              style: theme.textTheme.titleSmall,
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
            PrimaryButton(label: actionLabel, loading: busy, onPressed: onAction),
        ],
      ),
    );
  }
}
