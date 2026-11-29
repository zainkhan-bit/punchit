import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui_kit.dart';
import '../order_type_screen.dart';
import 'daily_report_screen.dart';
import 'inventory_screen.dart';
import 'manager_nav.dart';
import 'super_admin_screen.dart';
import 'products_screen.dart';
import 'restaurant_settings_screen.dart';
import 'staff_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  double _sales = 0;
  int _paidCount = 0;
  int _activeCount = 0;
  int _staffOnShift = 0;
  bool _loading = true;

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

  Future<void> _load() async {
    final repo = context.read<PosRepository>();
    final orders = await repo.getOrders();
    final staff = await repo.getAllStaff();
    if (!mounted) return;
    final now = DateTime.now();
    final paidToday = orders.where((o) {
      final d = o.closedAt;
      return o.isPaid &&
          d != null &&
          d.year == now.year &&
          d.month == now.month &&
          d.day == now.day;
    }).toList();
    setState(() {
      _sales = paidToday.fold(0.0, (sum, o) => sum + o.total);
      _paidCount = paidToday.length;
      _activeCount = orders.where((o) => o.isActive).length;
      _staffOnShift = staff.where((s) => s.isActive).length;
      _loading = false;
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    _load();
  }

  Future<void> _takeOrder() async {
    await Navigator.of(context).push(OrderTypeScreen.route());
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<OrderProvider>().loggedInStaff;

    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: RoleBottomNav(
        items: managerNavItems,
        currentIndex: 0,
        onTap: (i) => openManagerTab(context, i),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ScreenHeader(
                title: 'Restaurant overview',
                subtitle: '${staff?.name ?? ''} · ${staff == null ? '' : StaffRoles.label(staff.role)} · Today',
                showBack: false,
                showDrawer: true,
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                child: HeroCard(
                  icon: Icons.bar_chart,
                  title: '-',
                  titleWidget: _loading
                      ? null
                      : AnimatedCount(
                          value: _sales,
                          format: rs,
                          style: HeroCard.titleStyle,
                        ),
                  subtitle: "Today's sales · $_paidCount completed orders",
                ),
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Orders in progress',
                        value: '-',
                        count: _loading ? null : _activeCount,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatTile(
                        label: 'Staff on shift',
                        value: '-',
                        count: _loading ? null : _staffOnShift,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                index: 2,
                child: PrimaryButton(label: 'Take order', onPressed: _takeOrder),
              ),
              const SizedBox(height: 20),
              FadeSlideIn(
                index: 3,
                child: ListRowCard(
                  title: 'Menu management',
                  subtitle: 'Products, prices aur availability',
                  onTap: () => _open(const ProductsScreen()),
                ),
              ),
              const SizedBox(height: 10),
              FadeSlideIn(
                index: 4,
                child: ListRowCard(
                  title: 'Staff & access',
                  subtitle: 'Accounts, roles aur PIN',
                  onTap: () => _open(const StaffScreen()),
                ),
              ),
              const SizedBox(height: 10),
              FadeSlideIn(
                index: 5,
                child: ListRowCard(
                  title: 'Inventory & procurement',
                  subtitle: 'Stock items, wastage tracking & suppliers',
                  onTap: () => _open(const InventoryScreen()),
                ),
              ),
              const SizedBox(height: 10),
              FadeSlideIn(
                index: 6,
                child: ListRowCard(
                  title: 'Daily reports',
                  subtitle: 'Sales, payments aur order history',
                  onTap: () => _open(const DailyReportScreen()),
                ),
              ),
              const SizedBox(height: 10),
              FadeSlideIn(
                index: 7,
                child: ListRowCard(
                  title: 'Restaurant settings',
                  subtitle: 'Tables, stations, tax aur toppings',
                  onTap: () => _open(const RestaurantSettingsScreen()),
                ),
              ),
              if (staff?.role == StaffRoles.superAdmin || staff?.role == StaffRoles.owner) ...[
                const SizedBox(height: 10),
                FadeSlideIn(
                  index: 8,
                  child: ListRowCard(
                    title: 'Super Admin & SaaS Dashboard',
                    subtitle: 'Multi-tenant management & subscription billing',
                    onTap: () => _open(const SuperAdminScreen()),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
