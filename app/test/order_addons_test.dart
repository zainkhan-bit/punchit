import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/local_store.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/admin/daily_report_screen.dart';
import 'package:punchit_app/screens/menu_screen.dart';
import 'package:punchit_app/widgets/ui_kit.dart';

import 'as_manager.dart';
import 'server_flow_test.dart' show login, phone, quickAdd, tap, tapText;

import 'sizes_helper.dart';

/// Demo workspace JSON in the format saved before KOT batches existed.
String oldFormatJson() {
  final json = jsonDecode(MockPosRepository(latency: Duration.zero).exportJson()) as Map<String, dynamic>;
  for (final o in json['orders'] as List) {
    o.remove('tickets');
    o.remove('cancelled');
    for (final line in o['items'] as List) {
      line
        ..remove('line_id')
        ..remove('batch')
        ..remove('voided');
    }
  }
  return jsonEncode(json);
}

/// Demo workspace where order 999 is already cancelled.
String cancelledJson() {
  final json = jsonDecode(MockPosRepository(latency: Duration.zero).exportJson()) as Map<String, dynamic>;
  (json['orders'] as List).firstWhere((o) => o['id'] == 999)['status'] = 'cancelled';
  return jsonEncode(json);
}

Matcher rule(String message) =>
    throwsA(isA<PosRuleException>().having((e) => e.message, 'message', message));

/// Runs [body] against the mock and a Firestore repository (both start from [json]).
void bothRepos(String name, Future<void> Function(PosRepository repo) body, {String? json}) {
  test('$name (mock)', () async {
    final store = json == null ? null : MemoryStore(json);
    await body(MockPosRepository(latency: Duration.zero, store: store));
  });
  test('$name (Firestore)', () async {
    final db = FakeFirebaseFirestore();
    if (json != null) await db.doc('punchit/state').set({'json': json});
    final repo = FirestorePosRepository(db, allowDemoData: true);
    addTearDown(repo.dispose);
    await repo.start();
    await body(repo);
  });
}

Future<PlacedOrder> orderOf(PosRepository repo, int id) async =>
    (await repo.getOrders()).firstWhere((o) => o.id == id);

Future<CartItem> line(PosRepository repo, String name, {int qty = 1}) async {
  final item = (await repo.getMenuItems()).firstWhere((i) => i.name == name);
  return CartItem(item: item, size: item.defaultSize, modifiers: [], quantity: qty);
}

void main() {
  group('KOT model', () {
    bothRepos('Purana data load hota hai: har order = KOT #1', (repo) async {
      final o = await orderOf(repo, 998);
      expect(o.tickets.map((t) => t.batch), [1]);
      expect(o.tickets.single.status, KitchenStatus.ready);
      expect(o.kitchenStatus, KitchenStatus.ready);
      expect(o.items.map((l) => l.lineId), [1, 2]);
      expect(o.items.every((l) => l.batch == 1 && l.voided == null), isTrue);
      expect((await orderOf(repo, 999)).kitchenStatus, KitchenStatus.preparing);
    }, json: oldFormatJson());

    bothRepos('placeOrder KOT #1 banata hai', (repo) async {
      final id = await repo.placeOrder(
        type: OrderType.takeaway,
        serverId: 1,
        items: [await line(repo, 'Fries', qty: 2), await line(repo, 'Soft Drink')],
      );
      final o = await orderOf(repo, id);
      expect(o.tickets.single.batch, 1);
      expect(o.tickets.single.status, KitchenStatus.pending);
      expect(o.tickets.single.addedByName, 'Ali');
      expect(o.items.map((l) => (l.lineId, l.batch)), [(1, 1), (2, 1)]);
    });

    test('Tickets aur lines save ho kar wapas aati hain', () async {
      final repo = MockPosRepository(latency: Duration.zero);
      final copy = MockPosRepository(latency: Duration.zero, store: MemoryStore(repo.exportJson()));
      final o = await orderOf(copy, 998);
      expect(o.tickets.single.status, KitchenStatus.ready);
      expect(o.tickets.single.addedById, 1);
      expect(o.items.map((l) => l.lineId), [1, 2]);
    });
  });

  group('Ticket status', () {
    bothRepos('Kitchen status ticket pe lagta hai', (repo) async {
      await repo.updateKitchenStatus(999, 1, KitchenStatus.ready, actorId: 4);
      final o = await orderOf(repo, 999);
      expect(o.tickets.single.status, KitchenStatus.ready);
      expect(o.kitchenStatus, KitchenStatus.ready);
      await expectLater(
        repo.updateKitchenStatus(999, 2, KitchenStatus.ready, actorId: 4),
        throwsA(isA<PosRuleException>().having((e) => e.message, 'message', 'KOT #2 not found')),
      );
      await expectLater(
        repo.updateKitchenStatus(999, 1, KitchenStatus.served, actorId: 1),
        throwsA(isA<PosRuleException>()),
      );
    });
  });

  group('Add-on', () {
    bothRepos('Naya KOT sirf naye items ka, bill mein sab', (repo) async {
      final before = (await orderOf(repo, 998)).subtotal;
      final batch = await repo.addItems(998, [await line(repo, 'Fries', qty: 2)], actorId: 1);
      expect(batch, 2);
      final o = await orderOf(repo, 998);
      expect(o.tickets.map((t) => (t.batch, t.status)),
          [(1, KitchenStatus.ready), (2, KitchenStatus.pending)]);
      expect(o.tickets.last.addedByName, 'Ali');
      expect(o.linesOf(2).map((l) => '${l.quantity} ${l.item.name} #${l.lineId}'), ['2 Fries #3']);
      expect(o.linesOf(1).length, 2);
      expect(o.subtotal, before + 700);
      expect(o.kitchenStatus, KitchenStatus.pending);
      expect(await repo.addItems(998, [await line(repo, 'Soft Drink')], actorId: 5), 3);
    });

    bothRepos('Kitchen add-on nahi bhej sakti', (repo) async {
      await expectLater(repo.addItems(998, [await line(repo, 'Fries')], actorId: 4),
          rule('Only a server, manager or owner can send add-ons'));
    });

    bothRepos('Paid order pe add-on reject', (repo) async {
      await expectLater(repo.addItems(996, [await line(repo, 'Fries')], actorId: 1),
          rule('Order #996 is already paid; add-ons are not allowed'));
    });

    bothRepos('Cancelled order pe add-on reject', (repo) async {
      await expectLater(repo.addItems(999, [await line(repo, 'Fries')], actorId: 1),
          rule('Order #999 has been cancelled'));
    }, json: cancelledJson());
  });

  group('Add-on UI', () {
    void tallPhone(WidgetTester t) {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
    }

    Finder card(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(InfoCard)).first;

    testWidgets('Server add-on bhejta hai, kitchen ko sirf naye items', (t) async {
      tallPhone(t);
      final db = FakeFirebaseFirestore();
      final server = FirestorePosRepository(db, allowDemoData: true);
      final kitchen = FirestorePosRepository(db, allowDemoData: true);
      await t.runAsync(server.start);
      await t.runAsync(kitchen.start);
      addTearDown(server.dispose);
      addTearDown(kitchen.dispose);

      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tap(t, find.textContaining('#998'));
      expect(find.text('Order #998'), findsOneWidget);
      await tapText(t, 'Add items');
      expect(find.text('Add-on · Order #998'), findsOneWidget);
      await quickAdd(t, 'Fries');
      await tap(t, find.textContaining('View order'));
      await tapText(t, 'Send add-on');
      expect(find.text('Add-on #2 sent to kitchen'), findsOneWidget);

      final order = (await t.runAsync(() => orderOf(server, 998)))!;
      expect(order.linesOf(2).single.item.name, 'Fries');
      expect(order.subtotal, 1450 + 2 * 150 + 350);

      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pumpWidget(phone(kitchen));
      await login(t, 'K101');
      final addOn = card('ADD-ON #2 · Table 2');
      expect(find.descendant(of: addOn, matching: find.text('1 × Fries (Regular)')), findsOneWidget);
      expect(find.descendant(of: addOn, matching: find.textContaining('Pizza')), findsNothing);
      expect(find.descendant(of: addOn, matching: find.textContaining('Ali')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Void', () {
    bothRepos('Server approver reject, manager qty 1 void kare to line split', (repo) async {
      final drink = (await orderOf(repo, 998)).items.firstWhere((l) => l.item.name == 'Soft Drink');
      expect(drink.quantity, 2);
      await expectLater(repo.voidItem(998, drink.lineId, approverId: 1, reason: 'Galti'),
          rule('Only a manager or owner can void'));
      await expectLater(repo.voidItem(998, drink.lineId, approverId: 5, reason: '  '),
          rule('Enter a reason for the void'));
      final before = (await orderOf(repo, 998)).subtotal;

      await repo.voidItem(998, drink.lineId, approverId: 5, reason: 'Customer ne mana kiya', quantity: 1);
      final o = await orderOf(repo, 998);
      final drinks = o.items.where((l) => l.item.name == 'Soft Drink').toList();
      expect(drinks.map((l) => (l.quantity, l.isVoided, l.batch)), [(1, false, 1), (1, true, 1)]);
      expect(drinks.last.voided!.approverName, 'Zain');
      expect(drinks.last.voided!.reason, 'Customer ne mana kiya');
      expect(drinks.last.lineId, 3);
      expect(o.subtotal, before - 150);
      expect(o.itemCount, 2);
      await expectLater(repo.voidItem(998, 3, approverId: 5, reason: 'x'), rule('This item is already voided'));
    });

    bothRepos('Poori qty default, owner bhi void kar sakta hai', (repo) async {
      final drink = (await orderOf(repo, 998)).items.firstWhere((l) => l.item.name == 'Soft Drink');
      await repo.voidItem(998, drink.lineId, approverId: 6, reason: 'Late');
      final o = await orderOf(repo, 998);
      expect(o.items.where((l) => l.item.name == 'Soft Drink').single.isVoided, isTrue);
      expect(o.subtotal, 1450);
    });

    bothRepos('Aakhri item void nahi hota', (repo) async {
      final burger = (await orderOf(repo, 999)).items.single;
      await expectLater(repo.voidItem(999, burger.lineId, approverId: 5, reason: 'x'),
          rule('The last item cannot be voided. Cancel the whole order instead.'));
      await repo.voidItem(999, burger.lineId, approverId: 5, reason: 'x', quantity: 1);
      final again = (await orderOf(repo, 999)).items.first;
      await expectLater(repo.voidItem(999, again.lineId, approverId: 5, reason: 'x'),
          rule('The last item cannot be voided. Cancel the whole order instead.'));
    });

    bothRepos('Paid order pe void reject', (repo) async {
      await expectLater(repo.voidItem(996, 1, approverId: 5, reason: 'x'),
          rule('Order #996 is already paid; items cannot be voided'));
    });

    bothRepos('Inactive manager void approve nahi kar sakta', (repo) async {
      final zain = (await repo.getAllStaff()).firstWhere((s) => s.employeeCode == 'M201');
      await repo.saveStaff(Staff(id: zain.id, employeeCode: 'M201', name: 'Zain', role: zain.role, isActive: false));
      expect(await repo.login('M201', '1234'), isNull);
      await expectLater(repo.voidItem(998, 1, approverId: zain.id, reason: 'x'),
          rule('Only a manager or owner can void'));
    });
  });

  group('Void UI', () {
    void tallPhone(WidgetTester t) {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
    }

    Future<void> fill(WidgetTester t, String label, String text) async {
      await t.enterText(find.widgetWithText(TextField, label), text);
      await t.pump();
    }

    Staff? loggedIn(WidgetTester t) =>
        Provider.of<OrderProvider>(t.element(find.byType(Scaffold).first), listen: false).loggedInStaff;

    testWidgets('Server ke phone pe manager PIN se void, login S101 hi rahe, kitchen pe VOID', (t) async {
      tallPhone(t);
      final repo = MockPosRepository(latency: Duration.zero);
      await t.pumpWidget(phone(repo));
      await login(t, 'S101');
      await tap(t, find.textContaining('#998'));
      expect(find.text('Rs 1,750'), findsOneWidget);
      await tap(t, find.text('Void').last); // Soft Drink x2

      // Server's own PIN is not enough.
      await fill(t, 'Manager/Owner ID', 'S102');
      await fill(t, 'PIN', '1234');
      await fill(t, 'Reason (required)', 'Customer ne cancel kiya');
      await tap(t, find.widgetWithText(FilledButton, 'Void'));
      expect(find.text('Only a manager or owner can void'), findsOneWidget);
      await fill(t, 'Manager/Owner ID', 'M201');
      await fill(t, 'PIN', '9999');
      await tap(t, find.widgetWithText(FilledButton, 'Void'));
      expect(find.text('Employee ID or PIN is incorrect.'), findsOneWidget);

      await fill(t, 'PIN', '1234');
      await tap(t, find.byTooltip('Less'));
      expect(find.text('1 of 2'), findsOneWidget);
      await tap(t, find.widgetWithText(FilledButton, 'Void'));
      expect(find.text('Soft Drink (Regular) voided.'), findsOneWidget);
      expect(find.text('Rs 1,600'), findsOneWidget);
      expect(find.textContaining('VOID · Customer ne cancel kiya · Zain'), findsOneWidget);
      expect(loggedIn(t)?.employeeCode, 'S101');

      await t.pumpWidget(phone(repo));
      await login(t, 'K101');
      await tapText(t, 'Ready');
      expect(find.text('VOID · 1 × Soft Drink (Regular)'), findsOneWidget);
      expect(find.text('1 × Soft Drink (Regular)'), findsOneWidget);
    });

    testWidgets('Receipt pe voided line nahi dikhti', (t) async {
      tallPhone(t);
      final repo = MockPosRepository(latency: Duration.zero);
      await t.runAsync(() => repo.voidItem(998, 2, approverId: 5, reason: 'Late'));
      await t.pumpWidget(phone(repo));
      await login(t, 'S101');
      await tap(t, find.textContaining('#998'));
      expect(find.text('2 × Soft Drink (Regular)'), findsOneWidget); // detail still shows it
      await tapText(t, 'Collect payment');
      await t.enterText(find.byKey(const ValueKey('cash-received')), '5000');
      await t.pumpAndSettle();
      await tap(t, find.widgetWithText(FilledButton, 'Confirm cash payment'));
      expect(find.text('Payment successful'), findsOneWidget);
      expect(find.text('1 × Chicken Tikka Pizza (Medium)'), findsOneWidget);
      expect(find.textContaining('Soft Drink'), findsNothing);
    });

    testWidgets('Manager khud login ho to sirf wajah poochi jaye', (t) async {
      tallPhone(t);
      final repo = MockPosRepository(latency: Duration.zero);
      await t.pumpWidget(phone(repo));
      await login(t, 'M201');
      await tapText(t, 'Take order');
      await tap(t, find.textContaining('#998'));
      await tap(t, find.text('Void').last);
      expect(find.widgetWithText(TextField, 'PIN'), findsNothing);
      await fill(t, 'Reason (required)', 'Late');
      await tap(t, find.widgetWithText(FilledButton, 'Void'));
      expect(find.textContaining('VOID · Late · Zain'), findsOneWidget);
      expect(find.text('Rs 1,450'), findsNWidgets(2)); // pizza line and subtotal
      expect(loggedIn(t)?.employeeCode, 'M201');
    });
  });

  group('Cancel', () {
    bothRepos('Server reject, owner se cancel: table free, kitchen dismiss', (repo) async {
      await expectLater(repo.cancelOrder(998, approverId: 1, reason: 'Customer chala gaya'),
          rule('Only a manager or owner can cancel'));
      await expectLater(repo.cancelOrder(998, approverId: 6, reason: ''), rule('Enter a reason for the cancellation'));

      await repo.cancelOrder(998, approverId: 6, reason: 'Customer chala gaya');
      final o = await orderOf(repo, 998);
      expect(o.status, OrderStatus.cancelled);
      expect(o.cancelled!.approverName, 'Owner');
      expect(o.cancelled!.reason, 'Customer chala gaya');
      expect(o.isActive, isFalse);
      expect((await repo.getTables(1)).firstWhere((t) => t.tableNumber == 2).status, TableStatus.free);
      expect((await repo.getOrders(activeOnly: true)).any((x) => x.id == 998), isFalse);

      await expectLater(repo.cancelOrder(998, approverId: 6, reason: 'x'), rule('Order #998 has been cancelled'));
      await expectLater(repo.updateKitchenStatus(998, 1, KitchenStatus.preparing, actorId: 4),
          rule('Order #998 is closed'));
      await repo.updateKitchenStatus(998, 1, KitchenStatus.served, actorId: 4); // Dismiss
    });

    bothRepos('Paid order cancel nahi hota', (repo) async {
      await expectLater(repo.cancelOrder(996, approverId: 6, reason: 'x'),
          rule('Order #996 is already paid and cannot be cancelled'));
    });
  });

  group('Cancel UI', () {
    testWidgets('Server ke phone pe owner PIN se cancel, kitchen pe CANCELLED aur Dismiss', (t) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final repo = MockPosRepository(latency: Duration.zero);
      await t.pumpWidget(phone(repo));
      await login(t, 'S102');
      await tap(t, find.textContaining('#999'));
      await tapText(t, 'Cancel order');
      await t.enterText(find.widgetWithText(TextField, 'Manager/Owner ID'), 'O301');
      await t.enterText(find.widgetWithText(TextField, 'PIN'), '1234');
      await t.enterText(find.widgetWithText(TextField, 'Reason (required)'), 'Customer chala gaya');
      await tap(t, find.widgetWithText(FilledButton, 'Cancel order'));
      expect(find.text('Order cancelled.'), findsOneWidget);
      expect(find.textContaining('Cancelled by Owner · Customer chala gaya'), findsOneWidget);
      expect(find.text('Collect payment'), findsNothing);

      await t.pumpWidget(phone(repo));
      await login(t, 'K101');
      expect(find.text('CANCELLED'), findsOneWidget);
      await tapText(t, 'Dismiss');
      expect(find.textContaining('#999 / '), findsNothing);
    });
  });

  group('Report', () {
    testWidgets('Daily report mein void aur cancel, sales mein cancelled nahi', (t) async {
      t.view.physicalSize = const Size(390 * 3, 1600 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final repo = MockPosRepository(latency: Duration.zero);
      await t.runAsync(() async {
        await repo.voidItem(998, 2, approverId: 5, reason: 'Late', quantity: 1);
        await repo.cancelOrder(999, approverId: 6, reason: 'Customer chala gaya');
        final cash = (await repo.getPaymentMethods()).first;
        await repo.payOrder(orderId: 998, method: cash, amountReceived: 5000);
      });
      final paid = (await t.runAsync(repo.getOrders))!.where((o) => o.isPaid);
      final sales = paid.fold(0.0, (sum, o) => sum + o.total);

      await t.pumpWidget(asManager(Provider<PosRepository>.value(
        value: repo,
        child: const MaterialApp(home: DailyReportScreen()),
      )));
      await t.pumpAndSettle();
      expect(find.text('${paid.length}'), findsOneWidget);
      expect(find.text(rs(sales)), findsWidgets);
      expect(find.text('Voided items · 1'), findsOneWidget);
      expect(find.text('Rs 150'), findsOneWidget);
      expect(find.text('Cancelled orders'), findsOneWidget);
      expect(find.text('1 × Soft Drink (Regular) · #998'), findsOneWidget);
      expect(find.text('Late · approved by Zain'), findsOneWidget);
      expect(find.text('Order #999 cancelled'), findsOneWidget);
      expect(find.text('Customer chala gaya · approved by Owner'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Live cart panel', () {
    void size(WidgetTester t, double width, double height) {
      t.view.physicalSize = Size(width * 3, height * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
    }

    Future<void> pizzaAndFries(WidgetTester t) async {
      await tapText(t, 'Takeaway');
      await tapText(t, 'Chicken Tikka Pizza');
      await tapText(t, 'Medium · Rs 1,450');
      await tapText(t, 'Stuffed Crust +Rs 300');
      await tapText(t, 'Olives +Rs 100');
      await t.enterText(find.widgetWithText(TextField, 'Kitchen note'), 'Less spicy');
      await tapText(t, 'Add 1 to order · Rs 1,850');
      await quickAdd(t, 'Fries');
    }

    testWidgets('Phone: band panel mein total, khol kar modifiers, qty, remove, edit', (t) async {
      size(t, 390, 844);
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await login(t, 'S101');
      await pizzaAndFries(t);

      expect(find.text('2 items · Rs 2,200'), findsOneWidget);
      expect(find.text('1 × Fries (Regular)'), findsNothing); // collapsed
      await tapText(t, 'Current order');
      expect(find.text('1 × Chicken Tikka Pizza (Medium)'), findsOneWidget);
      expect(find.text('Stuffed Crust (+Rs 300) · Olives (+Rs 100)'), findsOneWidget);
      expect(find.text('Less spicy'), findsOneWidget);
      expect(find.text('1 × Fries (Regular)'), findsOneWidget);

      await tap(t, find.byTooltip('Increase quantity').last);
      expect(find.text('2 × Fries (Regular)'), findsOneWidget);
      expect(find.text('3 items · Rs 2,550'), findsOneWidget);
      await tap(t, find.byTooltip('Remove item').last);
      expect(find.textContaining('× Fries (Regular)'), findsNothing);
      expect(find.text('1 item · Rs 1,850'), findsOneWidget);

      await tapText(t, '1 × Chicken Tikka Pizza (Medium)');
      expect(find.text('Edit item'), findsOneWidget);
      await tapText(t, 'Thin Crust');
      await tap(t, find.textContaining('Update ·'));
      expect(find.text('Thin Crust · Olives (+Rs 100)'), findsOneWidget);
      expect(find.text('1 item · Rs 1,550'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('320px pe lamba naam, qty 99: overflow nahi', (t) async {
      size(t, 320, 640);
      final repo = MockPosRepository(latency: Duration.zero);
      const longName = 'Super Deluxe Family Size Chicken Tikka Malai Boti Pizza Extra Large';
      await t.runAsync(() => repo.saveMenuItem(
          const MenuItem(id: 0, categoryId: 2, name: longName, price: 12500)));
      await t.pumpWidget(phone(repo));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      await quickAdd(t, longName);
      await tapText(t, 'Current order');
      for (var i = 1; i < 99; i++) {
        await t.tap(find.byTooltip('Increase quantity').first);
      }
      await t.pumpAndSettle();
      expect(find.text('99 × $longName'), findsOneWidget);
      expect(find.text('99 items · Rs 1,237,500'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Chaudi screen pe side panel', (t) async {
      size(t, 1000, 800);
      final repo = MockPosRepository(latency: Duration.zero);
      final menu = (await t.runAsync(repo.getMenuItems))!;
      final pizza = menu.firstWhere((i) => i.name == 'Chicken Tikka Pizza');
      final options = {for (final g in pizza.modifierGroups) for (final o in g.options) o.name: o};
      final session = OrderProvider()
        ..login(const Staff(id: 1, employeeCode: 'S101', name: 'Ali', role: StaffRoles.server))
        ..startOrder(OrderType.takeaway)
        ..addToCart(CartItem(
            item: pizza, size: pizza.defaultSize, modifiers: [options['Stuffed Crust']!, options['Olives']!], note: 'Less spicy'))
        ..addToCart(CartItem(item: menu.firstWhere((i) => i.name == 'Fries'), size: menu.firstWhere((i) => i.name == 'Fries').defaultSize, modifiers: []));
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<PosRepository>.value(value: repo),
          ChangeNotifierProvider.value(value: session),
        ],
        child: const MaterialApp(home: MenuScreen()),
      ));
      await t.pumpAndSettle();
      expect(find.text('Current order'), findsOneWidget);
      expect(find.text('Stuffed Crust (+Rs 300) · Olives (+Rs 100)'), findsOneWidget);
      expect(find.text('Less spicy'), findsOneWidget);
      expect(find.text('1 × Fries (Regular)'), findsOneWidget);
      expect(find.text('2 items · Rs 2,200'), findsOneWidget);
      await t.tap(find.byTooltip('Increase quantity').last);
      await t.pumpAndSettle();
      expect(find.text('2 × Fries (Regular)'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
