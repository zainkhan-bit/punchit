import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../screens/admin/admin_home_screen.dart';
import '../screens/admin/daily_report_screen.dart';
import '../screens/admin/inventory_screen.dart';
import '../screens/admin/products_screen.dart';
import '../screens/admin/restaurant_settings_screen.dart';
import '../screens/admin/staff_screen.dart';
import '../screens/admin/super_admin_screen.dart';
import '../screens/choose_table_screen.dart';
import '../screens/kitchen/kitchen_queue_screen.dart';
import '../screens/login_screen.dart';
import '../screens/order_type_screen.dart';
import '../screens/your_orders_screen.dart';
import 'sign_out_dialog.dart';
import 'ui_kit.dart';

/// Comprehensive Left Side Drawer for PunchIt Fusion SaaS Platform Navigation
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  Future<void> _logout(BuildContext context) async {
    if (!await confirmSignOut(context)) return;
    if (!context.mounted) return;
    Navigator.pop(context); // Close drawer
    context.read<OrderProvider>().logout();
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _navTo(BuildContext context, Widget page) {
    Navigator.pop(context); // Close drawer
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<OrderProvider>().loggedInStaff;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(
                gradient: AppGradients.hero,
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: AppColors.mintGreen,
                child: Text(
                  staff?.name.substring(0, 1).toUpperCase() ?? 'P',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              ),
              accountName: Text(
                staff?.name ?? 'Employee',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              accountEmail: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${staff?.employeeCode ?? ''} · ${staff == null ? '' : StaffRoles.label(staff.role)}',
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

            // Branch & Tenant Info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : AppColors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? AppColors.darkDivider : AppColors.divider),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.storefront_outlined, size: 20, color: AppColors.forestGreen),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PunchIt Demo Restaurant',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Main Branch · Gulberg III',
                            style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.unfold_more, size: 18, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),

            const Divider(),

            // Drawer Navigation Links
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  _DrawerItem(
                    icon: Icons.dashboard_outlined,
                    label: 'Dashboard Overview',
                    onTap: () => _navTo(context, staff?.isAdmin == true ? const AdminHomeScreen() : const OrderTypeScreen()),
                  ),
                  _DrawerItem(
                    icon: Icons.add_shopping_cart_outlined,
                    label: 'POS Order Punching',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(OrderTypeScreen.route());
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.table_restaurant_outlined,
                    label: 'Tables & Floor Layout',
                    onTap: () => _navTo(context, const ChooseTableScreen()),
                  ),
                  _DrawerItem(
                    icon: Icons.kitchen_outlined,
                    label: 'Kitchen Display Queue',
                    onTap: () => _navTo(context, const KitchenQueueScreen()),
                  ),
                  _DrawerItem(
                    icon: Icons.receipt_long_outlined,
                    label: 'Active & Paid Orders',
                    onTap: () => _navTo(context, const YourOrdersScreen()),
                  ),

                  if (staff?.isAdmin == true) ...[
                    const Divider(height: 20),
                    const Padding(
                      padding: EdgeInsets.only(left: 12, bottom: 4),
                      child: Text('MANAGEMENT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                    ),
                    _DrawerItem(
                      icon: Icons.restaurant_menu_outlined,
                      label: 'Menu & Products',
                      onTap: () => _navTo(context, const ProductsScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.inventory_2_outlined,
                      label: 'Inventory & Procurement',
                      onTap: () => _navTo(context, const InventoryScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.people_outline,
                      label: 'Staff Accounts & Roles',
                      onTap: () => _navTo(context, const StaffScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.bar_chart_outlined,
                      label: 'Daily Sales & Reports',
                      onTap: () => _navTo(context, const DailyReportScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.settings_outlined,
                      label: 'Restaurant Settings',
                      onTap: () => _navTo(context, const RestaurantSettingsScreen()),
                    ),
                  ],

                  if (staff?.role == StaffRoles.superAdmin || staff?.role == StaffRoles.owner) ...[
                    const Divider(height: 20),
                    const Padding(
                      padding: EdgeInsets.only(left: 12, bottom: 4),
                      child: Text('PLATFORM SAAS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                    ),
                    _DrawerItem(
                      icon: Icons.admin_panel_settings_outlined,
                      label: 'Super Admin Portal',
                      onTap: () => _navTo(context, const SuperAdminScreen()),
                    ),
                  ],
                ],
              ),
            ),

            const Divider(),

            // Footer Actions
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text('Sign out'),
                      onPressed: () => _logout(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 20, color: AppColors.forestGreen),
      title: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      dense: true,
      horizontalTitleGap: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onTap: onTap,
    );
  }
}

/// Profile Action Modal / BottomSheet
void showProfileModal(BuildContext context) {
  final staff = context.read<OrderProvider>().loggedInStaff;

  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.forestGreen,
            child: Text(
              staff?.name.substring(0, 1).toUpperCase() ?? 'U',
              style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          Text(staff?.name ?? 'Employee User', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            'Employee Code: ${staff?.employeeCode ?? '-'} · ${staff == null ? '' : StaffRoles.label(staff.role)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.store, color: AppColors.forestGreen),
            title: Text('PunchIt Demo Restaurant'),
            subtitle: Text('Gulberg III Main Branch'),
          ),
          const ListTile(
            leading: Icon(Icons.verified_user_outlined, color: AppColors.forestGreen),
            title: Text('Security Status'),
            subtitle: Text('JWT Authenticated · Active Shift'),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Sign Out',
            onPressed: () async {
              Navigator.pop(ctx);
              if (!await confirmSignOut(context) || !context.mounted) return;
              context.read<OrderProvider>().logout();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                (_) => false,
              );
            },
          ),
        ],
      ),
    ),
  );
}
