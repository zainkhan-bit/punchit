import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/core/monthly_report.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';

import 'sizes_helper.dart';

Matcher rule(String message) =>
    throwsA(isA<PosRuleException>().having((e) => e.message, 'message', message));

// Demo staff ids: 1 S101 server, 4 K101 kitchen, 5 M201 manager, 6 O301 owner.
const server = 1, kitchen = 4, manager = 5;

Future<CartItem> fries(PosRepository repo) async {
  final item = (await repo.getMenuItems()).firstWhere((i) => i.name == 'Fries');
  return CartItem(item: item, size: item.defaultSize, modifiers: []);
}

/// Runs [body] on the local repository and on a Firestore one, both without sample orders.
void bothRepos(String name, Future<void> Function(PosRepository repo) body) {
  test('$name (mock)', () async {
    await body(MockPosRepository(latency: Duration.zero, sampleOrders: false));
  });
  test('$name (Firestore)', () async {
    final repo = FirestorePosRepository(FakeFirebaseFirestore(), allowDemoData: true, sampleOrders: false);
    addTearDown(repo.dispose);
    await repo.start();
    await body(repo);
  });
}

void main() {
  group('No dummy orders', () {
    bothRepos('the app starts with menu, tables and staff but no orders', (repo) async {
      expect(await repo.getOrders(), isEmpty);
      final tables = [
        for (final hall in await repo.getHalls()) ...await repo.getTables(hall.id),
      ];
      expect(tables, isNotEmpty);
      expect(tables.every((t) => t.status == TableStatus.free), isTrue);
      expect(await repo.getMenuItems(), isNotEmpty);
      expect(await repo.login('S101', '1234'), isNotNull);
    });

    test('Reset demo data keeps the workspace empty of orders', () async {
      final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
      await repo.placeOrder(
          type: OrderType.takeaway, serverId: server, items: [await fries(repo)]);
      await repo.resetDemoData();
      expect(await repo.getOrders(), isEmpty);
    });
  });

  group('Table order', () {
    bothRepos('manager arranges tables and servers see that order', (repo) async {
      final before = await repo.getTables(1);
      final reversed = [for (final t in before.reversed) t.id];
      await repo.reorderTables(1, reversed, actorId: manager);
      expect([for (final t in await repo.getTables(1)) t.id], reversed);

      // Editing a table keeps its place.
      final first = (await repo.getTables(1)).first;
      await repo.saveTable(DiningTable(
          id: first.id, hallId: 1, tableNumber: first.tableNumber, capacity: 10));
      expect((await repo.getTables(1)).first.id, first.id);
    });

    bothRepos('only a manager or owner can arrange tables', (repo) async {
      final ids = [for (final t in await repo.getTables(1)) t.id];
      await expectLater(repo.reorderTables(1, ids, actorId: server),
          rule('Only a manager or owner can arrange tables'));
      await expectLater(repo.reorderTables(1, ids.skip(1).toList(), actorId: manager),
          rule('The table list is out of date. Refresh the screen.'));
    });
  });

  group('Waiting for a table', () {
    bothRepos('a dine-in order goes to the kitchen and gets a table later', (repo) async {
      final id = await repo.placeOrder(
          type: OrderType.dineIn, serverId: server, items: [await fries(repo)]);
      var order = (await repo.getOrders()).firstWhere((o) => o.id == id);
      expect(order.awaitsTable, isTrue);
      expect(order.tickets.single.status, KitchenStatus.pending);
      expect(order.label, 'Dine-in · Table waiting');

      final cash = (await repo.getPaymentMethods()).first;
      await expectLater(
          repo.payOrder(orderId: id, method: cash, amountReceived: 5000),
          rule('Assign a table first'));

      final tables = await repo.getTables(1);
      await expectLater(repo.assignTable(id, tables.first.id, actorId: kitchen),
          rule('Only a server, manager or owner can assign a table'));

      await repo.assignTable(id, tables.first.id, actorId: server);
      order = (await repo.getOrders()).firstWhere((o) => o.id == id);
      expect(order.awaitsTable, isFalse);
      expect(order.table?.id, tables.first.id);
      expect((await repo.getTables(1)).firstWhere((t) => t.id == tables.first.id).status,
          TableStatus.occupied);

      await repo.payOrder(orderId: id, method: cash, amountReceived: 5000);
      expect((await repo.getTables(1)).firstWhere((t) => t.id == tables.first.id).status,
          TableStatus.free);
    });

    bothRepos('a taken table cannot be assigned', (repo) async {
      final table = (await repo.getTables(1)).first;
      await repo.placeOrder(
          type: OrderType.dineIn, tableId: table.id, serverId: server, items: [await fries(repo)]);
      final waiting = await repo.placeOrder(
          type: OrderType.dineIn, serverId: server, items: [await fries(repo)]);
      await expectLater(repo.assignTable(waiting, table.id, actorId: server),
          rule('Table ${table.tableNumber} is not free'));
    });
  });

  group('Order lock', () {
    late FakeFirebaseFirestore db;
    late DateTime now;
    late FirestorePosRepository phoneA;
    late FirestorePosRepository phoneB;

    setUp(() async {
      db = FakeFirebaseFirestore();
      now = DateTime(2026, 12, 14, 12);
      phoneA = FirestorePosRepository(db, allowDemoData: true, sampleOrders: false, clock: () => now);
      phoneB = FirestorePosRepository(db, allowDemoData: true, sampleOrders: false, clock: () => now);
      await phoneA.start();
      await phoneB.start();
    });

    tearDown(() async {
      await phoneA.dispose();
      await phoneB.dispose();
    });

    Future<int> takeaway() async => phoneA.placeOrder(
        type: OrderType.takeaway, serverId: server, items: [await fries(phoneA)]);

    test('an order open on one phone is read-only on the other', () async {
      final id = await takeaway();
      await phoneA.lockOrder(id, staffId: server);

      await expectLater(phoneB.lockOrder(id, staffId: 2),
          rule('Order #$id is open on another device (Ali)'));
      await expectLater(phoneB.addItems(id, [await fries(phoneB)], actorId: 2),
          rule('Order #$id is open on another device (Ali)'));
      final cash = (await phoneB.getPaymentMethods()).first;
      await expectLater(phoneB.payOrder(orderId: id, method: cash, amountReceived: 5000),
          rule('Order #$id is open on another device (Ali)'));

      // The kitchen keeps working on a locked order.
      await phoneB.updateKitchenStatus(id, 1, KitchenStatus.preparing, actorId: kitchen);

      // The phone that holds it can still change it.
      await phoneA.addItems(id, [await fries(phoneA)], actorId: server);
    });

    test('closing the order lets the other phone open it', () async {
      final id = await takeaway();
      await phoneA.lockOrder(id, staffId: server);
      await phoneA.releaseOrder(id);
      final lock = await phoneB.lockOrder(id, staffId: 2);
      expect(lock.session, phoneB.sessionId);
    });

    test('a lock without heartbeat expires', () async {
      final id = await takeaway();
      await phoneA.lockOrder(id, staffId: server);
      now = now.add(MockPosRepository.lockDuration + const Duration(seconds: 1));
      await phoneB.lockOrder(id, staffId: 2);
      await expectLater(phoneA.addItems(id, [await fries(phoneA)], actorId: server),
          rule('Order #$id is open on another device (Hamza)'));
    });

    test('a manager can force unlock, a server cannot', () async {
      final id = await takeaway();
      await phoneA.lockOrder(id, staffId: server);
      await expectLater(phoneB.forceUnlockOrder(id, actorId: 2),
          rule('Only a manager or owner can unlock'));
      await phoneB.forceUnlockOrder(id, actorId: manager);
      await phoneB.lockOrder(id, staffId: manager);
    });

    test('paying releases the lock', () async {
      final id = await takeaway();
      await phoneA.lockOrder(id, staffId: server);
      final cash = (await phoneA.getPaymentMethods()).first;
      await phoneA.payOrder(orderId: id, method: cash, amountReceived: 5000);
      final order = (await phoneA.getOrders()).firstWhere((o) => o.id == id);
      expect(order.lock, isNull);
    });
  });

  group('Monthly report', () {
    test('counts only paid orders of the month; voids and cancels stay out of sales', () async {
      final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
      final cash = (await repo.getPaymentMethods()).first;
      final paid = await repo.placeOrder(
          type: OrderType.takeaway, serverId: server, items: [await fries(repo), await fries(repo)]);
      final line = (await repo.getOrders()).first.items.last.lineId;
      await repo.voidItem(paid, line, approverId: manager, reason: 'Galat item');
      await repo.payOrder(orderId: paid, method: cash, amountReceived: 5000);
      final cancelled = await repo.placeOrder(
          type: OrderType.takeaway, serverId: server, items: [await fries(repo)]);
      await repo.cancelOrder(cancelled, approverId: manager, reason: 'Customer chala gaya');

      final orders = await repo.getOrders();
      final now = DateTime.now();
      final report = MonthlyReport.build(orders, year: now.year, month: now.month);
      final order = orders.firstWhere((o) => o.id == paid);

      expect(report.paid.map((o) => o.id), [paid]);
      expect(report.sales, order.total);
      expect(report.averageBill, order.total);
      expect(report.voidedQuantity, 1);
      expect(report.voidedAmount, 350);
      expect(report.cancelled.map((o) => o.id), [cancelled]);
      expect(report.topItems().single.quantity, 1);
      expect(report.byServer.single.name, 'Ali');
      expect(report.byMethod.single.name, cash.name);
      expect(report.salesByDay.values.single, order.total);

      final lastMonth = DateTime(now.year, now.month - 1);
      final empty = MonthlyReport.build(orders, year: lastMonth.year, month: lastMonth.month);
      expect(empty.isEmpty, isTrue);
      expect(empty.sales, 0);
    });
  });
}
