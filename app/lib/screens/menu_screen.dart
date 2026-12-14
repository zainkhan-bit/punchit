import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/layout.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/cart_line.dart';
import '../widgets/item_avatar.dart';
import '../widgets/motion.dart';
import '../widgets/ui_kit.dart';
import 'choose_table_screen.dart';
import 'item_options_screen.dart';
import 'order_summary_screen.dart';
import 'your_orders_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  List<MenuCategory> _categories = [];
  List<MenuItem> _items = [];
  int _categoryIndex = 0;
  String _search = '';
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  bool _loadFailed = false;
  bool _leaving = false;
  bool _cartOpen = false;
  late final PosRepository _repo;
  int _loadRevision = 0;

  @override
  void initState() {
    super.initState();
    _repo = context.read<PosRepository>();
    _repo.changes.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    _repo.changes.removeListener(_refresh);
    _searchCtrl.dispose();
    super.dispose();
  }

  // Owner changes (item OFF/ON, new products) show up without reopening the menu.
  void _refresh() => _load(quiet: true);

  void _clearSearch() {
    _searchCtrl.clear();
    setState(() => _search = '');
  }

  Future<void> _load({bool quiet = false}) async {
    final revision = ++_loadRevision;
    if (!quiet) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
    }
    try {
      final (categories, items) = await (_repo.getCategories(), _repo.getMenuItems()).wait;
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _categories = categories;
        _items = items;
        if (_categoryIndex > categories.length) _categoryIndex = 0;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || revision != _loadRevision || (quiet && !_loadFailed)) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  List<MenuItem> get _visibleItems {
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      return _items.where((i) => i.name.toLowerCase().contains(q)).toList();
    }
    if (_categoryIndex == 0) return _items;
    final catId = _categories[_categoryIndex - 1].id;
    return _items.where((i) => i.categoryId == catId).toList();
  }

  void _notAvailable(MenuItem item) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} is not available right now')));
  }

  Future<void> _openOptions(MenuItem item) async {
    if (!item.isAvailable) return _notAvailable(item);
    final order = context.read<OrderProvider>();
    final cartItem = await ItemOptionsScreen.open(context, item);
    if (mounted && cartItem != null) order.addToCart(cartItem);
  }

  void _quickAdd(MenuItem item) {
    if (!item.isAvailable) return _notAvailable(item);
    // A size or a required option has to be chosen first.
    if (item.hasSizes || item.modifierGroups.any((g) => g.minSelect > 0)) {
      _openOptions(item);
      return;
    }
    final order = context.read<OrderProvider>();
    final i = order.cart.indexWhere(
            (c) => c.item.id == item.id && c.size == null && c.modifiers.isEmpty && c.note.isEmpty);
    if (i == -1) {
      order.addToCart(CartItem(item: item, modifiers: []));
    } else {
      order.changeQty(i, 1);
    }
  }

  Future<void> _editLine(CartItem current) async {
    final order = context.read<OrderProvider>();
    final updated = await ItemOptionsScreen.open(context, current.item, existing: current);
    if (!mounted || updated == null) return;
    final i = order.cart.indexOf(current);
    if (i != -1) order.updateCartItem(i, updated);
  }

  void _openReview() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const OrderSummaryScreen()),
      );

  Future<void> _recallOrder(OrderProvider draft) async {
    final selected = await Navigator.of(context).push<PlacedOrder>(
      MaterialPageRoute<PlacedOrder>(
        builder: (_) => const YourOrdersScreen(recall: true),
      ),
    );
    if (!mounted || selected == null || draft.addOnTo?.id == selected.id) return;
    final lock = selected.lock;
    if (lock != null &&
        lock.session != context.read<PosRepository>().sessionId &&
        lock.isLiveAt(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #${selected.id} is open by ${lock.staffName} on another device')),
      );
      return;
    }
    if (draft.hasUnsentOrder) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Replace the current draft?'),
          content: Text('Recalling order #${selected.id} will discard your unsent draft.'),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep draft'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard draft and recall'),
            ),
          ],
        ),
      );
      if (!mounted || discard != true) return;
    }
    setState(() => _cartOpen = true);
    draft.startAddOn(selected);
  }

  Future<void> _leaveWithDraft(OrderProvider order) async {
    if (_leaving) return;
    _leaving = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Leave the menu?'),
        content: const Text('You can resume this unsent order from the dashboard.'),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Stay here'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard draft'),
          ),
        ],
      ),
    );
    _leaving = false;
    if (!mounted || discard == null) return;
    if (discard) order.resetOrder();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _build);

  Widget _build(BuildContext context, BoxConstraints constraints) {
    final order = context.watch<OrderProvider>();
    final theme = Theme.of(context);
    final items = _visibleItems;
    final addOn = order.addOnTo;
    final title = addOn != null
        ? 'Add-on · Order #${addOn.id}'
        : order.isDineIn
            ? (order.waitingForTable
                ? 'Dine-in · Table waiting'
                : 'Dine-in · Table ${order.table?.tableNumber ?? '—'}')
            : 'Take an order';
    final subtitle = order.isDineIn
        ? [order.hall?.name, order.server?.name].nonNulls.join(' · ')
        : (order.customerName.isEmpty ? 'Takeaway' : 'Takeaway · ${order.customerName}');
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final wide = isWide(constraints);
    final tabletLayout = constraints.maxWidth >= 1000;
    final categoryRail = tabletLayout && _categories.isNotEmpty;
    const railWidth = 168.0;
    // Product cards per row in the space left next to the side panel.
    final columns = columnsFor(
      constraints.maxWidth - (wide ? 360 : 0) - (categoryRail ? railWidth : 0),
      minWidth: 280,
    );
    final viewOrder = PrimaryButton(
      label: order.cart.isEmpty
          ? 'View order'
          : 'View order · ${countLabel(order.itemCount, 'item')} · ${rs(order.subtotal)}',
      onPressed: order.cart.isEmpty ? null : _openReview,
    );
    final section = _search.isNotEmpty
        ? 'SEARCH RESULTS'
        : _categoryIndex == 0
            ? 'All items'
            : _categories[_categoryIndex - 1].name.toUpperCase();

    return PopScope(
      canPop: !order.hasUnsentOrder,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveWithDraft(order);
      },
      child: Scaffold(
        bottomNavigationBar: keyboardOpen || wide
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.all(AppDimensions.screenPadding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (order.cart.isNotEmpty) ...[
                      _CartPanel(
                        order: order,
                        open: _cartOpen,
                        maxListHeight:
                            constraints.maxHeight * (isLandscape(constraints) ? 0.25 : 0.4),
                        onToggle: () => setState(() => _cartOpen = !_cartOpen),
                        onEdit: _editLine,
                      ),
                      const SizedBox(height: 8),
                    ],
                    viewOrder,
                  ],
                ),
              ),
        body: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (categoryRail)
                    SizedBox(width: railWidth, child: _categoryRail(theme)),
                  Expanded(child: _menuBody(order, items, title, subtitle, section, theme,
                      columns, showCategoryPills: !categoryRail)),
                  SizedBox(
                    width: 360,
                    child: SafeArea(
                      left: false,
                      minimum: const EdgeInsets.all(AppDimensions.screenPadding),
                      child: Column(
                        children: [
                          Expanded(
                            child: _CartPanel(
                              order: order,
                              open: true,
                              pinSubtotal: categoryRail,
                              onEdit: _editLine,
                            ),
                          ),
                          const SizedBox(height: 8),
                          viewOrder,
                          if (tabletLayout && !keyboardOpen) ...[
                            const SizedBox(height: 8),
                            SecondaryButton(
                              label: 'Recall Order',
                              onPressed: () => _recallOrder(order),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : _menuBody(order, items, title, subtitle, section, theme, columns),
      ),
    );
  }

  Widget _categoryRail(ThemeData theme) {
    return SafeArea(
      right: false,
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Text('Categories', style: theme.textTheme.titleSmall),
            ),
            for (final (index, label) in [
              'All items',
              for (final category in _categories) category.name,
            ].indexed)
              ListTile(
                title: Text(label),
                selected: _search.isEmpty && _categoryIndex == index,
                selectedTileColor: theme.colorScheme.secondaryContainer,
                selectedColor: theme.colorScheme.onSecondaryContainer,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onTap: () {
                  _searchCtrl.clear();
                  setState(() {
                    _categoryIndex = index;
                    _search = '';
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _menuBody(OrderProvider order, List<MenuItem> items, String title, String subtitle,
      String section, ThemeData theme, int columns, {bool showCategoryPills = true}) {
    Widget card(MenuItem item) => _MenuItemCard(
          key: ValueKey(item.id),
          item: item,
          qtyInCart: order.cart
              .where((line) => line.item.id == item.id)
              .fold(0, (count, line) => count + line.quantity),
          onTap: () => _openOptions(item),
          onAdd: () => _quickAdd(item),
        );
    final addOn = order.addOnTo;
    return SafeArea(
          bottom: false,
          child: Column(
            children: [
              ScreenHeader(
                title: title,
                subtitle: subtitle,
                trailing: order.isDineIn && addOn == null
                    ? IconButton(
                        tooltip: 'Change table',
                        icon: const Icon(Icons.table_restaurant_outlined),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ChooseTableScreen(changeOnly: true),
                          ),
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: AppDimensions.screenPadding),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: TextField(
                        controller: _searchCtrl,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) => setState(() => _search = value.trim()),
                        decoration: InputDecoration(
                          labelText: 'Search menu',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _search.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: _clearSearch,
                                ),
                        ),
                      ),
                    ),
                    if (showCategoryPills && _search.isEmpty && _categories.isNotEmpty)
                      PillScroller(
                        options: ['All items', for (final category in _categories) category.name],
                        selectedIndex: _categoryIndex,
                        onChanged: (index) => setState(() => _categoryIndex = index),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_loading)
                            const SkeletonList(count: 4, itemHeight: 76)
                          else if (_loadFailed) ...[
                            const NoteBanner(
                              text: 'Could not load the menu. Try again.',
                              type: NoteType.error,
                            ),
                            TextButton(onPressed: _load, child: const Text('Try again')),
                          ] else ...[
                            Text(
                              _categoryIndex == 0 && _search.isEmpty && _categories.isNotEmpty
                                  ? 'Menu · ${countLabel(items.length, 'item')}'
                                  : section,
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 8),
                            if (items.isEmpty)
                              Text(
                                _search.isNotEmpty ? 'No items match your search.' : 'No items in this category.',
                                style: theme.textTheme.bodyMedium,
                              ),
                          ],
                        ],
                      ),
                    ),
                    if (!_loading && !_loadFailed)
                      if (columns == 1)
                        for (final item in items)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: card(item),
                          )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: CardColumns(
                            columns: columns,
                            spacing: 10,
                            children: [
                              for (final item in items)
                                Padding(padding: const EdgeInsets.only(bottom: 10), child: card(item)),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        );
  }
}

/// The unsent order while punching: collapsible at the bottom on phones, a side panel on wide screens.
class _CartPanel extends StatelessWidget {
  final OrderProvider order;
  final bool open;
  final bool pinSubtotal;

  /// Bottom panel limit; null fills the side panel's height.
  final double? maxListHeight;

  /// Null keeps the panel open (side panel).
  final VoidCallback? onToggle;
  final void Function(CartItem line) onEdit;

  const _CartPanel({
    required this.order,
    required this.open,
    required this.onEdit,
    this.pinSubtotal = false,
    this.maxListHeight,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recalled = order.addOnTo;
    final header = Row(
      children: [
        Icon(Icons.receipt_long_outlined, color: scheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                recalled == null ? 'Current order' : 'Order #${recalled.id}',
                style: theme.textTheme.titleSmall,
              ),
              Text(
                recalled != null
                    ? recalled.label
                    : order.cart.isEmpty
                    ? 'No items yet'
                    : '${countLabel(order.itemCount, 'item')} · ${rs(order.subtotal)}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (onToggle != null) Icon(open ? Icons.expand_more : Icons.expand_less),
      ],
    );
    final list = ListView(
      shrinkWrap: maxListHeight != null,
      padding: const EdgeInsets.only(top: 10),
      children: [
        if (recalled != null) ...[
          Text('Already sent', style: theme.textTheme.labelLarge),
          for (final line in recalled.liveItems)
            AmountRow('${line.quantity} × ${line.title}', rs(line.lineTotal)),
          const Divider(),
          Text('New items', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          if (order.cart.isEmpty)
            const Text('Select items from the menu to add them to this order.'),
        ],
        for (var i = 0; i < order.cart.length; i++)
          Padding(
            key: ObjectKey(order.cart[i]),
            padding: const EdgeInsets.only(bottom: 8),
            child: CartLine(
              cartItem: order.cart[i],
              onEdit: () => onEdit(order.cart[i]),
              onMinus: () => order.changeQty(i, -1),
              onPlus: () => order.changeQty(i, 1),
              onDelete: () => order.removeFromCart(i),
            ),
          ),
        if (!pinSubtotal && order.cart.isNotEmpty)
          AmountRow(recalled == null ? 'Subtotal' : 'Add-on subtotal',
              rs(order.subtotal), bold: true),
      ],
    );
    return InfoCard(
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: maxListHeight == null ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (onToggle == null)
            header
          else
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: onToggle,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppDimensions.minTouchTarget),
                  child: header,
                ),
              ),
            ),
          if (open)
            if (maxListHeight case final max?)
              ConstrainedBox(constraints: BoxConstraints(maxHeight: max), child: list)
            else
              Expanded(child: list),
          if (pinSubtotal && order.cart.isNotEmpty) ...[
            const Divider(),
            AmountRow(recalled == null ? 'Subtotal' : 'Add-on subtotal',
                rs(order.subtotal), bold: true),
          ],
        ],
      ),
    );
  }
}

class _MenuItemCard extends StatelessWidget {
  final MenuItem item;
  final int qtyInCart;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  const _MenuItemCard({
    super.key,
    required this.item,
    required this.qtyInCart,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final details = !item.isAvailable
        ? 'Unavailable'
        : item.hasOptions
            ? [
                if (item.hasSizes) item.availableSizes.map((s) => s.name).join(' / '),
                ...item.modifierGroups.map((group) => group.name),
              ].join(' · ')
            : null;

    final compact = isCompact(context);
    return InfoCard(
      onTap: item.isAvailable ? onTap : null,
      padding: compact ? const EdgeInsets.fromLTRB(10, 6, 6, 6) : const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Row(
        children: [
          ItemAvatar(item: item, width: compact ? 36 : 44, height: compact ? 36 : 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: theme.textTheme.titleSmall),
                Text(item.hasSizes ? 'from ${rs(item.startingPrice)}' : rs(item.price),
                    style: TextStyle(color: scheme.onSurfaceVariant)),
                if (details != null)
                  Text(
                    details,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: item.isAvailable ? scheme.onSurfaceVariant : scheme.error,
                    ),
                  ),
                if (qtyInCart > 0)
                  Text('$qtyInCart in order', style: TextStyle(color: scheme.primary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: 'Add ${item.name}',
            child: IconButton.filledTonal(
              style: IconButton.styleFrom(
                minimumSize: Size.square(compact ? 40 : AppDimensions.minTouchTarget),
              ),
              tooltip: 'Add',
              onPressed: item.isAvailable ? onAdd : null,
              icon: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }
}
