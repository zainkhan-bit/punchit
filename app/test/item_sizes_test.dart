import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/core/monthly_report.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/local_store.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/admin/product_form_screen.dart';
import 'package:provider/provider.dart';

import 'server_flow_test.dart' show login, phone, tap, tapText;

Future<MenuItem> item(PosRepository r, String name) async =>
    (await r.getMenuItems()).firstWhere((i) => i.name == name);

ItemSize size(MenuItem m, String name) => m.sizes.firstWhere((s) => s.name == name);

Matcher rule(String message) =>
    throwsA(isA<PosRuleException>().having((e) => e.message, 'message', message));

void main() {
  for (final kind in ['mock', 'Firestore']) {
    group('Sizes ($kind)', () {
      late PosRepository repo;
      setUp(() async {
        if (kind == 'mock') {
          repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
        } else {
          final r = FirestorePosRepository(FakeFirebaseFirestore(), allowDemoData: true, sampleOrders: false);
          await r.start();
          repo = r;
        }
      });

      test('sample menu: pizzas Small/Medium/Large, fries and drinks Regular/Large', () async {
        final pizza = await item(repo, 'Fajita Pizza');
        expect([for (final s in pizza.sizes) '${s.name} ${s.price.toInt()}'],
            ['Small 850', 'Medium 1450', 'Large 1950']);
        expect(pizza.startingPrice, 850);
        expect([for (final s in (await item(repo, 'Fries')).sizes) s.name], ['Regular', 'Large']);
        expect((await item(repo, 'Zinger Burger')).hasSizes, isFalse);
      });

      test('the order is priced by the chosen size, plus options', () async {
        final pizza = await item(repo, 'Fajita Pizza');
        final stuffed = pizza.modifierGroups.first.options.firstWhere((o) => o.name == 'Stuffed Crust');
        final fries = await item(repo, 'Fries');
        final id = await repo.placeOrder(type: OrderType.takeaway, serverId: 1, items: [
          CartItem(item: pizza, size: size(pizza, 'Large'), modifiers: [stuffed], quantity: 2),
          CartItem(item: fries, size: size(fries, 'Regular'), modifiers: []),
        ]);
        final order = (await repo.getOrders()).firstWhere((o) => o.id == id);
        expect(order.subtotal, 2 * (1950 + 300) + 350);
        expect([for (final l in order.items) l.title], ['Fajita Pizza (Large)', 'Fries (Regular)']);
      });

      test('a size must be chosen, exist and be available', () async {
        final pizza = await item(repo, 'Veggie Pizza');
        Future<int> order(ItemSize? s) => repo.placeOrder(
            type: OrderType.takeaway, serverId: 1, items: [CartItem(item: pizza, size: s, modifiers: [])]);
        await expectLater(order(null), rule('Select a size for Veggie Pizza'));
        await expectLater(order(const ItemSize(id: 9999, name: 'Huge', price: 1)),
            rule('Sizes for Veggie Pizza have changed. Add the item again.'));

        await repo.saveMenuItem(pizza.copyWith(sizes: [
          for (final s in pizza.sizes) s.name == 'Large' ? s.copyWith(isAvailable: false) : s,
        ]));
        await expectLater(order(size(pizza, 'Large')), rule('Veggie Pizza (Large) is not available right now'));
        expect(await order(size(pizza, 'Small')), isPositive);
      });

      test('a stale cart line takes the current size price', () async {
        final fries = await item(repo, 'Fries');
        final stale = CartItem(item: fries, size: size(fries, 'Large'), modifiers: []);
        await repo.saveMenuItem(fries.copyWith(sizes: [
          for (final s in fries.sizes) s.name == 'Large' ? s.copyWith(price: 600) : s,
        ]));
        final id = await repo.placeOrder(type: OrderType.takeaway, serverId: 1, items: [stale]);
        expect((await repo.getOrders()).firstWhere((o) => o.id == id).subtotal, 600);
      });

      test('saving a product with sizes: names, prices, ids and lowest price', () async {
        final cat = (await repo.getCategories()).first.id;
        MenuItem draft(List<ItemSize> sizes) =>
            MenuItem(id: 0, categoryId: cat, name: 'Loaded Fries', price: 0, sizes: sizes);
        await expectLater(repo.saveMenuItem(draft(const [ItemSize(id: 0, name: 'Regular', price: 400)])),
            rule('Add at least 2 sizes, or remove sizes and use one price'));
        await expectLater(
            repo.saveMenuItem(draft(const [
              ItemSize(id: 0, name: 'Regular', price: 400),
              ItemSize(id: 0, name: 'regular', price: 500),
            ])),
            rule('Size "regular" is listed twice'));
        await expectLater(
            repo.saveMenuItem(draft(const [
              ItemSize(id: 0, name: ' ', price: 400),
              ItemSize(id: 0, name: 'Large', price: 500),
            ])),
            rule('Enter a name for each size'));
        await expectLater(
            repo.saveMenuItem(draft(const [
              ItemSize(id: 0, name: 'Regular', price: -1),
              ItemSize(id: 0, name: 'Large', price: 500),
            ])),
            rule('Enter a valid price for Regular'));

        final saved = await repo.saveMenuItem(draft(const [
          ItemSize(id: 0, name: ' Large ', price: 650),
          ItemSize(id: 0, name: 'Regular', price: 450),
        ]));
        expect(saved.price, 450);
        expect([for (final s in saved.sizes) s.name], ['Large', 'Regular']);
        expect(saved.sizes.map((s) => s.id).toSet(), hasLength(2));
        expect(saved.sizes.every((s) => s.id > 0), isTrue);
        expect((await item(repo, 'Loaded Fries')).sizes, hasLength(2));

        // Turning sizes off goes back to one price.
        final single = await repo.saveMenuItem(saved.copyWith(sizes: const [], price: 500));
        expect(single.hasSizes, isFalse);
        expect(single.price, 500);
      });

      test('sizes survive voids and are kept in saved orders', () async {
        final drink = await item(repo, 'Soft Drink');
        final burger = await item(repo, 'Zinger Burger');
        final id = await repo.placeOrder(type: OrderType.takeaway, serverId: 1, items: [
          CartItem(item: drink, size: size(drink, '1.5 Litre'), modifiers: [], quantity: 3),
          CartItem(item: burger, modifiers: []),
        ]);
        var order = (await repo.getOrders()).firstWhere((o) => o.id == id);
        await repo.voidItem(id, order.items.first.lineId, quantity: 1, approverId: 5, reason: 'Spilled');
        order = (await repo.getOrders()).firstWhere((o) => o.id == id);
        final voided = order.items.firstWhere((l) => l.isVoided);
        expect(voided.title, 'Soft Drink (1.5 Litre)');
        expect(order.subtotal, 2 * 280 + 650);
      });
    });
  }

  test('restart keeps the size of every order line', () async {
    final store = MemoryStore();
    final a = MockPosRepository(store: store, latency: Duration.zero, sampleOrders: false);
    final pizza = await item(a, 'Chicken Tikka Pizza');
    final id = await a.placeOrder(
        type: OrderType.takeaway, serverId: 1, items: [CartItem(item: pizza, size: size(pizza, 'Small'), modifiers: [])]);
    final b = MockPosRepository(store: store, latency: Duration.zero, sampleOrders: false);
    final line = (await b.getOrders()).firstWhere((o) => o.id == id).items.single;
    expect(line.title, 'Chicken Tikka Pizza (Small)');
    expect(line.unitTotal, 850);
  });

  test('the cart joins the same product, size and options; another size is its own line', () {
    final fries = MenuItem(id: 5, categoryId: 2, name: 'Fries', price: 350, sizes: const [
      ItemSize(id: 1, name: 'Regular', price: 350),
      ItemSize(id: 2, name: 'Large', price: 550),
    ]);
    final cart = OrderProvider()..startOrder(OrderType.takeaway);
    addTearDown(cart.dispose);
    cart
      ..addToCart(CartItem(item: fries, size: fries.sizes[0], modifiers: []))
      ..addToCart(CartItem(item: fries, size: fries.sizes[0], modifiers: [], quantity: 2))
      ..addToCart(CartItem(item: fries, size: fries.sizes[1], modifiers: []));
    expect([for (final l in cart.cart) '${l.quantity} × ${l.title}'], ['3 × Fries (Regular)', '1 × Fries (Large)']);
  });

  test('monthly report counts each size separately', () async {
    final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
    final pizza = await item(repo, 'Veggie Pizza');
    final id = await repo.placeOrder(type: OrderType.takeaway, serverId: 1, items: [
      CartItem(item: pizza, size: size(pizza, 'Large'), modifiers: [], quantity: 2),
      CartItem(item: pizza, size: size(pizza, 'Small'), modifiers: []),
    ]);
    final cash = (await repo.getPaymentMethods()).first;
    await repo.payOrder(orderId: id, method: cash, amountReceived: 10000);
    final now = DateTime.now();
    final report = MonthlyReport.build(await repo.getOrders(), year: now.year, month: now.month);
    expect([for (final i in report.topItems()) '${i.name} ${i.quantity}'], ['Veggie Pizza (Large) 2', 'Veggie Pizza (Small) 1']);
  });

  testWidgets('Server must pick a size; the menu shows "from" and the cart shows the size', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
    await t.pumpWidget(phone(repo));
    await login(t, 'S101');
    await tapText(t, 'Takeaway');
    await t.enterText(find.widgetWithText(TextField, 'Search menu'), 'Fajita');
    await t.pumpAndSettle();
    expect(find.text('from ${rs(850)}'), findsOneWidget);
    expect(find.textContaining('Small / Medium / Large'), findsOneWidget);

    await tapText(t, 'Fajita Pizza');
    expect(find.byKey(const ValueKey('size-picker')), findsOneWidget);
    await tap(t, find.textContaining('to order ·'));
    expect(find.text('Select a size'), findsOneWidget);

    await tapText(t, 'Large · ${rs(1950)}');
    expect(find.text('Add 1 to order · ${rs(1950)}'), findsOneWidget);
    await tapText(t, 'Add 1 to order · ${rs(1950)}');
    await tap(t, find.textContaining('View order'));
    expect(find.text('1 × Fajita Pizza (Large)'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Manager sets sizes on a product in the product form', (t) async {
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
    final burger = (await t.runAsync(() => item(repo, 'Zinger Burger')))!;
    final orders = OrderProvider()
      ..login(const Staff(id: 5, employeeCode: 'M201', name: 'Manager', role: StaffRoles.manager));
    await t.pumpWidget(MultiProvider(
      providers: [
        Provider<PosRepository>.value(value: repo),
        ChangeNotifierProvider.value(value: orders),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute<bool>(builder: (_) => ProductFormScreen(existing: burger))),
              child: const Text('Open product'),
            ),
          ),
        ),
      ),
    ));
    await tapText(t, 'Open product');

    await tap(t, find.byKey(const ValueKey('has-sizes')));
    expect(find.text('Size 1'), findsOneWidget);
    await tapText(t, 'Small / Medium / Large');
    await t.enterText(find.byKey(const ValueKey('size-price-0')), '550');
    await t.enterText(find.byKey(const ValueKey('size-price-1')), '650');
    await t.enterText(find.byKey(const ValueKey('size-price-2')), '850');
    await tapText(t, 'Update Product');
    expect(find.text('Open product'), findsOneWidget, reason: 'the form closes after saving');

    final saved = (await t.runAsync(() => item(repo, 'Zinger Burger')))!;
    expect([for (final s in saved.sizes) '${s.name} ${s.price.toInt()}'], ['Small 550', 'Medium 650', 'Large 850']);
    expect(saved.price, 550);
    expect(saved.modifierGroups.map((g) => g.name), ['Add-ons'], reason: 'options stay');
  });
}
