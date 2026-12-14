import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/saas/saas_models.dart';
import 'package:punchit_app/saas/saas_service.dart';

import 'fakes.dart';

void main() {
  late FakeCloud cloud;
  setUp(() => cloud = FakeCloud());

  group('Owner sign-up', () {
    test('creates a pending restaurant with its own workspace and the owner as O001', () async {
      final owner = cloud.phone();
      final code = await registerRestaurant(owner);

      expect(code, matches(RegExp(r'^[A-Z0-9]{6}$')));
      final account = await owner.currentAccount();
      expect(account, isA<RestaurantOwner>().having((a) => a.tenantId, 'tenantId', code));

      final tenant = (await owner.getTenant(code))!;
      expect(tenant.name, 'Ali Grill');
      expect(tenant.ownerEmail, 'ali@grill.pk');
      expect(tenant.accessAt(cloud.now), TenantAccess.pending);
      expect(tenant.plan, Plan.trial);

      final repo = owner.openWorkspace(code);
      addTearDown(repo.dispose);
      await repo.start();
      expect((await repo.getSettings()).restaurantName, 'Ali Grill');
      final staff = await repo.getAllStaff();
      expect([for (final s in staff) s.employeeCode], ['O001']);
      expect(await repo.login('O001', '4321'), isNotNull);
      expect(await repo.login('O001', '1234'), isNull);
      expect(await repo.getMenuItems(), isNotEmpty);
      expect(await repo.getOrders(), isEmpty);
    });

    test('PINs are stored hashed, never as typed', () async {
      final code = await registerRestaurant(cloud.phone(), pin: '9876');
      final json = (await cloud.db.doc('tenants/$code/state/main').get()).data()!['json'] as String;
      expect(json.contains('"9876"'), isFalse);
      expect(json.contains(MockPosRepository.hashPin(1, '9876')), isTrue);
    });

    test('one restaurant per owner account', () async {
      final owner = cloud.phone();
      await registerRestaurant(owner);
      expect(
        () => owner.createRestaurant(
            restaurantName: 'Second', ownerName: 'Ali', phone: '0300 1234567', city: 'Lahore', ownerPin: '1111'),
        throwsA(isA<SaasException>()),
      );
    });

    test('rejects bad details before writing anything', () async {
      final owner = cloud.phone();
      await owner.signUpOwner('a@b.pk', 'secret1');
      Future<void> create({String name = 'Cafe', String phone = '0300 1234567', String pin = '1234'}) =>
          owner.createRestaurant(restaurantName: name, ownerName: 'A', phone: phone, city: 'Lahore', ownerPin: pin);
      await expectLater(create(name: ' '), throwsA(isA<SaasException>()));
      await expectLater(create(phone: 'abc'), throwsA(isA<SaasException>()));
      await expectLater(create(pin: '12'), throwsA(isA<SaasException>()));
      expect((await cloud.db.collection('tenants').get()).docs, isEmpty);
    });

    test('two restaurants never share data', () async {
      final a = await registerRestaurant(cloud.phone(), email: 'a@a.pk', name: 'Cafe A');
      final b = await registerRestaurant(cloud.phone(), email: 'b@b.pk', name: 'Cafe B');
      expect(a, isNot(b));
      final ja = (await cloud.db.doc('tenants/$a/state/main').get()).data()!['json'] as String;
      final jb = (await cloud.db.doc('tenants/$b/state/main').get()).data()!['json'] as String;
      expect(ja.contains('Cafe A') && !ja.contains('Cafe B'), isTrue);
      expect(jb.contains('Cafe B') && !jb.contains('Cafe A'), isTrue);
    });
  });

  group('Platform owner', () {
    late SaasService admin;
    late String code;

    setUp(() async {
      code = await registerRestaurant(cloud.phone());
      final auth = FakeAuth();
      admin = cloud.phone(auth);
      await admin.signUpOwner('zain@punchit.pk', 'secret1');
      await cloud.addPlatformAdmin(auth.uid!);
    });

    test('is recognised and sees every restaurant', () async {
      expect(await admin.currentAccount(), isA<PlatformAdmin>());
      final all = await admin.watchAllTenants().first;
      expect([for (final t in all) t.id], [code]);
    });

    test('approve starts a 14-day trial; extend adds from the end date', () async {
      await admin.approve(code);
      var t = (await admin.getTenant(code))!;
      expect(t.accessAt(cloud.now), TenantAccess.active);
      expect(t.accessUntil, cloud.now.add(Plan.trialLength));

      await admin.extendAccess(t, 30);
      t = (await admin.getTenant(code))!;
      expect(t.accessUntil, cloud.now.add(Plan.trialLength + const Duration(days: 30)));
      expect(t.daysLeftAt(cloud.now), 44);
    });

    test('access ends by itself on the end date', () async {
      await admin.approve(code);
      cloud.now = cloud.now.add(const Duration(days: 15));
      expect((await admin.getTenant(code))!.accessAt(cloud.now), TenantAccess.expired);
      await admin.extendAccess((await admin.getTenant(code))!, 30);
      final t = (await admin.getTenant(code))!;
      expect(t.accessAt(cloud.now), TenantAccess.active);
      expect(t.accessUntil, cloud.now.add(const Duration(days: 30)));
    });

    test('suspend shows the reason; reactivate restores access; history is kept', () async {
      await admin.approve(code);
      await admin.suspend(code, 'Payment overdue');
      var t = (await admin.getTenant(code))!;
      expect(t.accessAt(cloud.now), TenantAccess.suspended);
      expect(t.statusReason, 'Payment overdue');
      await admin.reactivate(code);
      t = (await admin.getTenant(code))!;
      expect(t.accessAt(cloud.now), TenantAccess.active);
      expect(t.statusReason, isEmpty);
      final history = [for (final e in await admin.watchEvents(code).first) e.action];
      expect(history, containsAll(['Signed up', 'Approved', 'Suspended', 'Reactivated']));
    });

    test('reject, plan change and private notes', () async {
      await admin.reject(code, 'Not a restaurant');
      expect((await admin.getTenant(code))!.accessAt(cloud.now), TenantAccess.rejected);
      await admin.setPlan(code, Plan.pro);
      expect((await admin.getTenant(code))!.plan, Plan.pro);
      await admin.setNotes(code, 'Paid by JazzCash');
      expect(await admin.watchNotes(code).first, 'Paid by JazzCash');
      // Notes live outside the restaurant's own document.
      expect((await cloud.db.doc('tenants/$code').get()).data()!.containsKey('notes'), isFalse);
    });
  });

  group('Staff devices', () {
    late SaasService owner;
    late String code;

    setUp(() async {
      owner = cloud.phone();
      code = await registerRestaurant(owner);
    });

    Future<void> approve() async {
      final auth = FakeAuth();
      final admin = cloud.phone(auth);
      await admin.signUpOwner('zain@punchit.pk', 'secret1');
      await cloud.addPlatformAdmin(auth.uid!);
      await admin.approve(code);
    }

    test('no link codes before approval', () async {
      expect(() => owner.createLinkCode(code), throwsA(isA<SaasException>()));
    });

    test('a device links with a one-time code and opens the restaurant', () async {
      await approve();
      final linkCode = await owner.createLinkCode(code);
      expect(linkCode, matches(RegExp(r'^\d{6}$')));

      final tablet = cloud.phone();
      await tablet.linkThisDevice(restaurantCode: code.toLowerCase(), linkCode: linkCode, deviceName: 'Counter tablet');
      expect(await tablet.currentAccount(), isA<LinkedStaffDevice>().having((a) => a.tenantId, 'tenantId', code));
      expect((await cloud.db.doc('tenants/$code/link_codes/$linkCode').get()).exists, isFalse);

      final devices = await owner.watchDevices(code).first;
      expect([for (final d in devices) d.name], ['Counter tablet']);

      final repo = tablet.openWorkspace(code);
      addTearDown(repo.dispose);
      await repo.start();
      expect(await repo.login('O001', '4321'), isNotNull);
    });

    test('removing a device sends it back to the welcome screen', () async {
      await approve();
      final tablet = cloud.phone();
      await tablet.linkThisDevice(
          restaurantCode: code, linkCode: await owner.createLinkCode(code), deviceName: 'Kitchen screen');
      final uid = (await owner.watchDevices(code).first).single.uid;
      await owner.removeDevice(code, uid);
      expect(await tablet.currentAccount(), isA<UnlinkedDevice>().having((a) => a.wasRemoved, 'wasRemoved', isTrue));
    });

    test('the plan limits how many devices can be linked', () async {
      await approve();
      for (var i = 0; i < Plan.trial.maxDevices; i++) {
        await cloud.phone().linkThisDevice(
            restaurantCode: code, linkCode: await owner.createLinkCode(code), deviceName: 'Tablet $i');
      }
      expect(() => owner.createLinkCode(code), throwsA(isA<SaasException>()));
    });

    test('wrong code formats are refused with a clear message', () async {
      final tablet = cloud.phone();
      await expectLater(
          tablet.linkThisDevice(restaurantCode: 'AB', linkCode: '123456', deviceName: 'T'), throwsA(isA<SaasException>()));
      await expectLater(
          tablet.linkThisDevice(restaurantCode: code, linkCode: '12', deviceName: 'T'), throwsA(isA<SaasException>()));
      await expectLater(
          tablet.linkThisDevice(restaurantCode: code, linkCode: '123456', deviceName: ' '), throwsA(isA<SaasException>()));
    });

    test('usage reaches the platform owner without opening the workspace', () async {
      await owner.reportUsage(code, TenantUsage(staff: 4, devices: 2, ordersThisMonth: 37, lastActiveAt: cloud.now));
      final t = (await owner.getTenant(code))!;
      expect(t.usage.staff, 4);
      expect(t.usage.devices, 2);
      expect(t.usage.ordersThisMonth, 37);
      expect(t.usage.lastActiveAt, cloud.now);
    });
  });
}
