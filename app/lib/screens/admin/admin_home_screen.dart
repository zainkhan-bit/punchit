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
import '../../saas/subscription_card.dart';
import '../../widgets/signed_in_staff_card.dart';
import '../../widgets/ui_kit.dart';
import '../order_type_screen.dart';
import 'inventory_screen.dart';
import 'manager_nav.dart';
import 'staff_screen.dart';
import 'super_admin_screen.dart';
import '../../widgets/admin_guard.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  double? _sales;
  int? _paidCount;
  int? _activeCount;
  int? _activeStaffCount;
  bool _loading = true;
  bool _loadFailed = false;
  bool _opening = false;
  int _loadRevision = 0;

  late final PosRepository _repository;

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
      final (orders, staff) = await (
        _repository.getOrders(),
        _repository.getAllStaff(),
      ).wait;
      if (!mounted || revision != _loadRevision) return;
      final today = DateUtils.dateOnly(DateTime.now());
      final paidToday = orders.where((order) {
        final closedAt = order.closedAt;
        return order.isPaid && closedAt != null &&
            DateUtils.isSameDay(closedAt, today);
      }).toList();
      setState(() {
        _sales = paidToday.fold<double>(0, (sum, order) => sum + order.total);
        _paidCount = paidToday.length;
        _activeCount = orders.where((order) => order.isActive).length;
        _activeStaffCount = staff.where((employee) => employee.isActive).length;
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

  Future<void> _open(Route<void> route) async {
    if (_opening) return;
    _opening = true;
    await Navigator.of(context).push(route);
    if (!mounted) return;
    _opening = false;
    _load();
  }

  Future<void> _openPage(Widget page) =>
      _open(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    final staff = context.watch<OrderProvider>().loggedInStaff;
    final theme = Theme.of(context);
    final average = _sales == null || _paidCount == null || _paidCount == 0
        ? null
        : _sales! / _paidCount!;
    final hasPlatformLink = staff?.role == StaffRoles.superAdmin;

    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: RoleBottomNav(
        items: managerNavItems,
        currentIndex: 0,
        onTap: (index) {
          if (index != 0) openManagerTab(context, index);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: 'Restaurant overview',
              subtitle: staff == null
                  ? 'Today'
                  : '${staff.name} · ${StaffRoles.label(staff.role)} · Today',
              showBack: false,
              showDrawer: true,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    SubscriptionCard(staff: staff),
                    if (_loadFailed) ...[
                      NoteBanner(
                        text: _sales == null
                            ? 'Could not load dashboard totals.'
                            : 'Could not refresh. Showing the last loaded totals.',
                        type: NoteType.warning,
                      ),
                      TextButton(onPressed: _load, child: const Text('Try again')),
                    ],
                    if (_loading)
                      const SkeletonList(count: 3, itemHeight: 68)
                    else
                      LayoutBuilder(
                        builder: (context, box) => CardColumns(
                          // Two or three numbers side by side when the screen is wide enough.
                          columns: columnsFor(box.maxWidth, minWidth: 240),
                          spacing: 12,
                          children: [
                          _MetricRow(
                            title: 'Sales collected today',
                            value: _sales == null ? '—' : rs(_sales!),
                          ),
                          _MetricRow(
                            title: 'Paid orders today',
                            value: _paidCount?.toString() ?? '—',
                          ),
                          _MetricRow(
                            title: 'Average paid order today',
                            value: average == null ? '—' : '${rs(average)} per order',
                          ),
                          _MetricRow(
                            title: 'Orders in progress',
                            value: _activeCount?.toString() ?? '—',
                          ),
                          _MetricRow(
                            title: 'Active staff accounts',
                            value: _activeStaffCount?.toString() ?? '—',
                          ),
                        ],
                        ),
                      ),
                    const SignedInStaffCard(),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'View daily report',
                      onPressed: () => openManagerTab(context, 2),
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: 'Take order',
                      onPressed: () => _open(OrderTypeScreen.route()),
                    ),
                    const SizedBox(height: 20),
                    Text('Manage restaurant', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Column(
                      children: [
                        ListRowCard(
                          title: 'Menu management',
                          subtitle: 'Products, categories and availability',
                          onTap: () => openManagerTab(context, 1),
                        ),
                        const SizedBox(height: 8),
                        ListRowCard(
                          title: 'Staff & access',
                          subtitle: 'Employee accounts and roles',
                          onTap: () => _openPage(const StaffScreen()),
                        ),
                        const SizedBox(height: 8),
                        ListRowCard(
                          title: 'Inventory & procurement',
                          onTap: () => _openPage(const InventoryScreen()),
                        ),
                        const SizedBox(height: 8),
                        ListRowCard(
                          title: 'Restaurant settings',
                          subtitle: 'Tables, stations, taxes and payment methods',
                          onTap: () => openManagerTab(context, 3),
                        ),
                        if (hasPlatformLink) ...[
                          const SizedBox(height: 8),
                          ListRowCard(
                            title: 'Super Admin & SaaS Dashboard',
                            onTap: () => _openPage(const SuperAdminScreen()),
                          ),
                        ],
                      ],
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

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
