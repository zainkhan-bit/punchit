import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../widgets/ui_kit.dart';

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

  void _adjustStock(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController();
        String type = 'wastage';
        return AlertDialog(
          title: Text('Adjust Stock · ${item['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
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
                controller: ctrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Quantity (${item['unit']})'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final qty = double.tryParse(ctrl.text) ?? 0;
                if (qty > 0) {
                  setState(() {
                    if (type == 'received') {
                      item['stock'] += qty;
                    } else {
                      item['stock'] = (item['stock'] - qty).clamp(0, 99999);
                    }
                    _banner = '${item['name']} stock updated by $qty ${item['unit']}.';
                  });
                }
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lowStockCount = _items.where((i) => i['stock'] <= i['reorder']).length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(
              title: 'Inventory & Procurement',
              subtitle: 'Stock tracking, wastage & suppliers',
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
                      text: 'WARNING: $lowStockCount items low in stock below reorder level!',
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
                                  : AppColors.textSecondary,
                            ),
                          ),
                          trailing: IconButton(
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
