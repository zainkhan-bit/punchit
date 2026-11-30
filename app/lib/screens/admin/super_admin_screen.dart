import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../widgets/ui_kit.dart';
import '../../data/mock_pos_repository.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../providers/order_provider.dart';

class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  int _tab = 0;
  String? _banner;

  final List<Map<String, dynamic>> _tenants = [
    {
      'id': 1,
      'name': 'PunchIt Premium Restaurant',
      'slug': 'punchit-demo',
      'status': 'active',
      'plan': 'Enterprise Pro',
      'branches': 2,
      'staff': 8,
      'monthly_revenue': 25000
    },
    {
      'id': 2,
      'name': 'Tikka House & Grill',
      'slug': 'tikka-house',
      'status': 'active',
      'plan': 'Pro',
      'branches': 1,
      'staff': 5,
      'monthly_revenue': 12000
    },
    {
      'id': 3,
      'name': 'Bistro Cafe',
      'slug': 'bistro-cafe',
      'status': 'suspended',
      'plan': 'Basic',
      'branches': 1,
      'staff': 3,
      'monthly_revenue': 0
    },
  ];

  final List<Map<String, dynamic>> _plans = [
    {'name': 'Basic', 'price': 2999, 'max_branches': 1, 'max_staff': 5},
    {'name': 'Pro', 'price': 5999, 'max_branches': 3, 'max_staff': 15},
    {'name': 'Enterprise Pro', 'price': 11999, 'max_branches': 10, 'max_staff': 50},
  ];

  Future<void> _onboardTenant() async {
    final form = GlobalKey<FormState>();
    var name = '';
    var slug = '';
    var plan = 'Pro';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Add sample restaurant'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Restaurant name'),
                onChanged: (value) => name = value.trim(),
                validator: (_) => name.isEmpty ? 'Enter a name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Tenant slug'),
                onChanged: (value) => slug = value.trim().toLowerCase(),
                validator: (_) {
                  if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(slug)) {
                    return 'Use letters, numbers and hyphens';
                  }
                  if (_tenants.any((tenant) => tenant['slug'] == slug)) {
                    return 'This slug is already in use';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: plan,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Sample plan'),
                items: [
                  for (final item in _plans)
                    DropdownMenuItem(value: item['name'] as String, child: Text(item['name'] as String)),
                ],
                onChanged: (value) => plan = value ?? 'Pro',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Add sample'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _tenants.add({
        'name': name, 'slug': slug, 'status': 'active', 'plan': plan,
        'branches': 1, 'staff': 1,
      });
      _banner = '$name added to the sample tenants.';
    });
  }

  Future<void> _toggleStatus(Map<String, dynamic> tenant) async {
    final active = tenant['status'] == 'active';
    final action = active ? 'Suspend' : 'Activate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action sample tenant?'),
        content: Text(tenant['name'] as String),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      tenant['status'] = active ? 'suspended' : 'active';
      _banner = "${tenant['name']} sample status updated.";
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<OrderProvider?>()?.loggedInStaff?.role;
    final allowed = role == StaffRoles.superAdmin || role == StaffRoles.owner;
    final demo = kDebugMode &&
        const bool.fromEnvironment('PUNCHIT_DEMO_MODE') &&
        context.read<PosRepository?>() is MockPosRepository;
    if (!allowed || !demo) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Super Admin & SaaS Dashboard'),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppDimensions.screenPadding),
                    child: Text(
                      allowed
                          ? 'Live tenant management and subscription billing are unavailable.'
                          : 'This dashboard requires owner or Super Admin access.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final activeTenants = _tenants.where((t) => t['status'] == 'active').length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(
              title: 'Super Admin & SaaS Dashboard',
              subtitle: 'Sample data · Changes reset when you leave',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  if (_banner != null) ...[
                    NoteBanner(text: _banner!, type: NoteType.success),
                    const SizedBox(height: 10),
                  ],
                  PillTabs(
                    options: const ['Tenants', 'Plans', 'Stats'],
                    selectedIndex: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_tab == 0) ...[
                    for (final t in _tenants)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(t['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            'Slug: ${t['slug']} · Plan: ${t['plan']} · Branches: ${t['branches']} · Staff: ${t['staff']}',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          trailing: Chip(
                            backgroundColor: t['status'] == 'active' ? colors.primaryContainer : colors.errorContainer,
                            label: Text(
                              t['status'].toString().toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: t['status'] == 'active' ? colors.onPrimaryContainer : colors.onErrorContainer,
                              ),
                            ),
                          ),
                          onTap: () => _toggleStatus(t),
                        ),
                      ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Add sample restaurant',
                      onPressed: _onboardTenant,
                    ),
                  ] else if (_tab == 1) ...[
                    for (final p in _plans)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Max Branches: ${p['max_branches']} · Max Staff: ${p['max_staff']}\n${rs((p['price'] as int).toDouble())}/mo'),

                        ),
                      ),
                  ] else ...[
                    InfoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Platform Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text('Total Active Restaurants: $activeTenants'),
                          const SizedBox(height: 4),
                          Text('Total Platform Tenants: ${_tenants.length}'),
                          const SizedBox(height: 4),
                          const Text('Sample tenant counts'),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
