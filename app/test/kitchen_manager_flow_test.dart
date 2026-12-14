import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/core/bill_calculator.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/widgets/ui_kit.dart';

import 'server_flow_test.dart' show login, phone, quickAdd, tap, tapText, ticketAction;

import 'sizes_helper.dart';

// Writes reach the other phone through a Firestore snapshot.
Future<void> propagate() => Future<void>.delayed(const Duration(milliseconds: 50));

Matcher rule(String message) =>
    throwsA(isA<PosRuleException>().having((e) => e.message, 'message', message));

void main() {
  late FakeFirebaseFirestore db;
  late FirestorePosRepository server; // server phone
  late FirestorePosRepository owner; // owner / manager phone

  setUp(() async {
    db = FakeFirebaseFirestore();
    server = FirestorePosRepository(db, allowDemoData: true);
    owner = FirestorePosRepository(db, allowDemoData: true);
    await server.start();
    await owner.start();
  });

  tearDown(() async {
    await server.dispose();
    await owner.dispose();
  });

  Future<MenuItem> menuItem(PosRepository repo, String name) async =>
      (await repo.getMenuItems()).firstWhere((i) => i.name == name);

  Future<int> takeaway(PosRepository repo, String customer, [String item = 'Fries']) async =>
      repo.placeOrder(
        type: OrderType.takeaway,
        serverId: 1,
        customerName: customer,
        items: [await (() async { final m = await menuItem(repo, item); return CartItem(item: m, size: m.defaultSize, modifiers: []); })()],
      );

  void bigPhone(WidgetTester t) {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  // Lets fake Firestore snapshots reach the listening phone, then redraws.
  Future<void> sync(WidgetTester t) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
  }

  group('Kitchen', () {
    testWidgets('Naya order queue mein khud aata hai, pehle aaya pehle dikhta hai', (t) async {
      bigPhone(t);
      final kitchen = FirestorePosRepository(db, allowDemoData: true);
      await t.runAsync(kitchen.start);
      addTearDown(kitchen.dispose);
      await t.pumpWidget(phone(kitchen));
      await login(t, 'K101');

      final first = (await t.runAsync(() => takeaway(server, 'Pehla')))!;
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      final second = (await t.runAsync(() => takeaway(server, 'Doosra')))!;
      await sync(t);

      final a = find.textContaining('#$first / ');
      final b = find.textContaining('#$second / ');
      expect(a, findsOneWidget);
      expect(b, findsOneWidget);
      expect(t.getTopLeft(a).dy, lessThan(t.getTopLeft(b).dy));

      await ticketAction(t, first, 'Start preparing');
      await ticketAction(t, first, 'Mark ready');
      await tapText(t, 'Ready');
      await ticketAction(t, first, 'Handed over');
      final done = (await t.runAsync(server.getOrders))!.firstWhere((o) => o.id == first);
      expect(done.kitchenStatus, KitchenStatus.served);
      await t.pumpWidget(const SizedBox());
    });

    test('Paid order ka kitchen status nahi badalta', () async {
      final id = await takeaway(server, 'Paid');
      final cash = (await server.getPaymentMethods()).firstWhere((m) => m.name == 'Cash');
      await server.payOrder(orderId: id, method: cash, amountReceived: 1000);
      await propagate();
      await expectLater(
        owner.updateKitchenStatus(id, 1, KitchenStatus.ready, actorId: 6), // O301
        rule('Order #$id is closed'),
      );
    });
  });

  group('Menu', () {
    testWidgets('Item OFF/ON server ke menu mein foran', (t) async {
      bigPhone(t);
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      final fries = (await t.runAsync(() => menuItem(owner, 'Fries')))!;
      Finder friesCard() => find.ancestor(of: find.text('Fries'), matching: find.byType(InfoCard));

      await t.runAsync(() => owner.saveMenuItem(MenuItem(
            id: fries.id, categoryId: fries.categoryId, name: fries.name,
            price: fries.price, isAvailable: false)));
      await sync(t);
      expect(find.descendant(of: friesCard(), matching: find.text('Unavailable')), findsOneWidget);

      await t.runAsync(() => owner.saveMenuItem(MenuItem(
            id: fries.id, categoryId: fries.categoryId, name: fries.name, price: fries.price)));
      await sync(t);
      expect(find.descendant(of: friesCard(), matching: find.text('Unavailable')), findsNothing);
      await quickAdd(t, 'Fries');
      expect(find.textContaining('View order · 1 item'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Naya product + topping group server ko foran dikhe', (t) async {
      bigPhone(t);
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');

      await t.runAsync(() async {
        final dip = await owner.saveModifierGroup(const ModifierGroup(
          id: 0, name: 'Dip', minSelect: 1, maxSelect: 1,
          options: [ModifierOption(id: 0, name: 'Garlic Mayo', price: 50)],
        ));
        await owner.saveMenuItem(MenuItem(
          id: 0, categoryId: 2, name: 'Loaded Fries', price: 550, modifierGroups: [dip],
        ));
      });
      await sync(t);

      await t.enterText(find.widgetWithText(TextField, 'Search menu'), 'Loaded');
      await t.pumpAndSettle();
      await tapText(t, 'Loaded Fries');
      expect(find.text('Dip'), findsOneWidget);
      expect(find.text('Garlic Mayo +Rs 50'), findsOneWidget);
      await tapText(t, 'Add 1 to order · Rs 600');
      expect(find.textContaining('View order · 1 item · Rs 600'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    test('Category jis mein products hon delete nahi hoti', () async {
      final pizza = (await owner.getCategories()).firstWhere((c) => c.name == 'Pizza');
      await expectLater(
        owner.deleteCategory(pizza.id),
        rule('This category has 3 products. Delete or move them first.'),
      );
    });
  });

  group('Tax & payments', () {
    testWidgets('Card tax badle to Review aur Collect payment ka total badle', (t) async {
      bigPhone(t);
      final card = (await t.runAsync(owner.getPaymentMethods))!.firstWhere((m) => m.name == 'Card');
      await t.runAsync(() => owner.savePaymentMethod(
          PaymentMethod(id: card.id, name: card.name, taxPercent: 10)));
      await t.runAsync(propagate);
      final settings = (await t.runAsync(owner.getSettings))!;
      final newCard = BillCalculator.calculate(
        subtotal: 350,
        method: PaymentMethod(id: card.id, name: 'Card', taxPercent: 10),
        settings: settings,
        isDineIn: false,
      );
      expect(newCard.total, 385);

      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'Takeaway');
      await quickAdd(t, 'Fries');
      await tap(t, find.textContaining('View order'));
      expect(find.text('Card (tax 10% = Rs 35)'), findsOneWidget);
      expect(find.text(rs(newCard.total)), findsOneWidget);
      await tapText(t, 'Send to kitchen');
      await tapText(t, 'Back to dashboard');

      final id = (await t.runAsync(() => server.getOrders(activeOnly: true)))!
          .firstWhere((o) => o.items.any((i) => i.item.name == 'Fries'))
          .id;
      await tap(t, find.textContaining('#$id'));
      await tapText(t, 'Collect payment');
      await tapText(t, 'Card');
      expect(find.text(rs(newCard.total)), findsWidgets);
      expect(find.text('Tax · 10% (Card)'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    test('Aakhri active payment method band nahi hota', () async {
      final methods = await owner.getPaymentMethods();
      final card = methods.firstWhere((m) => m.name == 'Card');
      final cash = methods.firstWhere((m) => m.name == 'Cash');
      await owner.savePaymentMethod(
          PaymentMethod(id: card.id, name: card.name, taxPercent: card.taxPercent, isActive: false));
      await expectLater(
        owner.savePaymentMethod(
            PaymentMethod(id: cash.id, name: cash.name, taxPercent: cash.taxPercent, isActive: false)),
        rule('At least 1 payment method must be active'),
      );
      await expectLater(owner.deletePaymentMethod(cash.id),
          rule('At least 1 payment method must be active'));
    });
  });

  group('Staff', () {
    test('Naya staff PIN se login, inactive login nahi', () async {
      final saved = await owner.saveStaff(
        const Staff(id: 0, employeeCode: 's201', name: 'Sara', role: StaffRoles.server),
        newPin: '4321',
      );
      expect(saved.employeeCode, 'S201');
      await propagate();
      expect((await server.login('S201', '4321'))?.name, 'Sara');
      expect(await server.login('S201', '1234'), isNull);

      await owner.saveStaff(
        Staff(id: saved.id, employeeCode: 'S201', name: 'Sara', role: StaffRoles.server, isActive: false),
      );
      await propagate();
      expect(await server.login('S201', '4321'), isNull);
    });

    test('Aakhri active Manager/Owner inactive nahi hota', () async {
      final staff = await owner.getAllStaff();
      final manager = staff.firstWhere((s) => s.employeeCode == 'M201');
      final boss = staff.firstWhere((s) => s.employeeCode == 'O301');
      Staff off(Staff s) =>
          Staff(id: s.id, employeeCode: s.employeeCode, name: s.name, role: s.role, isActive: false);
      await owner.saveStaff(off(manager));
      await expectLater(owner.saveStaff(off(boss)),
          rule('At least 1 active manager or owner is required'));
      await expectLater(
        owner.saveStaff(Staff(
            id: boss.id, employeeCode: boss.employeeCode, name: boss.name, role: StaffRoles.server)),
        rule('At least 1 active manager or owner is required'),
      );
      expect(await server.login('O301', '1234'), isNotNull);
    });
  });

  group('Floor', () {
    testWidgets('Naya hall aur table server ke table picker mein', (t) async {
      bigPhone(t);
      await t.runAsync(() async {
        final hall = await owner.saveHall(const Hall(id: 0, name: 'Rooftop'));
        await owner.saveTable(DiningTable(id: 0, hallId: hall.id, tableNumber: 9, capacity: 6));
        await propagate();
      });
      await t.pumpWidget(phone(server));
      await login(t, 'S101');
      await tapText(t, 'New dine-in order');
      await tapText(t, 'Rooftop');
      await tapText(t, 'T09 · Available');
      await tapText(t, 'Continue to menu');
      expect(find.text('Dine-in · Table 9'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    test('Occupied table delete nahi hoti', () async {
      final table = (await owner.getTables(1)).firstWhere((x) => x.tableNumber == 2);
      expect(table.status, TableStatus.occupied);
      await expectLater(owner.deleteTable(table.id),
          rule('Table 2 has an open order and cannot be deleted'));
    });
  });

  group('Reports', () {
    testWidgets('Payment ke baad aaj ki sale aur Cash/Card breakdown', (t) async {
      bigPhone(t);
      await t.runAsync(() async {
        final methods = await server.getPaymentMethods();
        final cash = methods.firstWhere((m) => m.name == 'Cash');
        final card = methods.firstWhere((m) => m.name == 'Card');
        final a = await takeaway(server, 'Cash wala');
        final b = await takeaway(server, 'Card wala', 'Zinger Burger');
        await server.payOrder(orderId: a, method: cash, amountReceived: 1000);
        await server.payOrder(orderId: b, method: card, amountReceived: 5000, reference: 'T1');
        await propagate();
      });
      final paid = (await t.runAsync(owner.getOrders))!.where((o) {
        final closed = o.closedAt;
        return o.isPaid && closed != null && DateUtils.isSameDay(closed, DateTime.now());
      }).toList();
      double sum(Iterable<PlacedOrder> list) => list.fold(0.0, (s, o) => s + o.total);
      final cashOrders = paid.where((o) => o.paymentMethod?.name == 'Cash').toList();
      final cardOrders = paid.where((o) => o.paymentMethod?.name == 'Card').toList();
      expect(cardOrders, hasLength(1));

      await t.pumpWidget(phone(owner));
      await login(t, 'O301');
      await tapText(t, 'Reports');
      expect(find.text(rs(sum(paid))), findsWidgets);
      expect(find.text('${paid.length}'), findsWidgets);
      expect(find.text('Cash · ${cashOrders.length} order${cashOrders.length == 1 ? '' : 's'}'), findsOneWidget);
      expect(find.text(rs(sum(cashOrders))), findsWidgets);
      expect(find.text('Card · 1 order'), findsOneWidget);
      expect(find.text(rs(sum(cardOrders))), findsWidgets);
      await t.pumpWidget(const SizedBox());
    });
  });
}
