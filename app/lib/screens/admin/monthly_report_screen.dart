import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/monthly_report.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../widgets/admin_guard.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui_kit.dart';

/// Sales, payments, voids and cancellations for one calendar month.
class MonthlyReportScreen extends StatefulWidget {
  const MonthlyReportScreen({super.key});

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
  late final PosRepository _repository;
  List<PlacedOrder> _orders = [];
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _loading = true;
  bool _loadFailed = false;
  int _loadRevision = 0;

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
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _orders = orders;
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

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final report = MonthlyReport.build(_orders, year: _month.year, month: _month.month);
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    const heading = TextStyle(fontSize: 15, fontWeight: FontWeight.bold);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: 'Monthly report', subtitle: monthLabel(_month)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPadding),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _shift(-1),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel(_month),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: isCurrent ? null : () => _shift(1),
                  ),
                ],
              ),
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
                            const NoteBanner(
                              text: 'Could not refresh. Showing the last loaded report.',
                              type: NoteType.warning,
                            ),
                            TextButton(onPressed: _load, child: const Text('Try again')),
                            const SizedBox(height: 8),
                          ],
                          if (report.isEmpty)
                            const NoteBanner(text: 'Is mahine koi sale nahi.')
                          else ...[
                            Row(
                              children: [
                                Expanded(
                                  child: StatTile(label: 'Total sales', value: rs(report.sales)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StatTile(
                                    label: 'Paid orders',
                                    value: '${report.paid.length}',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: StatTile(label: 'Average bill', value: rs(report.averageBill)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StatTile(label: 'Tax collected', value: rs(report.taxCollected)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text('Sales by day', style: heading),
                            const SizedBox(height: 6),
                            if (report.salesByDay.isEmpty)
                              Text('No payments this month.', style: muted)
                            else
                              _DayBars(salesByDay: report.salesByDay, month: _month),
                            const Divider(height: 24),
                            const Text('Payment breakdown', style: heading),
                            const SizedBox(height: 6),
                            if (report.byMethod.isEmpty) const AmountRow('No payments', '-'),
                            for (final m in report.byMethod)
                              AmountRow('${m.name} · ${countLabel(m.orders, 'order')}', rs(m.total)),
                            const Divider(height: 24),
                            const Text('Top items', style: heading),
                            const SizedBox(height: 6),
                            if (report.topItems().isEmpty) Text('No items sold.', style: muted),
                            for (final (i, item) in report.topItems().indexed)
                              AmountRow('${i + 1}. ${item.name} × ${item.quantity}', rs(item.amount)),
                            const Divider(height: 24),
                            const Text('Sales by server', style: heading),
                            const SizedBox(height: 6),
                            if (report.byServer.isEmpty) Text('No sales.', style: muted),
                            for (final s in report.byServer)
                              AmountRow('${s.name} · ${countLabel(s.orders, 'order')}', rs(s.total)),
                            const Divider(height: 24),
                            const Text('Voids & cancellations', style: heading),
                            const SizedBox(height: 6),
                            AmountRow('Voided items · ${report.voidedQuantity}', rs(report.voidedAmount)),
                            AmountRow('Cancelled orders', '${report.cancelled.length}'),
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

/// One row per day with sales: a bar against the best day, then the amount.
class _DayBars extends StatelessWidget {
  final Map<int, double> salesByDay;
  final DateTime month;

  const _DayBars({required this.salesByDay, required this.month});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final best = salesByDay.values.reduce((a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final e in salesByDay.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Semantics(
              label: '${shortDateLabel(DateTime(month.year, month.month, e.key))}, ${rs(e.value)}',
              excludeSemantics: true,
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      shortDateLabel(DateTime(month.year, month.month, e.key)).split(' ').take(2).join(' '),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 12,
                          width: best <= 0 ? 4 : 4 + (constraints.maxWidth - 4) * (e.value / best).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 88,
                    child: Text(rs(e.value), textAlign: TextAlign.right, style: Theme.of(context).textTheme.labelSmall),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
