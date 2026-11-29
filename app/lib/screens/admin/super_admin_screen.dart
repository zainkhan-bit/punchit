import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../widgets/ui_kit.dart';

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

  void _onboardTenant() {
    final nameCtrl = TextEditingController();
    final slugCtrl = TextEditingController();
    String selectedPlan = 'Pro';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Onboard New Restaurant Tenant'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Restaurant Name'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: slugCtrl,
              decoration: const InputDecoration(labelText: 'Tenant Subdomain / Slug'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedPlan,
              decoration: const InputDecoration(labelText: 'Subscription Plan'),
              items: _plans.map((p) => DropdownMenuItem<String>(
                value: p['name'] as String,
                child: Text('${p['name']} (${rs((p['price'] as int).toDouble())}/mo)'),
              )).toList(),
              onChanged: (v) => selectedPlan = v ?? 'Pro',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final slug = slugCtrl.text.trim().toLowerCase();
              if (name.isNotEmpty && slug.isNotEmpty) {
                setState(() {
                  _tenants.add({
                    'id': DateTime.now().millisecondsSinceEpoch,
                    'name': name,
                    'slug': slug,
                    'status': 'active',
                    'plan': selectedPlan,
                    'branches': 1,
                    'staff': 1,
                    'monthly_revenue': 5999
                  });
                  _banner = 'Restaurant $name successfully onboarded on $selectedPlan plan!';
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Register'),
          ),
        ],
      ),
    );
  }

  void _toggleStatus(Map<String, dynamic> tenant) {
    setState(() {
      tenant['status'] = tenant['status'] == 'active' ? 'suspended' : 'active';
      _banner = '${tenant['name']} status changed to ${tenant['status']}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeTenants = _tenants.where((t) => t['status'] == 'active').length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(
              title: 'Super Admin & SaaS Dashboard',
              subtitle: 'Multi-tenant management & subscription billing',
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
                    options: const ['Tenants', 'Subscription Plans', 'Platform Stats'],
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
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          trailing: Chip(
                            backgroundColor: t['status'] == 'active' ? AppColors.successBg : AppColors.peach,
                            label: Text(
                              t['status'].toString().toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: t['status'] == 'active' ? AppColors.green : AppColors.primary,
                              ),
                            ),
                          ),
                          onTap: () => _toggleStatus(t),
                        ),
                      ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Onboard New Restaurant Tenant',
                      onPressed: _onboardTenant,
                    ),
                  ] else if (_tab == 1) ...[
                    for (final p in _plans)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Max Branches: ${p['max_branches']} · Max Staff: ${p['max_staff']}'),
                          trailing: Text('${rs((p['price'] as int).toDouble())}/mo', style: const TextStyle(fontWeight: FontWeight.bold)),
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
                          const Text('Platform Status: All Systems Operational'),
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
