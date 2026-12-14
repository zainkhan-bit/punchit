import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/widgets/connection_banner.dart';
import 'package:punchit_app/widgets/signed_in_staff_card.dart';

import 'sizes_helper.dart';

Future<Staff> staff(PosRepository repo, String code, String pin) async =>
    (await repo.login(code, pin))!;

void main() {
  group('Signed-in staff', () {
    test('two phones see each other; sign out removes the device', () async {
      final db = FakeFirebaseFirestore();
      final phoneA = FirestorePosRepository(db, allowDemoData: true, sampleOrders: false);
      final phoneB = FirestorePosRepository(db, allowDemoData: true, sampleOrders: false);
      addTearDown(phoneA.dispose);
      addTearDown(phoneB.dispose);
      await phoneA.start();
      await phoneB.start();

      await phoneA.reportSignedIn(await staff(phoneA, 'S101', '1234'));
      await phoneB.reportSignedIn(await staff(phoneB, 'M201', '1234'));
      await pumpEventQueue();

      final seenByA = await phoneA.getSignedInStaff();
      expect({for (final s in seenByA) s.employeeCode}, {'S101', 'M201'});
      expect(seenByA.firstWhere((s) => s.employeeCode == 'S101').session, phoneA.sessionId);

      await phoneB.reportSignedOut();
      await pumpEventQueue();
      expect([for (final s in await phoneA.getSignedInStaff()) s.employeeCode], ['S101']);
    });

    test('a device that stops reporting drops off after the timeout', () async {
      var now = DateTime(2026, 12, 14, 20);
      final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false, clock: () => now);
      await repo.reportSignedIn(await staff(repo, 'S101', '1234'));
      expect(await repo.getSignedInStaff(), hasLength(1));
      now = now.add(SignedInSession.timeout + const Duration(seconds: 1));
      expect(await repo.getSignedInStaff(), isEmpty);
    });

    test('presence heartbeats do not rewrite the orders workspace', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestorePosRepository(db, allowDemoData: true, sampleOrders: false);
      addTearDown(repo.dispose);
      await repo.start();
      final before = (await db.doc('punchit/state').get()).data()!['json'];
      await repo.reportSignedIn(await staff(repo, 'S101', '1234'));
      expect((await db.doc('punchit/state').get()).data()!['json'], before);
    });

    testWidgets('managers see the list with the role and this device', (tester) async {
      final repo = MockPosRepository(latency: Duration.zero, sampleOrders: false);
      // Built directly: the repository's own login waits on a timer that widget tests do not run.
      await repo.reportSignedIn(
          const Staff(id: 5, employeeCode: 'M201', name: 'Ayesha', role: StaffRoles.manager));
      await tester.pumpWidget(Provider<PosRepository>.value(
        value: repo,
        child: const MaterialApp(home: Scaffold(body: SignedInStaffCard())),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Signed in now'), findsOneWidget);
      expect(find.textContaining('(this device)'), findsOneWidget);
      expect(find.textContaining('Manager · M201'), findsOneWidget);
      expect(find.text('active now'), findsOneWidget);

      await repo.reportSignedOut();
      await tester.pumpAndSettle();
      expect(find.text('Nobody is signed in.'), findsOneWidget);
    });
  });

  group('Network banner', () {
    testWidgets('shows offline and stuck messages at the top, hides when fine', (tester) async {
      final issue = ValueNotifier(SyncIssue.none);
      await tester.pumpWidget(MaterialApp(
        home: ConnectionBanner(issue: issue, child: const Scaffold(body: Text('screen'))),
      ));
      expect(find.byKey(const ValueKey('connection-banner')), findsNothing);

      issue.value = SyncIssue.offline;
      await tester.pump();
      expect(find.textContaining('No internet connection'), findsOneWidget);
      expect(find.text('screen'), findsOneWidget);

      issue.value = SyncIssue.stuck;
      await tester.pump();
      expect(find.textContaining('Order is stuck sending'), findsOneWidget);

      issue.value = SyncIssue.none;
      await tester.pump();
      expect(find.byKey(const ValueKey('connection-banner')), findsNothing);
    });

    test('local repository never reports a network problem', () {
      expect(MockPosRepository(latency: Duration.zero).syncIssue.value, SyncIssue.none);
    });

    test('Firestore repository is fine after a normal write', () async {
      final repo = FirestorePosRepository(FakeFirebaseFirestore(), allowDemoData: true, sampleOrders: false);
      addTearDown(repo.dispose);
      await repo.start();
      final item = (await repo.getMenuItems()).firstWhere((i) => i.name == 'Fries');
      await repo.placeOrder(
          type: OrderType.takeaway, serverId: 1, items: [CartItem(item: item, size: item.defaultSize, modifiers: [])]);
      expect(repo.syncIssue.value, SyncIssue.none);
    });
  });
}
