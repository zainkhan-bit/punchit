import 'package:flutter/material.dart';

import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/app_drawer.dart';
import 'choose_table_screen.dart';
import 'menu_screen.dart';
import 'order_type_screen.dart';
import 'your_orders_screen.dart';

bool hasUnsentOrder(OrderProvider order) => order.hasUnsentOrder;

Future<void> startNewOrder(
  NavigatorState nav,
  OrderProvider order,
  OrderType type,
) async {
  if (!order.startOrder(type)) {
    final discard = await showDialog<bool>(
      context: nav.context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Discard unsent order?'),
        content: const Text('Starting a different order will discard this draft.'),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard draft'),
          ),
        ],
      ),
    );
    if (discard != true || !nav.mounted) return;
    order.startOrder(type, discardDraft: true);
  }

  nav.push(MaterialPageRoute<void>(
    builder: (_) => type == OrderType.dineIn && !order.hasTableDetails
        ? const ChooseTableScreen()
        : const MenuScreen(),
  ));
}

Future<void> openServerTab(BuildContext context, int index) async {
  if (index == 3) {
    showProfileModal(context);
    return;
  }

  final nav = Navigator.of(context);
  if (index == 0 || ModalRoute.of(context)?.settings.name != OrderTypeScreen.routeName) {
    var foundDashboard = false;
    nav.popUntil((route) {
      foundDashboard = route.settings.name == OrderTypeScreen.routeName;
      return foundDashboard || route.isFirst;
    });
    if (!foundDashboard) nav.push(OrderTypeScreen.route());
  }

  final page = switch (index) {
    1 => const YourOrdersScreen(),
    2 => const OrderTypeScreen(tablesOnly: true),
    _ => null,
  };
  if (page != null) {
    nav.push(MaterialPageRoute<void>(builder: (_) => page));
  }
}
