import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/core/bill_calculator.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/main.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/widgets/ui_kit.dart';

import 'sizes_helper.dart';

Widget phone(PosRepository repo) => MultiProvider(
      key: UniqueKey(),
      providers: [
        Provider<PosRepository>.value(value: repo),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
      ],
      child: const PunchItApp(),
    );

Future<void> tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    // Lazy lists only build what is on screen.
    // Pass the finder itself: `.first` of a finder with no match throws before any scrolling.
    await t.scrollUntilVisible(f, 200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first);
  }
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Future<void> quickAdd(WidgetTester t, String name) async {
  if (find.text(name).evaluate().isEmpty) {
    await t.enterText(find.widgetWithText(TextField, 'Search menu'), name);
    await t.pumpAndSettle();
  }
  await tap(
    t,
    find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(Row)).last,
      matching: find.byTooltip('Add'),
    ),
  );
  await chooseSizeIfAsked(t);
}

/// Products with sizes open their options; pick the size older tests mean and add it.
Future<void> chooseSizeIfAsked(WidgetTester t, {String? size}) async {
  if (find.byKey(const ValueKey('size-picker')).evaluate().isEmpty) return;
  final pills = find.descendant(of: find.byKey(const ValueKey('size-picker')), matching: find.byType(Pill));
  final count = pills.evaluate().length;
  final pick = size != null
      ? find.descendant(of: find.byKey(const ValueKey('size-picker')), matching: find.textContaining(size))
      : pills.at(count == 3 ? 1 : 0);
  await tap(t, pick.first);
  await tap(t, find.textContaining('to order ·'));
}

Future<void> ticketAction(WidgetTester t, int id, String action) async {
  final card = find.ancestor(
    of: find.textContaining('#$id / '),
    matching: find.byType(InfoCard),
  );
  await tap(t, find.descendant(of: card, matching: find.text(action)));
}

Future<void> tapText(WidgetTester t, String s) => tap(t, find.text(s));

Future<void> login(WidgetTester t, String id) async {
  await t.enterText(find.byType(TextFormField).at(0), id);
  await t.enterText(find.byType(TextFormField).at(1), '1234');
  await tapText(t, 'Sign in');
}

void main() {
  late FakeFirebaseFirestore db;
  late FirestorePosRepository server;

  setUp(() async {
    db = FakeFirebaseFirestore();
    server = FirestorePosRepository(db, allowDemoData: true);
    await server.start();
  });

  tearDown(() => server.dispose());

  testWidgets('Server dine-in: order se receipt tak, table free', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    await t.pumpWidget(phone(server));
    await login(t, 'S101');
    expect(find.text('Hello, Ali'), findsOneWidget);

    await tapText(t, 'New dine-in order');
    await tapText(t, 'T01 · Available');
    await tapText(t, 'Continue to menu');

    // Pizza: required crust + 2 toppings + comment.
    await tapText(t, 'Chicken Tikka Pizza');
    await tapText(t, 'Medium · Rs 1,450');
    await tapText(t, 'Stuffed Crust +Rs 300');
    await tapText(t, 'Olives +Rs 100');
    await tapText(t, 'Mushroom +Rs 150');
    await t.enterText(
        find.widgetWithText(TextField, 'Kitchen note'), 'Less spicy please');
    await tapText(t, 'Add 1 to order · Rs 2,000');

    // Simple item via quick add.
    await quickAdd(t, 'Fries');
    await tap(t, find.textContaining('View order'));

    // Review: qty +/- and Cash vs Card totals from BillCalculator.
    await tap(t, find.byTooltip('Increase quantity').last); // Fries -> 2
    await tap(t, find.byTooltip('Increase quantity').first); // Pizza -> 2
    await tap(t, find.byTooltip('Decrease quantity').first); // Pizza -> 1
    expect(find.text('1 × Chicken Tikka Pizza (Medium)'), findsOneWidget);
    expect(find.text('2 × Fries (Regular)'), findsOneWidget);
    const subtotal = 2000.0 + 2 * 350;
    expect(find.text(rs(subtotal)), findsWidgets);
    final settings = (await t.runAsync(server.getSettings))!;
    final methods = (await t.runAsync(server.getPaymentMethods))!;
    for (final m in methods) {
      final bill = BillCalculator.calculate(
        subtotal: subtotal,
        method: m,
        settings: settings,
        isDineIn: true,
      );
      expect(find.text(rs(bill.total)), findsOneWidget, reason: m.name);
    }

    await tapText(t, 'Send to kitchen');
    expect(find.text('Sent to kitchen'), findsWidgets);
    final order = (await t.runAsync(() => server.getOrders(activeOnly: true)))!
        .firstWhere(
            (o) => o.table?.tableNumber == 1 && o.hall?.name == 'Main Hall');
    expect(order.items.map((i) => '${i.quantity} ${i.item.name} ${i.note}'),
        ['1 Chicken Tikka Pizza Less spicy please', '2 Fries ']);
    expect((await t.runAsync(() => server.getTables(1)))!.first.status,
        TableStatus.occupied);

    // Kitchen phone on the same Firestore.
    final kitchen = FirestorePosRepository(db, allowDemoData: true);
    await t.runAsync(kitchen.start);
    addTearDown(kitchen.dispose);
    await t.pumpWidget(phone(kitchen));
    await login(t, 'K101');
    await ticketAction(t, order.id, 'Start preparing');
    await ticketAction(t, order.id, 'Mark ready');
    await tapText(t, 'Ready');
    await ticketAction(t, order.id, 'Mark served');
    expect(find.textContaining('#${order.id} / '), findsNothing);

    // Back on the server phone: collect cash payment.
    await t.pumpWidget(phone(server));
    await login(t, 'S101');
    await tap(t, find.textContaining('#${order.id}'));
    await tapText(t, 'Collect payment');
    final cashBill = BillCalculator.calculate(
      subtotal: subtotal,
      method: methods.firstWhere((m) => m.name == 'Cash'),
      settings: settings,
      isDineIn: true,
    );
    final cashField = find.byKey(const ValueKey('cash-received'));
    await t.enterText(cashField, (cashBill.total - 1).toStringAsFixed(0));
    await t.pumpAndSettle();
    expect(find.text('Cash still due: Rs 1'), findsOneWidget);
    final pay = find.widgetWithText(FilledButton, 'Confirm cash payment');
    expect(t.widget<FilledButton>(pay).onPressed, isNull);

    await t.enterText(cashField, '5000');
    await t.pumpAndSettle();
    expect(find.text(rs(5000 - cashBill.total)), findsOneWidget);
    await tap(t, pay);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text(rs(cashBill.total)), findsWidgets);
    expect(find.text(rs(5000 - cashBill.total)), findsOneWidget);

    final paid = (await t.runAsync(server.getOrders))!
        .firstWhere((o) => o.id == order.id);
    expect(paid.status, OrderStatus.paid);
    expect(paid.total, cashBill.total);
    expect((await t.runAsync(() => server.getTables(1)))!.first.status,
        TableStatus.free);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Server takeaway: customer naam ke saath order aur card payment',
      (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    await t.pumpWidget(phone(server));
    await login(t, 'S101');
    await tapText(t, 'Takeaway');
    await quickAdd(t, 'Fries');
    await quickAdd(t, 'Soft Drink');
    await tap(t, find.textContaining('View order'));
    await t.enterText(
        find.widgetWithText(TextField, 'Customer name (optional)'), 'Sana');
    await tapText(t, 'Send to kitchen');
    final order = (await t.runAsync(() => server.getOrders(activeOnly: true)))!
        .firstWhere((o) => o.customerName == 'Sana');
    expect(order.isDineIn, isFalse);
    expect(order.label, 'Takeaway · Sana');

    final kitchen = FirestorePosRepository(db, allowDemoData: true);
    await t.runAsync(kitchen.start);
    addTearDown(kitchen.dispose);
    await t.pumpWidget(phone(kitchen));
    await login(t, 'K101');
    await ticketAction(t, order.id, 'Start preparing');
    await ticketAction(t, order.id, 'Mark ready');
    await tapText(t, 'Ready');
    await ticketAction(t, order.id, 'Handed over');

    await t.pumpWidget(phone(server));
    await login(t, 'S101');
    await tap(t, find.textContaining('#${order.id}'));
    await tapText(t, 'Collect payment');
    await tapText(t, 'Card');
    final pay = find.widgetWithText(FilledButton, 'Record Card payment');
    expect(t.widget<FilledButton>(pay).onPressed, isNull);
    await t.enterText(
        find.widgetWithText(TextField, 'Card reference'), 'TXN-77');
    await t.pumpAndSettle();
    await tap(t, pay);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.textContaining('Takeaway · Sana'), findsWidgets);

    final settings = (await t.runAsync(server.getSettings))!;
    final card = (await t.runAsync(server.getPaymentMethods))!
        .firstWhere((m) => m.name == 'Card');
    final paid = (await t.runAsync(server.getOrders))!
        .firstWhere((o) => o.id == order.id);
    expect(paid.status, OrderStatus.paid);
    expect(paid.paymentReference, 'TXN-77');
    expect(
        paid.total,
        BillCalculator.calculate(
          subtotal: 350 + 150,
          method: card,
          settings: settings,
          isDineIn: false,
        ).total);
    await t.pumpWidget(const SizedBox());
  });

  group('Worst case', () {
    Future<void> narrowPhone(WidgetTester t) async {
      t.view.physicalSize = const Size(320 * 3, 640 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
    }

    testWidgets(
        '60+ char naam, qty 99 aur 10 lakh+ bill: menu se receipt tak overflow nahi',
        (t) async {
      await narrowPhone(t);
      const longName =
          'Super Deluxe Family Size Chicken Tikka Malai Boti Pizza Extra Large';
      expect(longName.length, greaterThan(60));
      await t.runAsync(() => server.saveMenuItem(const MenuItem(
            id: 0,
            categoryId: 2,
            name: longName,
            price: 12500,
          )));

      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      await t.enterText(
          find.widgetWithText(TextField, 'Search menu'), 'Super Deluxe');
      await t.pumpAndSettle();
      await tapText(t, longName);
      await t.scrollUntilVisible(
        find.byTooltip('Increase quantity'),
        200,
        scrollable: find
            .ancestor(
              of: find.text('Special instructions'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      for (var i = 1; i < 99; i++) {
        await t.tap(find.byTooltip('Increase quantity'));
      }
      await t.pump();
      expect(find.text('99'), findsOneWidget);
      await tap(t, find.textContaining('Add 99 to order'));
      await tap(t, find.textContaining('View order'));
      const subtotal = 99 * 12500.0;
      expect(find.text('99 × $longName'), findsOneWidget);
      expect(find.text('Rs 1,237,500'), findsWidgets);
      expect(t.takeException(), isNull);

      await tapText(t, 'Send to kitchen');
      final order =
          (await t.runAsync(() => server.getOrders(activeOnly: true)))!
              .firstWhere((o) => o.items.first.item.name == longName);
      expect(order.subtotal, subtotal);

      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      // The new order is below the tables on a small phone.
      await t.scrollUntilVisible(find.textContaining('#${order.id}'), 200,
          scrollable: find.byType(Scrollable).first);
      await tap(t, find.textContaining('#${order.id}'));
      await tapText(t, 'Collect payment');
      final cashField = find.byKey(const ValueKey('cash-received'));
      await t.scrollUntilVisible(cashField, 200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first);
      await t.enterText(cashField, '2000000');
      await t.pumpAndSettle();
      await tap(t, find.widgetWithText(FilledButton, 'Confirm cash payment'));
      expect(find.text('Payment successful'), findsOneWidget);
      expect(find.text('Rs 1,435,500'), findsWidgets); // 1,237,500 + 16% tax
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Khaali cart pe Send to kitchen band hai', (t) async {
      await narrowPhone(t);
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      await quickAdd(t, 'Fries');
      await tap(t, find.textContaining('View order'));
      await tap(t, find.byTooltip('Remove item'));
      expect(find.text('The cart is empty. Go back and add items.'),
          findsOneWidget);
      final send = find.widgetWithText(FilledButton, 'Send to kitchen');
      expect(t.widget<FilledButton>(send).onPressed, isNull);
      final error = await t.runAsync(() => server.placeOrder(
          type: OrderType.takeaway,
          serverId: 1,
          items: []).then<Object?>((_) => null, onError: (Object e) => e));
      expect('$error', contains('Add at least 1 item'));
      await t.pumpWidget(const SizedBox());
    });

    test('Cash total se kam ho to error, order unpaid rehta hai',
        () async {
      final fries =
          (await server.getMenuItems()).firstWhere((i) => i.name == 'Fries');
      final id = await server.placeOrder(
        type: OrderType.takeaway,
        serverId: 1,
        items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])],
      );
      final cash = (await server.getPaymentMethods())
          .firstWhere((m) => m.name == 'Cash');
      await expectLater(
        server.payOrder(orderId: id, method: cash, amountReceived: 350),
        throwsA(predicate(
            (e) => '$e'.contains('Amount received is less than the bill total'))),
      );
      final order = (await server.getOrders()).firstWhere((o) => o.id == id);
      expect(order.isActive, isTrue);
    });

    test('rs() bade amounts ko sahi format karta hai', () {
      expect(rs(1000000), 'Rs 1,000,000');
      expect(rs(1435500), 'Rs 1,435,500');
      expect(rs(999), 'Rs 999');
      expect(rs(0), 'Rs 0');
      expect(rs(-100), '-Rs 100');
      expect(rs(-1500), '-Rs 1,500');
      expect(rs(-0.4), 'Rs 0');
    });

    testWidgets(
        'Occupied table: dusre phone ne table le li to asal wajah dikhe',
        (t) async {
      await narrowPhone(t);
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'New dine-in order');
      expect(find.text('T02 · Occupied'), findsOneWidget);
      await tapText(t, 'T01 · Available');
      await tapText(t, 'Continue to menu');
      await quickAdd(t, 'Fries');
      await tap(t, find.textContaining('View order'));

      // Another phone takes table 1 first.
      final other = FirestorePosRepository(db, allowDemoData: true);
      await t.runAsync(other.start);
      addTearDown(other.dispose);
      final fries = (await t.runAsync(other.getMenuItems))!
          .firstWhere((i) => i.name == 'Fries');
      await t.runAsync(() => other.placeOrder(
            type: OrderType.dineIn,
            tableId: 1,
            serverId: 2,
            items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])],
          ));

      await tapText(t, 'Send to kitchen');
      expect(
          find.textContaining('Table 1 is already occupied'), findsOneWidget);
      expect(find.text('Review and retry'), findsNothing);
      final mine = (await t.runAsync(server.getOrders))!
          .where((o) => o.server.id == 1 && o.table?.id == 1 && o.isActive);
      expect(mine, isEmpty);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Payment: dusre phone ne Card band kiya to asal wajah dikhe',
        (t) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final fries = (await t.runAsync(server.getMenuItems))!
          .firstWhere((i) => i.name == 'Fries');
      final id = (await t.runAsync(() => server.placeOrder(
            type: OrderType.takeaway,
            serverId: 1,
            customerName: 'Card test',
            items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])],
          )))!;
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tap(t, find.textContaining('#$id'));
      await tapText(t, 'Collect payment');
      await tapText(t, 'Card');
      final ref = find.widgetWithText(TextField, 'Card reference');
      await t.scrollUntilVisible(ref, 200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first);
      await t.enterText(ref, 'TXN-1');
      await t.pumpAndSettle();

      // Manager turns Card off on another phone.
      final card = (await t.runAsync(server.getPaymentMethods))!
          .firstWhere((m) => m.name == 'Card');
      await t.runAsync(() => server.savePaymentMethod(PaymentMethod(
          id: card.id,
          name: card.name,
          taxPercent: card.taxPercent,
          isActive: false)));

      await tap(t, find.widgetWithText(FilledButton, 'Record Card payment'));
      expect(find.textContaining('Card is turned off'), findsOneWidget);
      final order =
          (await t.runAsync(server.getOrders))!.firstWhere((o) => o.id == id);
      expect(order.isActive, isTrue);
      await t.pumpWidget(const SizedBox());
    });

    test('Cart mein item ho aur Owner use OFF kar de to order na jaye', () async {
      final fries = (await server.getMenuItems()).firstWhere((i) => i.name == 'Fries');
      await server.saveMenuItem(MenuItem(
        id: fries.id, categoryId: fries.categoryId, name: fries.name,
        price: fries.price, isAvailable: false,
      ));
      await expectLater(
        server.placeOrder(
          type: OrderType.takeaway, serverId: 1,
          items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])], // stale copy, still "available"
        ),
        throwsA(isA<PosRuleException>().having(
          (e) => e.message, 'message', 'Fries is not available right now',
        )),
      );
    });

    testWidgets('1 item singular, 2 items plural', (t) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      await quickAdd(t, 'Mineral Water');
      expect(find.text('View order · 1 item · Rs 100'), findsOneWidget);
      await quickAdd(t, 'Mineral Water');
      expect(find.text('View order · 2 items · Rs 200'), findsOneWidget);
      await tap(t, find.textContaining('View order'));
      await tap(t, find.byTooltip('Decrease quantity'));
      await tapText(t, 'Send to kitchen');
      await tapText(t, 'Back to dashboard');
      expect(find.textContaining(RegExp(r'^1 item · ')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    test('Owner Cash tax 25% kare to workspace kharab na ho', () async {
      final cash = (await server.getPaymentMethods()).firstWhere((m) => m.name == 'Cash');
      await server.savePaymentMethod(PaymentMethod(
        id: cash.id, name: cash.name, taxPercent: 25,
      ));
      final fries = (await server.getMenuItems()).firstWhere((i) => i.name == 'Fries');
      final id = await server.placeOrder(
        type: OrderType.takeaway, serverId: 1,
        items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])],
      );
      final phone2 = FirestorePosRepository(db, allowDemoData: true);
      addTearDown(phone2.dispose);
      await phone2.start();
      expect((await phone2.getOrders()).any((o) => o.id == id), isTrue);
    });

    test('Price badli ho to order nayi price aur nayi topping price pe bane', () async {
      final menu = await server.getMenuItems();
      final pizza = menu.firstWhere((i) => i.name == 'Veggie Pizza');
      final crust = pizza.modifierGroups.firstWhere((g) => g.name == 'Crust').options.first;
      final cheese = pizza.modifierGroups
          .firstWhere((g) => g.name == 'Extra Toppings').options
          .firstWhere((o) => o.name == 'Extra Cheese');
      final staleLine = CartItem(item: pizza, size: pizza.defaultSize, modifiers: [crust, cheese], quantity: 2);
      expect(staleLine.lineTotal, 2 * (1250 + 200));

      // Owner changes prices on another phone.
      await server.saveMenuItem(pizza.copyWith(sizes: [
        for (final size in pizza.sizes) size.id == pizza.defaultSize!.id ? size.copyWith(price: 1300) : size,
      ]));
      final toppings = (await server.getModifierGroups()).firstWhere((g) => g.name == 'Extra Toppings');
      await server.saveModifierGroup(ModifierGroup(
        id: toppings.id, name: toppings.name, minSelect: toppings.minSelect,
        maxSelect: toppings.maxSelect,
        options: [
          for (final o in toppings.options)
            o.id == cheese.id ? ModifierOption(id: o.id, name: o.name, price: 250) : o,
        ],
      ));

      final id = await server.placeOrder(
        type: OrderType.takeaway, serverId: 1, items: [staleLine],
      );
      final order = (await server.getOrders()).firstWhere((o) => o.id == id);
      expect(order.subtotal, 2 * (1300 + 250));
    });

    testWidgets('Price badli ho to Review pe naya total dikhe', (t) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      await quickAdd(t, 'Fries');
      expect(find.text('View order · 1 item · Rs 350'), findsOneWidget);

      final fries = (await t.runAsync(server.getMenuItems))!.firstWhere((i) => i.name == 'Fries');
      await t.runAsync(() => server.saveMenuItem(fries.copyWith(sizes: [
        for (final size in fries.sizes) size.name == 'Regular' ? size.copyWith(price: 400) : size,
      ])));

      await tap(t, find.textContaining('View order'));
      expect(find.text('Rs 400'), findsWidgets);
      expect(find.text('Rs 350'), findsNothing);
      await t.pumpWidget(const SizedBox());
    });
  });
}
