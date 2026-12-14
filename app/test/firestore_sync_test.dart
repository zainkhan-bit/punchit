import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/main.dart';
import 'package:punchit_app/models/models.dart';

import 'sizes_helper.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeFirebaseFirestore db;
  late FirestorePosRepository server;
  late FirestorePosRepository kitchen;

  setUp(() async {
    db = FakeFirebaseFirestore();
    server = FirestorePosRepository(db, allowDemoData: true);
    kitchen = FirestorePosRepository(db, allowDemoData: true);
    await server.start();
    await kitchen.start();
  });

  tearDown(() async {
    await server.dispose();
    await kitchen.dispose();
  });

  Future<CartItem> fries(FirestorePosRepository repo) async {
    final item = (await repo.getMenuItems()).firstWhere((i) => i.name == 'Fries');
    return CartItem(item: item, size: item.defaultSize, modifiers: []);
  }

  test('Pehli dafa demo data Firestore mein chala jata hai', () async {
    final doc = await db.doc('punchit/state').get();
    expect(doc.data()?['json'], isA<String>());
    expect(await kitchen.login('S101', '1234'), isNotNull);
    expect(server.syncsAcrossDevices, isTrue);
  });

  test('Maujood data par demo data dobara nahi likha jata', () async {
    final id = await server.placeOrder(
      type: OrderType.takeaway,
      serverId: 1,
      customerName: 'Usman',
      items: [await fries(server)],
    );
    final before = (await db.doc('punchit/state').get()).data()?['json'];

    final phone = FirestorePosRepository(db, allowDemoData: true);
    addTearDown(phone.dispose);
    await phone.start();

    expect((await db.doc('punchit/state').get()).data()?['json'], before);
    expect((await phone.getOrders()).any((o) => o.id == id), isTrue);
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

    await kitchen.updateKitchenStatus(id, 1, KitchenStatus.ready, actorId: 4); // K101
    await settle();
    final seen = (await server.getOrders()).firstWhere((o) => o.id == id);
    expect(seen.kitchenStatus, KitchenStatus.ready);

    await kitchen.updateKitchenStatus(id, 1, KitchenStatus.served, actorId: 4);
    await settle();
    final saved = (await server.getOrders()).firstWhere((o) => o.id == id);
    expect(saved.tickets.single.toJson()['completed_by_id'], 4);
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

  test('Default startup rejects missing workspace without seeding it', () async {
    const path = 'tenants/test/state/unprovisioned';
    final repository = FirestorePosRepository(db, path: path);
    addTearDown(repository.dispose);

    await expectLater(repository.start(), throwsStateError);
    expect((await db.doc(path).get()).exists, isFalse);
  });

  test('Default startup rejects malformed workspace without replacing it', () async {
    const path = 'tenants/test/state/malformed';
    final document = db.doc(path);
    await document.set({'json': '{"staff":[]}'});
    final repository = FirestorePosRepository(db, path: path);
    addTearDown(repository.dispose);

    await expectLater(repository.start(), throwsStateError);
    expect((await document.get()).data()?['json'], '{"staff":[]}');
  });

  test('Live mode rejects demo reset and does not recreate deleted data', () async {
    final document = db.doc('punchit/state');
    final before = (await document.get()).data()?['json'];
    final repository = FirestorePosRepository(db);
    addTearDown(repository.dispose);
    await repository.start();
    final item = await fries(repository);

    await expectLater(repository.resetDemoData(), throwsStateError);
    expect((await document.get()).data()?['json'], before);
    await document.delete();
    await settle();

    await expectLater(
      repository.placeOrder(
        type: OrderType.takeaway,
        serverId: 1,
        items: [item],
      ),
      throwsA(isA<Object>()),
    );
    expect((await document.get()).exists, isFalse);
  });

  test('Linux debug startup opens the offline demo workspace', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({});

    final repository = await openRepository();
    expect(repository.syncsAcrossDevices, isFalse);
    expect(await repository.getCategories(), isNotEmpty);
  });

  for (final brightness in Brightness.values) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Startup retry fits ${brightness.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var attempts = 0;
        final retry = Completer<PosRepository>();

        await tester.pumpWidget(WorkspaceStartup(open: () async {
          attempts++;
          if (attempts == 1) throw StateError('Internal initialization detail');
          return retry.future;
        }));
        await tester.pumpAndSettle();

        expect(find.text('Workspace unavailable'), findsOneWidget);
        // Tests run in debug mode, where the raw error is shown; release keeps only the generic message.
        expect(find.textContaining('Internal initialization detail'), kDebugMode ? findsOneWidget : findsNothing);
        expect(find.text('Sign in'), findsNothing);
        final retryButton = find.widgetWithText(FilledButton, 'Try again');
        expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(48));
        await tester.tap(retryButton);
        await tester.pump();
        expect(attempts, 2);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Try again'), findsNothing);

        retry.complete(server);
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Sign in'),
          150,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byWidgetPredicate(
              (widget) => widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sign in').hitTestable(), findsOneWidget);
        expect(find.text('Workspace unavailable'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
