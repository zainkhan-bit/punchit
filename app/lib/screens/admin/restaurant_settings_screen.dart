import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/mock_pos_repository.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../providers/order_provider.dart';
import '../../saas/saas_session.dart';
import '../../saas/subscription_card.dart' show openSubscription;
import '../../widgets/ui_kit.dart';
import 'categories_screen.dart';
import 'floor_screen.dart';
import 'manager_nav.dart';
import 'modifier_groups_screen.dart';
import 'stations_screen.dart';
import 'tax_settings_screen.dart';
import '../../widgets/admin_guard.dart';

class RestaurantSettingsScreen extends StatefulWidget {
  const RestaurantSettingsScreen({super.key});

  @override
  State<RestaurantSettingsScreen> createState() => _RestaurantSettingsScreenState();
}

class _RestaurantSettingsScreenState extends State<RestaurantSettingsScreen> {
  AppSettings? _settings;
  List<PaymentMethod> _methods = [];
  int _halls = 0;
  int _tables = 0;
  int _stations = 0;
  bool _loadFailed = false;
  bool _resetting = false;
  int _loadRevision = 0;

  bool get _canResetDemo =>
      kDebugMode &&
      const bool.fromEnvironment('PUNCHIT_DEMO_MODE') &&
      context.read<PosRepository>() is MockPosRepository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final revision = ++_loadRevision;
    try {
      final repo = context.read<PosRepository>();
      final settings = await repo.getSettings();
      final methods = await repo.getPaymentMethods();
      final halls = await repo.getHalls();
      final tables = [for (final h in halls) ...await repo.getTables(h.id)];
      final stations = await repo.getStations();
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _loadFailed = false;
        _settings = settings;
        _methods = methods.where((m) => m.isActive).toList();
        _halls = halls.length;
        _tables = tables.length;
        _stations = stations.length;
      });
    } catch (_) {
      if (!mounted || revision != _loadRevision) return;
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _load();
  }

  Future<void> _resetData() async {
    if (!_canResetDemo || _resetting) return;
    final repo = context.read<PosRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset demo data?'),
        content: const Text(
          'This restores the sample orders, menu, staff, and settings.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reset demo data')),
        ],
      ),
    );
    if (!mounted || ok != true || _resetting) return;
    setState(() => _resetting = true);
    try {
      await repo.resetDemoData();
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Demo data reset')));
      await _load();
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Could not reset demo data')));
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    final taxText = _methods.map((m) => '${m.name} ${_pct(m.taxPercent)}%').join(' · ');

    return Scaffold(
      bottomNavigationBar: RoleBottomNav(
        items: managerNavItems,
        currentIndex: 3,
        onTap: (i) => openManagerTab(context, i),
      ),
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Restaurant settings',
              subtitle: _settings?.restaurantName,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                children: [
                  if (SaasSession.of(context)?.isOwner == true &&
                      context.read<OrderProvider>().loggedInStaff?.role == StaffRoles.owner) ...[
                    ListRowCard(
                      title: 'Subscription & devices',
                      subtitle: 'Plan, access date, restaurant code and linked devices',
                      onTap: () => openSubscription(context),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_loadFailed) ...[
                    const NoteBanner(text: 'Could not load restaurant details.', type: NoteType.warning),
                    TextButton(onPressed: _load, child: const Text('Try again')),
                  ],
                  ListRowCard(
                    title: 'Halls & tables',
                    subtitle: _settings == null ? 'Dining areas and seating' : '$_tables tables · $_halls halls',
                    onTap: () => _open(const FloorScreen()),
                  ),
                  const SizedBox(height: 10),
                  ListRowCard(
                    title: 'Kitchen stations',
                    subtitle: _settings == null ? 'Kitchen routing and printers' : '$_stations stations · Printer setup',
                    onTap: () => _open(const StationsScreen()),
                  ),
                  const SizedBox(height: 10),
                  ListRowCard(
                    title: 'Tax & payments',
                    subtitle: _settings == null
                        ? 'Payment methods and receipt settings'
                        : [if (taxText.isNotEmpty) taxText, 'Service ${_pct(_settings!.serviceChargePercent)}%'].join(' · '),
                    onTap: () => _open(const TaxSettingsScreen()),
                  ),
                  const SizedBox(height: 10),
                  ListRowCard(
                    title: 'Categories',
                    subtitle: 'Menu groups and default stations',
                    onTap: () => _open(const CategoriesScreen()),
                  ),
                  const SizedBox(height: 10),
                  ListRowCard(
                    title: 'Toppings & options',
                    subtitle: 'Modifier groups and selection rules',
                    onTap: () => _open(const ModifierGroupsScreen()),
                  ),
                  if (_canResetDemo) ...[
                    const SizedBox(height: 16),
                    ListRowCard(
                      title: 'Reset demo data',
                      subtitle: 'Restore the original sample records',
                      trailing: const Icon(Icons.restart_alt),
                      onTap: _resetting ? null : _resetData,
                    ),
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
