import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/motion.dart';
import '../widgets/order_card.dart';
import '../widgets/ui_kit.dart';
import 'order_detail_screen.dart';
import 'server_nav.dart';

class YourOrdersScreen extends StatefulWidget {
  final bool recall;

  const YourOrdersScreen({super.key, this.recall = false});

  @override
  State<YourOrdersScreen> createState() => _YourOrdersScreenState();
}

class _YourOrdersScreenState extends State<YourOrdersScreen> {
  List<PlacedOrder> _orders = [];
  int _tab = 0;
  bool _loading = true;
  bool _loadFailed = false;
  bool _opening = false;
  int _revision = 0;
  final _searchController = TextEditingController();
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
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesOrder(PlacedOrder order, String query) {
    final table = order.table?.tableNumber;
    return [
      '#${order.id}',
      order.label,
      order.server.name,
      if (table != null) ...[
        'Table $table',
        'T${table.toString().padLeft(2, '0')}',
      ],
    ].any((value) => value.toLowerCase().contains(query));
  }

  Future<void> _load() async {
    final revision = ++_revision;
    final staff = context.read<OrderProvider>().loggedInStaff;
    try {
      final orders = await _repository.getOrders(activeOnly: widget.recall);
      if (!mounted || revision != _revision) return;
      setState(() {
        _orders = staff?.role == StaffRoles.server
            ? orders.where((order) => order.server.id == staff!.id).toList()
            : orders;
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _open(PlacedOrder order) async {
    if (_opening) return;
    _opening = true;
    if (widget.recall) {
      Navigator.of(context).pop(order);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OrderDetailScreen(orderId: order.id),
    ));
    if (!mounted) return;
    _opening = false;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final active = _orders.where((order) => order.isActive).toList();
    final completed = _orders.where((order) => order.isPaid).toList();
    final showingActive = _tab == 0;
    final query = _searchController.text.trim().toLowerCase();
    final shown = (showingActive ? active : completed)
        .where((order) => _matchesOrder(order, query));

    return Scaffold(
      bottomNavigationBar: widget.recall ? null : RoleBottomNav(
        items: const [
          ...serverNavItems,
          NavItem(Icons.account_circle_outlined, 'Profile'),
        ],
        currentIndex: 1,
        onTap: (index) {
          if (index != 1) openServerTab(context, index);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: widget.recall ? 'Recall pending orders' : 'Manage your orders',
              subtitle: _loading
                  ? null
                  : widget.recall
                      ? countLabel(active.length, 'pending order')
                      : '${active.length} active · ${completed.length} paid',
              onBack: widget.recall ? null : () => openServerTab(context, 0),
            ),
            if (!widget.recall) Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPadding),
              child: PillTabs(
                options: const ['Active', 'Completed'],
                selectedIndex: _tab,
                onChanged: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Search orders',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear order search',
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(_searchController.clear),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_loadFailed) ...[
                      const NoteBanner(
                        text: 'Could not refresh orders. Try again to see the latest status.',
                        type: NoteType.warning,
                      ),
                      TextButton(onPressed: _load, child: const Text('Try again')),
                    ],
                    if (_loading)
                      const SkeletonList(count: 3)
                    else if (shown.isEmpty && !_loadFailed)
                      Text(query.isNotEmpty
                          ? 'No orders match your search.'
                          : showingActive ? 'No active orders.' : 'No completed orders.')
                    else
                      for (final order in shown)
                        Padding(
                          key: ValueKey(order.id),
                          padding: const EdgeInsets.only(bottom: 10),
                          child: OrderCard(
                            order: order,
                            onTap: _loadFailed ? null : () => _open(order),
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
