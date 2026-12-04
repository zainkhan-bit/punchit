import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/local_store.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';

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
}
