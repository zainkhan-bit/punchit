import 'package:flutter/material.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:provider/provider.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/admin/admin_home_screen.dart';
import 'package:punchit_app/screens/admin/super_admin_screen.dart';
import 'package:punchit_app/screens/kitchen/kitchen_queue_screen.dart';

import 'server_flow_test.dart' show login, phone;

const _server = ['Dashboard Overview', 'POS Order Punching', 'Tables & Floor Layout', 'Active & Paid Orders'];
const _kitchen = 'Kitchen Display Queue';

Future<void> openDrawer(WidgetTester t, String employee) async {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
  await login(t, employee);
  t.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
  await t.pumpAndSettle();
}

void main() {
  group('Drawer', () {
    testWidgets('Server ke drawer mein Kitchen queue nahi', (t) async {
      await openDrawer(t, 'S101');
      for (final label in _server) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text(_kitchen), findsNothing);
      expect(find.text('MANAGEMENT'), findsNothing);
    });

    testWidgets('Kitchen ke drawer mein sirf Kitchen queue', (t) async {
      await openDrawer(t, 'K101');
      expect(find.text(_kitchen), findsOneWidget);
      for (final label in _server) {
        expect(find.text(label), findsNothing, reason: label);
      }
      expect(find.text('MANAGEMENT'), findsNothing);
    });

    testWidgets('Manager aur Owner ko sab kuch', (t) async {
      for (final id in ['M201', 'O301']) {
        await openDrawer(t, id);
        for (final label in [..._server, _kitchen, 'MANAGEMENT']) {
          expect(find.text(label), findsOneWidget, reason: '$id $label');
        }
      }
    });
  });

  group('Kitchen screen', () {
    testWidgets('Server ko kisi aur raste se queue mile to bhi buttons nahi', (t) async {
      late bool sawTicket, sawAction;
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<PosRepository>.value(value: MockPosRepository(latency: Duration.zero)),
          ChangeNotifierProvider(create: (_) => OrderProvider()
            ..login(const Staff(id: 1, employeeCode: 'S101', name: 'Ali', role: StaffRoles.server))),
        ],
        child: const MaterialApp(home: KitchenQueueScreen()),
      ));
      await t.pumpAndSettle();
      sawTicket = find.textContaining('#999 / ').evaluate().isNotEmpty;
      sawAction = find.text('Mark ready').evaluate().isNotEmpty;
      await t.pumpWidget(const SizedBox());
      expect(sawTicket, isTrue);
      expect(sawAction, isFalse);
    });

    testWidgets('Kitchen aur Manager ko buttons milte hain', (t) async {
      for (final staff in const [
        Staff(id: 4, employeeCode: 'K101', name: 'Bilal', role: StaffRoles.kitchen),
        Staff(id: 5, employeeCode: 'M201', name: 'Zain', role: StaffRoles.manager),
      ]) {
        t.view.physicalSize = const Size(390 * 3, 844 * 3);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        await t.pumpWidget(MultiProvider(
          providers: [
            Provider<PosRepository>.value(value: MockPosRepository(latency: Duration.zero)),
            ChangeNotifierProvider(create: (_) => OrderProvider()..login(staff)),
          ],
          child: const MaterialApp(home: KitchenQueueScreen()),
        ));
        await t.pumpAndSettle();
        expect(find.text('Mark ready'), findsOneWidget, reason: staff.role);
        await t.pumpWidget(const SizedBox());
      }
    });
  });

  group('Repository', () {
    const message = 'Sirf kitchen ya manager order ka status badal sakta hai';

    for (final (name, make) in <(String, Future<PosRepository> Function())>[
      ('Mock', () async => MockPosRepository(latency: Duration.zero)),
      ('Firestore', () async {
        final repo = FirestorePosRepository(FakeFirebaseFirestore(), allowDemoData: true);
        await repo.start();
        return repo;
      }),
    ]) {
      test('$name: server ka status change reject, kitchen aur manager allow', () async {
        final repo = await make();
        await expectLater(
          repo.updateKitchenStatus(999, KitchenStatus.ready, actorId: 1), // S101
          throwsA(isA<PosRuleException>().having((e) => e.message, 'message', message)),
        );
        expect((await repo.getOrders()).firstWhere((o) => o.id == 999).kitchenStatus,
            KitchenStatus.preparing);

        await repo.updateKitchenStatus(999, KitchenStatus.ready, actorId: 4); // K101
        await repo.updateKitchenStatus(999, KitchenStatus.served, actorId: 5); // M201
        expect((await repo.getOrders()).firstWhere((o) => o.id == 999).kitchenStatus,
            KitchenStatus.served);
      });
    }

    test('Inactive kitchen staff bhi status nahi badal sakta', () async {
      final repo = MockPosRepository(latency: Duration.zero);
      await repo.saveStaff(const Staff(
          id: 4, employeeCode: 'K101', name: 'Bilal', role: StaffRoles.kitchen, isActive: false));
      await expectLater(
        repo.updateKitchenStatus(999, KitchenStatus.ready, actorId: 4),
        throwsA(isA<PosRuleException>()),
      );
    });
  });

  group('Super Admin', () {
    const superAdmin = Staff(id: 77, employeeCode: 'SA01', name: 'Platform', role: StaffRoles.superAdmin);
    const owner = Staff(id: 6, employeeCode: 'O301', name: 'Owner', role: StaffRoles.owner);

    Future<void> open(WidgetTester t, Staff staff, Widget screen) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<PosRepository>.value(value: MockPosRepository(latency: Duration.zero)),
          ChangeNotifierProvider(create: (_) => OrderProvider()..login(staff)),
        ],
        child: MaterialApp(home: screen),
      ));
      await t.pumpAndSettle();
    }

    Future<bool> hasPlatformLinks(WidgetTester t, Staff staff) async {
      await open(t, staff, const AdminHomeScreen());
      final scrollable = find.byType(Scrollable).first;
      await t.scrollUntilVisible(find.text('Restaurant settings'), 200, scrollable: scrollable);
      await t.drag(scrollable, const Offset(0, -600));
      await t.pumpAndSettle();
      final card = find.text('Super Admin & SaaS Dashboard').evaluate().isNotEmpty;
      t.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await t.pumpAndSettle();
      final drawer = find.text('Super Admin Portal').evaluate().isNotEmpty;
      expect(card, drawer, reason: 'card and drawer should agree');
      await t.pumpWidget(const SizedBox());
      return card;
    }

    testWidgets('Owner ko Super Admin nahi dikhta, super_admin ko dikhta hai', (t) async {
      expect(await hasPlatformLinks(t, owner), isFalse);
      expect(await hasPlatformLinks(t, superAdmin), isTrue);
    });

    testWidgets('Owner SuperAdminScreen direct khole to access nahi', (t) async {
      await open(t, owner, const SuperAdminScreen());
      expect(find.text('This dashboard requires Super Admin access.'), findsOneWidget);
    });
  });
}
