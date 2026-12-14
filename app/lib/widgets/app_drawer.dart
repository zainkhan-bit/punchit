import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../saas/saas_session.dart';
import '../saas/subscription_card.dart' show openSubscription;
import '../screens/admin/admin_home_screen.dart';
import '../screens/admin/daily_report_screen.dart';
import '../screens/admin/inventory_screen.dart';
import '../screens/admin/products_screen.dart';
import '../screens/admin/restaurant_settings_screen.dart';
import '../screens/admin/staff_screen.dart';
import '../screens/admin/super_admin_screen.dart';
import '../screens/kitchen/kitchen_queue_screen.dart';
import '../screens/login_screen.dart';
import '../screens/server_nav.dart';
import 'sign_out_dialog.dart';
import 'branding.dart';
import 'ui_kit.dart';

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

  void _openOrderTab(BuildContext context, int index) {
    Navigator.pop(context);
    openServerTab(context, index);
  }

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<OrderProvider>().loggedInStaff;
    final scheme = Theme.of(context).colorScheme;
    // Kitchen staff only see the queue; everyone else except admins gets no queue.
    final showOrderItems = staff?.role != StaffRoles.kitchen;
    final showKitchen = staff?.canRunKitchen == true;

    return Drawer(
      backgroundColor: scheme.surface,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _StaffIdentity(staff: staff),
                  ),
                  const Divider(),
                  if (showOrderItems) ...[
                    _DrawerItem(
                      icon: Icons.dashboard_outlined,
                      label: 'Dashboard Overview',
                      onTap: () => staff?.isAdmin == true
                          ? _navTo(context, const AdminHomeScreen())
                          : _openOrderTab(context, 0),
                    ),
                    _DrawerItem(
                      icon: Icons.add_shopping_cart_outlined,
                      label: 'POS Order Punching',
                      onTap: () => _openOrderTab(context, 0),
                    ),
                    _DrawerItem(
                      icon: Icons.table_restaurant_outlined,
                      label: 'Tables & Floor Layout',
                      onTap: () => _openOrderTab(context, 2),
                    ),
                  ],
                  if (showKitchen)
                    _DrawerItem(
                      icon: Icons.kitchen_outlined,
                      label: 'Kitchen Display Queue',
                      onTap: () => _navTo(context, const KitchenQueueScreen()),
                    ),
                  if (showOrderItems)
                    _DrawerItem(
                      icon: Icons.receipt_long_outlined,
                      label: 'Active & Paid Orders',
                      onTap: () => _openOrderTab(context, 1),
                    ),

                  if (staff?.isAdmin == true) ...[
                    const Divider(height: 20),
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 4),
                      child: Text(
                        'MANAGEMENT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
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
                    if (staff?.role == StaffRoles.owner && SaasSession.of(context) != null)
                      _DrawerItem(
                        icon: Icons.devices_outlined,
                        label: 'Subscription & devices',
                        onTap: () {
                          Navigator.pop(context);
                          openSubscription(context);
                        },
                      ),
                  ],

                  if (staff?.role == StaffRoles.superAdmin) ...[
                    const Divider(height: 20),
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 4),
                      child: Text(
                        'PLATFORM SAAS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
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
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: CreditsLine(),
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
      leading: Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      title: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      minTileHeight: AppDimensions.minTouchTarget,
      horizontalTitleGap: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.buttonRadius)),
      onTap: onTap,
    );
  }
}

class _StaffIdentity extends StatelessWidget {
  const _StaffIdentity({required this.staff});

  final Staff? staff;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = staff?.name.trim() ?? '';
    final employee = staff;

    return Row(
      children: [
        ExcludeSemantics(
          child: CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            child: Text(name.isEmpty ? 'P' : name.characters.first.toUpperCase()),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? 'Employee' : name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (employee != null)
                Text(
                  '${employee.employeeCode} · ${StaffRoles.label(employee.role)}',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

void showProfileModal(BuildContext context) {
  final staff = context.read<OrderProvider>().loggedInStaff;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StaffIdentity(staff: staff),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Sign Out',
              onPressed: () async {
                Navigator.pop(sheetContext);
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
    ),
  );
}
