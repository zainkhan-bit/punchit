import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/order_card.dart';
import '../widgets/ui_kit.dart';
import 'server_nav.dart';

class OrderSentScreen extends StatefulWidget {
  final int orderId;
  final OrderType type;

  /// Set when an add-on KOT was sent rather than a new order.
  final int? addOnBatch;

  const OrderSentScreen({
    super.key,
    required this.orderId,
    required this.type,
    this.addOnBatch,
  });

  @override
  State<OrderSentScreen> createState() => _OrderSentScreenState();
}

class _OrderSentScreenState extends State<OrderSentScreen> {
  late Future<PlacedOrder?> _details;

  @override
  void initState() {
    super.initState();
    _details = _loadDetails();
  }

  Future<PlacedOrder?> _loadDetails() async {
    final orders = await context.read<PosRepository>().getOrders();
    return orders.where((order) => order.id == widget.orderId).firstOrNull;
  }

  Future<void> _startAnother() async {
    final nav = Navigator.of(context);
    final provider = context.read<OrderProvider>();
    final type = widget.type;
    await openServerTab(context, 0);
    if (nav.mounted) await startNewOrder(nav, provider, type);
  }

  @override
  Widget build(BuildContext context) {
    final attempt = _details;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Order #${widget.orderId}',
              subtitle: widget.addOnBatch == null
                  ? 'Sent to kitchen'
                  : 'Add-on #${widget.addOnBatch} sent to kitchen',
              onBack: () => openServerTab(context, 0),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.screenPadding),
                children: [
                  const NoteBanner(
                    text: 'Your order was saved and sent to the kitchen.',
                    type: NoteType.success,
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<PlacedOrder?>(
                    future: attempt,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const InfoCard(child: Text('Loading order details…'));
                      }
                      final order = snapshot.data;
                      if (order != null) return OrderCard(order: order);
                      return InfoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Order details are temporarily unavailable.'),
                            TextButton(
                              onPressed: () {
                                if (!identical(attempt, _details)) return;
                                final details = _loadDetails();
                                setState(() {
                                  _details = details;
                                });
                              },
                              child: const Text('Reload details'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'View active orders',
                    onPressed: () => openServerTab(context, 1),
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Back to dashboard',
                    onPressed: () => openServerTab(context, 0),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _startAnother,
                    child: const Text('Start another order'),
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
