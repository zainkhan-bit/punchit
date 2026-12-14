import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/layout.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/app_drawer.dart';
import '../widgets/motion.dart';
import '../widgets/order_card.dart';
import '../widgets/ui_kit.dart';
import 'order_detail_screen.dart';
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

  Future<void> _openOrder(PlacedOrder order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OrderDetailScreen(orderId: order.id),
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
    final compact = isCompact(context);
    final wide = MediaQuery.sizeOf(context).width >= 720;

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
              child: LayoutBuilder(
                builder: (context, box) {
                  final actions = <Widget>[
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
                      SizedBox(height: compact ? 10 : 20),
                      Text('Ready for the rush?', style: theme.textTheme.titleSmall),
                      SizedBox(height: compact ? 6 : 8),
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
                    ],
                  ];
                  final lists = <Widget>[
                    if (!widget.tablesOnly)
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
                    if (_loading)
                      const SkeletonList(count: 1, itemHeight: 88)
                    else if (_tables.isEmpty && !_loadFailed)
                      Text('No tables configured.', style: TextStyle(color: scheme.onSurfaceVariant))
                    else if (_tables.isNotEmpty)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          const gap = 8.0;
                          final bigText = MediaQuery.textScalerOf(context).scale(14) > 18;
                          // About 150 wide per table; fewer with very large text.
                          final columns = (constraints.maxWidth / (bigText ? 200 : 150)).floor().clamp(2, 6);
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
                      SizedBox(height: compact ? 12 : 20),
                      Text('Active orders', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (_loading)
                        const SkeletonList(count: 1)
                      else if (_orders.isEmpty && !_loadFailed)
                        Text('No active orders yet.', style: TextStyle(color: scheme.onSurfaceVariant))
                      else
                        for (final order in _orders.take(wide ? 6 : 3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: OrderCard(
                              order: order,
                              onTap: () => _openOrder(order),
                            ),
                          ),
                    ],
                  ];
                  Widget list(List<Widget> children, {double bottom = AppDimensions.screenPadding}) =>
                      ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                            AppDimensions.screenPadding, 0, AppDimensions.screenPadding, bottom),
                        children: children,
                      );
                  // Landscape, tablet and desktop: actions on the left, tables and orders on the right.
                  if (isWide(box) && !widget.tablesOnly) {
                    return RefreshIndicator(
                      onRefresh: _load,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: (box.maxWidth * 0.4).clamp(300, 440), child: list(actions)),
                          Expanded(child: list(lists)),
                        ],
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: _load,
                    child: list([
                      ...actions,
                      SizedBox(height: widget.tablesOnly ? 16 : (compact ? 10 : 16)),
                      ...lists,
                    ]),
                  );
                },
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
