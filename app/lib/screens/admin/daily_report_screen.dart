import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui_kit.dart';
import 'manager_nav.dart';
import 'monthly_report_screen.dart';
import 'order_history_screen.dart';
import '../../widgets/admin_guard.dart';

class DailyReportScreen extends StatefulWidget {
  const DailyReportScreen({super.key});

  @override
  State<DailyReportScreen> createState() => _DailyReportScreenState();
}

class _DailyReportScreenState extends State<DailyReportScreen> {
  List<PlacedOrder> _paid = [];
  List<({PlacedOrder order, CartItem line})> _voided = [];
  List<PlacedOrder> _cancelled = [];
  int _busyTables = 0;
  int _totalTables = 0;
  bool _loading = true;
  late final PosRepository _repository;
  bool _loadFailed = false;
  bool _hasData = false;
  int _loadRevision = 0;
  DateTime _reportDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _repository = context.read<PosRepository>();
    _repository.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _repository.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final revision = ++_loadRevision;
    try {
      final orders = await _repository.getOrders();
      final halls = await _repository.getHalls();
      final tables = [for (final hall in halls) ...await _repository.getTables(hall.id)];
      if (!mounted || revision != _loadRevision) return;
      final today = DateTime.now();
      setState(() {
        _reportDate = today;
        _paid = orders.where((order) {
          final closed = order.closedAt?.toLocal();
          return order.isPaid && closed != null && DateUtils.isSameDay(closed, today);
        }).toList();
        bool isToday(Approval? a) => a != null && DateUtils.isSameDay(a.at.toLocal(), today);
        _voided = [
          for (final order in orders)
            for (final line in order.items)
              if (isToday(line.voided)) (order: order, line: line),
        ];
        _cancelled = orders.where((order) => isToday(order.cancelled)).toList();
        _totalTables = tables.length;
        _busyTables = tables.where((table) => table.status != TableStatus.free).length;
        _loading = false;
        _loadFailed = false;
        _hasData = true;
      });
    } catch (_) {
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  double get _sales => _paid.fold(0.0, (sum, o) => sum + o.total);

  Map<int, double> get _salesByHour {
    final map = <int, double>{};
    for (final o in _paid) {
      final h = o.closedAt!.toLocal().hour;
      map[h] = (map[h] ?? 0) + o.total;
    }
    return map;
  }

  Map<String, List<PlacedOrder>> get _byMethod {
    final map = <String, List<PlacedOrder>>{};
    for (final o in _paid) {
      final name = o.paymentMethod?.name ?? 'Unspecified';
      map.putIfAbsent(name, () => []).add(o);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    return Scaffold(
      bottomNavigationBar: RoleBottomNav(
        items: managerNavItems,
        currentIndex: 2,
        onTap: (i) => openManagerTab(context, i),
      ),
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Daily report',
              subtitle: longDateLabel(_reportDate),
            ),
            Expanded(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SkeletonList(count: 2, itemHeight: 150, spacing: 12),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppDimensions.screenPadding),
                        children: [
                          if (_loadFailed) ...[
                            InfoCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_hasData
                                      ? 'Could not refresh. Showing the last loaded report.'
                                      : 'Could not load the daily report.'),
                                  FilledButton(onPressed: _load, child: const Text('Try again')),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_hasData) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: StatTile(
                                    label: 'Total sales',
                                    value: rs(_sales),
                                    count: _sales,
                                    format: rs,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StatTile(
                                    label: 'Paid orders',
                                    value: '${_paid.length}',
                                    count: _paid.length,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            InfoCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Sales through the day',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 12),
                                  if (_paid.isEmpty)
                                    const Text(
                                      'No payments recorded for this day.',
                                      style: TextStyle(fontSize: 12),
                                    )
                                  else
                                    _SalesChart(salesByHour: _salesByHour),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Payment breakdown',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            if (_byMethod.isEmpty)
                              const AmountRow('No payments', '-'),
                            for (final e in _byMethod.entries)
                              AmountRow(
                                '${e.key} · ${countLabel(e.value.length, 'order')}',
                                rs(e.value.fold(0.0, (sum, o) => sum + o.total)),
                              ),
                            const Divider(height: 20),
                            _VoidsAndCancels(voided: _voided, cancelled: _cancelled),
                            const Divider(height: 20),
                            AmountRow('Tables occupied now', '$_busyTables / $_totalTables', bold: true),
                            const SizedBox(height: 12),
                            ListRowCard(
                              title: 'Monthly report',
                              subtitle: 'Sales, top items and servers by month',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(builder: (_) => const MonthlyReportScreen()),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ListRowCard(
                              title: 'Order history',
                              subtitle: 'Completed orders and payments',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(builder: (_) => const OrderHistoryScreen()),
                              ),
                            ),
                            const SizedBox(height: 16),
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

class _VoidsAndCancels extends StatelessWidget {
  final List<({PlacedOrder order, CartItem line})> voided;
  final List<PlacedOrder> cancelled;

  const _VoidsAndCancels({required this.voided, required this.cancelled});

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    Widget entry(String title, Approval a) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('${a.reason} · approved by ${a.approverName}', style: muted),
            ],
          ),
        );
    final qty = voided.fold(0, (sum, v) => sum + v.line.quantity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Voids & cancellations',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        AmountRow('Voided items · $qty', rs(voided.fold(0.0, (sum, v) => sum + v.line.lineTotal))),
        AmountRow('Cancelled orders', '${cancelled.length}'),
        for (final v in voided)
          entry('${v.line.quantity} × ${v.line.item.name} · #${v.order.id}', v.line.voided!),
        for (final order in cancelled) entry('Order #${order.id} cancelled', order.cancelled!),
      ],
    );
  }
}

class _SalesChart extends StatelessWidget {
  final Map<int, double> salesByHour;

  const _SalesChart({required this.salesByHour});

  String _hourLabel(int h) {
    final hour = h % 12 == 0 ? 12 : h % 12;
    return '$hour${h < 12 ? 'a' : 'p'}';
  }

  @override
  Widget build(BuildContext context) {
    final first = salesByHour.keys.reduce((a, b) => a < b ? a : b);
    final last = salesByHour.keys.reduce((a, b) => a > b ? a : b);
    final start = (last - first < 5) ? (last - 5).clamp(0, 23) : first;
    final hours = [for (var h = start; h <= last; h++) h];
    final maxValue = salesByHour.values.reduce((a, b) => a > b ? a : b);

    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final hour in hours)
                SizedBox(
                  width: 48,
                  child: Semantics(
                    label: '${_hourLabel(hour)}, ${rs(salesByHour[hour] ?? 0)}',
                    excludeSemantics: true,
                    child: Column(
                      children: [
                        Container(
                          width: 20,
                          height: maxValue <= 0
                              ? 4
                              : 4 + 100 * ((salesByHour[hour] ?? 0) / maxValue).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _hourLabel(hour),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
