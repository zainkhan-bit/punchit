import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/app_drawer.dart';
import '../widgets/motion.dart';
import '../widgets/order_card.dart';
import '../widgets/ui_kit.dart';
import 'collect_payment_screen.dart';
import 'server_nav.dart';

class OrderTypeScreen extends StatefulWidget {
  const OrderTypeScreen({super.key, this.tablesOnly = false});

  static const routeName = '/order-type';

  static Route<void> route() => MaterialPageRoute(
    settings: const RouteSettings(name: routeName),
    builder: (_) => const OrderTypeScreen(),
  );

  final bool tablesOnly;

  @override
  State<OrderTypeScreen> createState() => _OrderTypeScreenState();
}

class _OrderTypeScreenState extends State<OrderTypeScreen> {
  List<PlacedOrder> _orders = [];
  List<({Hall hall, DiningTable table})> _tables = [];
  bool _loading = true;
  bool _loadFailed = false;
  int _loadRevision = 0;

  late final Listenable _changes;

  @override
  void initState() {
    super.initState();
    _changes = context.read<PosRepository>().changes;
    _changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _changes.removeListener(_load);
    super.dispose();
  }

  Future<List<({Hall hall, DiningTable table})>> _loadTables(
    PosRepository repository,
  ) async {
    final halls = await repository.getHalls();
    final tables = await Future.wait([
      for (final hall in halls)
        repository.getTables(hall.id).then((tables) => [
          for (final table in tables) (hall: hall, table: table),
        ]),
    ]);
    return [for (final list in tables) ...list];
  }

  Future<void> _load() async {
    final revision = ++_loadRevision;
    final repo = context.read<PosRepository>();
    final staff = context.read<OrderProvider>().loggedInStaff;
    try {
      final (tables, orders) = await (
        _loadTables(repo),
        widget.tablesOnly
            ? Future.value(const <PlacedOrder>[])
            : repo.getOrders(activeOnly: true),
      ).wait;
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _tables = tables;
        _orders = staff?.role == StaffRoles.server
            ? orders.where((order) => order.server.id == staff!.id).toList()
            : orders;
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

  Future<void> _openPayment(PlacedOrder order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CollectPaymentScreen(order: order),
    ));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<OrderProvider>();
    final staff = draft.loggedInStaff;
    final isWaiter =
        staff?.role == StaffRoles.waiter || staff?.role == StaffRoles.server;
    final hasDraft = hasUnsentOrder(draft);
    final freeTables = _tables.where((row) => row.table.status == TableStatus.free).length;
    final tableRows = widget.tablesOnly ? _tables : _tables.take(6);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canShowCounts = !_loading && !_loadFailed;

    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: RoleBottomNav(
        items: const [
          ...serverNavItems,
          NavItem(Icons.account_circle_outlined, 'Profile'),
        ],
        currentIndex: widget.tablesOnly ? 2 : 0,
        onTap: (index) {
          if (index != (widget.tablesOnly ? 2 : 0)) {
            openServerTab(context, index);
          }
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: widget.tablesOnly
                  ? 'Your tables'
                  : 'Hello, ${staff?.name ?? 'Employee'}',
              subtitle: widget.tablesOnly
                  ? null
                  : isWaiter
                      ? 'Waiter workspace'
                      : staff == null ? null : StaffRoles.label(staff.role),
              showBack: widget.tablesOnly || staff?.isAdmin == true,
              showDrawer: true,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(
                    bottom: AppDimensions.screenPadding,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.screenPadding,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_loadFailed) ...[
                            const NoteBanner(
                              text: 'Could not refresh workspace data.',
                              type: NoteType.error,
                            ),
                            TextButton(onPressed: _load, child: const Text('Try again')),
                          ],
                          if (!widget.tablesOnly) ...[
                            Row(
                              children: [
                                Expanded(child: StatTile(
                                  label: 'Active orders',
                                  value: canShowCounts ? '${_orders.length}' : '—',
                                )),
                                const SizedBox(width: 12),
                                Expanded(child: StatTile(
                                  label: 'Free tables',
                                  value: canShowCounts ? '$freeTables / ${_tables.length}' : '—',
                                )),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Text('Ready for the rush?', style: theme.textTheme.titleSmall),
                            const SizedBox(height: 8),
                          ],
                          PrimaryButton(
                            label: hasDraft && draft.isDineIn
                                ? 'Resume dine-in order'
                                : 'New dine-in order',
                            onPressed: () => startNewOrder(
                              Navigator.of(context), draft, OrderType.dineIn,
                            ),
                          ),
                          if (!widget.tablesOnly) ...[
                            const SizedBox(height: 8),
                            SecondaryButton(
                              label: hasDraft && draft.orderType == OrderType.takeaway
                                  ? 'Resume takeaway order'
                                  : 'Takeaway',
                              onPressed: () => startNewOrder(
                                Navigator.of(context), draft, OrderType.takeaway,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(child: Text(
                                  'Your tables', style: theme.textTheme.titleMedium,
                                )),
                                TextButton(
                                  onPressed: () => openServerTab(context, 2),
                                  child: const Text('View tables'),
                                ),
                              ],
                            ),
                          ] else
                            const SizedBox(height: 16),
                          if (_loading)
                            const SkeletonList(count: 1, itemHeight: 88)
                          else if (_tables.isEmpty && !_loadFailed)
                            Text('No tables configured.', style: TextStyle(color: scheme.onSurfaceVariant))
                          else if (_tables.isNotEmpty)
                            LayoutBuilder(
                              builder: (context, constraints) {
                                const gap = 8.0;
                                final columns = MediaQuery.textScalerOf(context).scale(14) > 18 ? 2 : 3;
                                final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                                return Wrap(
                                  spacing: gap,
                                  runSpacing: gap,
                                  children: [
                                    for (final row in tableRows)
                                      SizedBox(
                                        width: width,
                                        child: _TablePreview(hall: row.hall, table: row.table),
                                      ),
                                  ],
                                );
                              },
                            ),
                          if (!widget.tablesOnly) ...[
                            const SizedBox(height: 20),
                            Text('Active orders', style: theme.textTheme.titleMedium),
                            const SizedBox(height: 8),
                            if (_loading)
                              const SkeletonList(count: 1)
                            else if (_orders.isEmpty && !_loadFailed)
                              Text('No active orders yet.', style: TextStyle(color: scheme.onSurfaceVariant))
                            else
                              for (final order in _orders.take(3))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: OrderCard(
                                    order: order,
                                    onTap: () => _openPayment(order),
                                  ),
                                ),
                          ],
                        ],
                      ),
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
}

class _TablePreview extends StatelessWidget {
  const _TablePreview({required this.hall, required this.table});

  final Hall hall;
  final DiningTable table;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final (label, color) = switch (table.status) {
      TableStatus.free => (
          'Available',
          isDark ? AppColors.darkSuccess.foreground : AppColors.lightSuccess.foreground,
        ),
      TableStatus.occupied => (
          'Occupied',
          isDark ? AppColors.darkError.foreground : AppColors.lightError.foreground,
        ),
      TableStatus.billed => (
          'Billed',
          isDark ? AppColors.darkWarning.foreground : AppColors.lightWarning.foreground,
        ),
    };
    return InfoCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'T${table.tableNumber.toString().padLeft(2, '0')}',
            style: theme.textTheme.titleSmall,
          ),
          Text(hall.name, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color, fontSize: 12)),
        ],
      ),
    );
  }
}
