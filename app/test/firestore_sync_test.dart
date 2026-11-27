import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/models/models.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeFirebaseFirestore db;
  late FirestorePosRepository server;
  late FirestorePosRepository kitchen;

  setUp(() async {
    db = FakeFirebaseFirestore();
    server = FirestorePosRepository(db);
    kitchen = FirestorePosRepository(db);
    await server.start();
    await kitchen.start();
  });

  tearDown(() async {
    await server.dispose();
    await kitchen.dispose();
  });

  Future<CartItem> fries(FirestorePosRepository repo) async {
    final item = (await repo.getMenuItems()).firstWhere((i) => i.name == 'Fries');
    return CartItem(item: item, modifiers: []);
  }

  test('Pehli dafa demo data Firestore mein chala jata hai', () async {
    final doc = await db.doc('punchit/state').get();
    expect(doc.data()?['json'], isA<String>());
    expect(await kitchen.login('S101', '1234'), isNotNull);
    expect(server.syncsAcrossDevices, isTrue);
  });

  test('Ek phone ka order doosre phone par khud aa jata hai', () async {
    var kitchenUpdates = 0;
    kitchen.changes.addListener(() => kitchenUpdates++);

    final id = await server.placeOrder(
      type: OrderType.takeaway,
      serverId: 1,
      customerName: 'Usman',
      items: [await fries(server)],
    );
    await settle();

    final order = (await kitchen.getOrders()).firstWhere((o) => o.id == id);
    expect(order.customerName, 'Usman');
    expect(kitchenUpdates, greaterThan(0));

    await kitchen.updateKitchenStatus(id, KitchenStatus.ready);
    await settle();
    final seen = (await server.getOrders()).firstWhere((o) => o.id == id);
    expect(seen.kitchenStatus, KitchenStatus.ready);
  });

  test('Do phone ek hi table par order nahi laga sakte', () async {
    final hall = (await server.getHalls()).first;
    final table = (await server.getTables(hall.id))
        .firstWhere((t) => t.status == TableStatus.free);

    await server.placeOrder(
      type: OrderType.dineIn,
      tableId: table.id,
      serverId: 1,
      items: [await fries(server)],
    );

    await expectLater(
      kitchen.placeOrder(
        type: OrderType.dineIn,
        tableId: table.id,
        serverId: 2,
        items: [await fries(kitchen)],
      ),
      throwsA(predicate((e) => e.toString().contains('already occupied'))),
    );
  });

  test('Ghalat kaam par Firestore mein kuch nahi likha jata', () async {
    final before = (await db.doc('punchit/state').get()).data()?['json'];
    final cash = (await server.getPaymentMethods()).first;
    final order = (await server.getOrders(activeOnly: true)).first;

    await expectLater(
      server.payOrder(orderId: order.id, method: cash, amountReceived: 1),
      throwsA(isA<Exception>()),
    );
    expect((await db.doc('punchit/state').get()).data()?['json'], before);
  });

  test('Order IDs dono phones par aage barhte hain, takrate nahi', () async {
    final a = await server.placeOrder(
      type: OrderType.takeaway,
      serverId: 1,
      items: [await fries(server)],
    );
    final b = await kitchen.placeOrder(
      type: OrderType.takeaway,
      serverId: 2,
      items: [await fries(kitchen)],
    );
    expect(b, a + 1);
  });

  test('Reset demo data sab phones par lagta hai', () async {
    final id = await server.placeOrder(
      type: OrderType.takeaway,
      serverId: 1,
      items: [await fries(server)],
    );
    await settle();
    expect((await kitchen.getOrders()).any((o) => o.id == id), isTrue);

    await server.resetDemoData();
    await settle();
    expect((await kitchen.getOrders()).any((o) => o.id == id), isFalse);
  });
}
