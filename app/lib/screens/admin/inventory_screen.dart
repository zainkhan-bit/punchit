import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../widgets/ui_kit.dart';
import '../../widgets/admin_guard.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  int _tab = 0;
  String? _banner;

  final List<Map<String, dynamic>> _items = [
    {'name': 'Mozzarella Cheese', 'sku': 'INV-CHE-01', 'unit': 'kg', 'stock': 25.5, 'reorder': 10.0, 'cost': 1400},
    {'name': 'Chicken Boneless', 'sku': 'INV-CHK-02', 'unit': 'kg', 'stock': 8.0, 'reorder': 15.0, 'cost': 750},
    {'name': 'Burger Buns', 'sku': 'INV-BUN-03', 'unit': 'pcs', 'stock': 120.0, 'reorder': 50.0, 'cost': 45},
    {'name': 'Cooking Oil', 'sku': 'INV-OIL-04', 'unit': 'ltr', 'stock': 4.5, 'reorder': 10.0, 'cost': 520},
  ];

  final List<Map<String, dynamic>> _suppliers = [
    {'name': 'Metro Cash & Carry', 'contact': 'Imran Khan', 'phone': '+92 300 1234567'},
    {'name': 'Poultry Farms Ltd', 'contact': 'Usman Ali', 'phone': '+92 321 9876543'},
  ];

  Future<void> _adjustStock(Map<String, dynamic> item) async {
    String quantity = '';
    String type = 'wastage';
    final formKey = GlobalKey<FormState>();
    final qty = await showDialog<double>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Adjust Stock · ${item['name']}'),
          scrollable: true,
          content: Form(
            key: formKey,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Adjustment Type'),
                items: const [
                  DropdownMenuItem(value: 'wastage', child: Text('Wastage / Spoilage')),
                  DropdownMenuItem(value: 'received', child: Text('Stock Received')),
                  DropdownMenuItem(value: 'count', child: Text('Audit Correction')),
                ],
                onChanged: (v) => type = v ?? 'wastage',
              ),
              const SizedBox(height: 12),
              TextFormField(
                onChanged: (value) => quantity = value,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  final number = double.tryParse(value?.trim() ?? '');
                  return number == null || !number.isFinite || number <= 0
                      ? 'Enter a positive quantity'
                      : null;
                },
                decoration: InputDecoration(labelText: 'Quantity (${item['unit']})'),
              ),
            ],
          ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(ctx, double.parse(quantity.trim()));
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (!mounted || qty == null) return;
    setState(() {
      final stock = item['stock'] as num;
      item['stock'] = type == 'received' ? stock + qty : (stock - qty).clamp(0, 99999);
      _banner = "Sample stock updated for ${item['name']}.";
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    const demo = kDebugMode && bool.fromEnvironment('PUNCHIT_DEMO_MODE');
    if (!demo) {
      return const Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScreenHeader(title: 'Inventory & Procurement'),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppDimensions.screenPadding),
                    child: Text(
                      'Live inventory is unavailable for this restaurant.',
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
    final lowStockCount = _items.where((i) => i['stock'] <= i['reorder']).length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(
              title: 'Inventory & Procurement',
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
                  if (lowStockCount > 0) ...[
                    NoteBanner(
                      text: '$lowStockCount sample items at or below reorder level.',
                      type: NoteType.warning,
                    ),
                    const SizedBox(height: 10),
                  ],
                  PillTabs(
                    options: const ['Stock Items', 'Suppliers', 'Purchase Orders'],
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
                    for (final item in _items)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            item['name'],
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'SKU: ${item['sku']} · Stock: ${item['stock']} ${item['unit']} (Reorder: ${item['reorder']})',
                            style: TextStyle(
                              color: item['stock'] <= item['reorder']
                                  ? Theme.of(context).colorScheme.error
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: "Adjust stock for ${item['name']}",
                            icon: const Icon(Icons.edit_note),
                            onPressed: () => _adjustStock(item),
                          ),
                        ),
                      ),
                  ] else if (_tab == 1) ...[
                    for (final sup in _suppliers)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(sup['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Contact: ${sup['contact']} · ${sup['phone']}'),
                          trailing: const Icon(Icons.phone_outlined),
                        ),
                      ),
                  ] else ...[
                    const InfoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Recent Purchase Orders', style: TextStyle(fontWeight: FontWeight.bold)),
                          SizedBox(height: 8),
                          Text('PO-2025-001 · Metro Cash & Carry · Rs 45,000 · Status: Received'),
                          SizedBox(height: 4),
                          Text('PO-2025-002 · Poultry Farms Ltd · Rs 18,000 · Status: Ordered'),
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
