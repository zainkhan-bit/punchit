import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/local_store.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/widgets/ui_kit.dart';

import 'server_flow_test.dart' show login, phone, quickAdd, tap, tapText;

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
  return CartItem(item: item, modifiers: [], quantity: qty);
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
        throwsA(isA<PosRuleException>().having((e) => e.message, 'message', 'KOT #2 nahi mila')),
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
          rule('Sirf server, manager ya owner add-on bhej sakta hai'));
    });

    bothRepos('Paid order pe add-on reject', (repo) async {
      await expectLater(repo.addItems(996, [await line(repo, 'Fries')], actorId: 1),
          rule('Order #996 ki payment ho chuki hai, add-on nahi lag sakta'));
    });

    bothRepos('Cancelled order pe add-on reject', (repo) async {
      await expectLater(repo.addItems(999, [await line(repo, 'Fries')], actorId: 1),
          rule('Order #999 cancel ho chuka hai'));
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
      expect(find.descendant(of: addOn, matching: find.text('1 × Fries')), findsOneWidget);
      expect(find.descendant(of: addOn, matching: find.textContaining('Pizza')), findsNothing);
      expect(find.descendant(of: addOn, matching: find.textContaining('Ali')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });
}
