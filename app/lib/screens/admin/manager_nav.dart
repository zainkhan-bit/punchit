import 'package:flutter/material.dart';

import 'daily_report_screen.dart';
import 'products_screen.dart';
import 'restaurant_settings_screen.dart';

void openManagerTab(BuildContext context, int index) {
  final nav = Navigator.of(context);
  if (index == 0) {
    nav.popUntil((route) => route.isFirst);
    return;
  }

  final destination = switch (index) {
    1 => (name: '/manage/menu', page: const ProductsScreen()),
    2 => (name: '/manage/reports', page: const DailyReportScreen()),
    3 => (name: '/manage/settings', page: const RestaurantSettingsScreen()),
    _ => null,
  };
  if (destination == null ||
      ModalRoute.of(context)?.settings.name == destination.name) {
    return;
  }
  nav.popUntil((route) => route.isFirst);
  nav.push(MaterialPageRoute<void>(
    settings: RouteSettings(name: destination.name),
    builder: (_) => destination.page,
  ));
}
