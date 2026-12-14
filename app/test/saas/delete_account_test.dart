import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/saas/saas_models.dart';
import 'package:punchit_app/saas/saas_root.dart';
import 'package:punchit_app/saas/saas_service.dart';

import 'fakes.dart';

void main() {
  test('owner deletes the restaurant, its data, devices and the account', () async {
    final cloud = FakeCloud();
    final owner = cloud.phone();
    final code = await registerRestaurant(owner);
    final adminAuth = FakeAuth(cloud.accounts);
    final admin = cloud.phone(adminAuth);
    await admin.signUpOwner('zain@punchit.pk', 'secret1');
    await cloud.addPlatformAdmin(adminAuth.uid!);
    await admin.approve(code);
    final tablet = cloud.phone();
    await tablet.linkThisDevice(restaurantCode: code, linkCode: await owner.createLinkCode(code), deviceName: 'Tablet');

    await expectLater(owner.deleteRestaurantAndAccount(password: 'wrong'), throwsA(isA<SaasException>()));
    expect((await cloud.db.doc('tenants/$code').get()).exists, isTrue, reason: 'a wrong password deletes nothing');

    await owner.deleteRestaurantAndAccount(password: 'secret1');
    expect((await cloud.db.doc('tenants/$code').get()).exists, isFalse);
    expect((await cloud.db.doc('tenants/$code/state/main').get()).exists, isFalse);
    expect((await cloud.db.collection('tenants/$code/devices').get()).docs, isEmpty);
    expect((await cloud.db.collection('tenants/$code/events').get()).docs, isEmpty);
    expect(await owner.currentAccount(), isA<SignedOut>());
    expect(cloud.accounts.containsKey('ali@grill.pk'), isFalse);
    expect(await tablet.currentAccount(), isA<UnlinkedDevice>().having((a) => a.wasRemoved, 'wasRemoved', isTrue));
    // The same e-mail can register again from scratch.
    await registerRestaurant(cloud.phone());
  });

  test('an owner without a restaurant can delete the account', () async {
    final cloud = FakeCloud();
    final owner = cloud.phone();
    await owner.signUpOwner('new@cafe.pk', 'secret1');
    await owner.deleteRestaurantAndAccount(password: 'secret1');
    expect(cloud.accounts, isEmpty);
  });

  testWidgets('Delete restaurant from Subscription & devices', (t) async {
    t.view.physicalSize = const Size(430, 1400) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    final owner = cloud.phone();
    final code = await registerRestaurant(owner);
    final adminAuth = FakeAuth(cloud.accounts);
    final admin = cloud.phone(adminAuth);
    await admin.signUpOwner('zain@punchit.pk', 'secret1');
    await cloud.addPlatformAdmin(adminAuth.uid!);
    await admin.approve(code);

    await t.pumpWidget(SaasRoot(service: owner));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue as owner'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('subscription-card')));
    await t.pumpAndSettle();
    final del = find.byKey(const ValueKey('delete-restaurant'));
    await t.ensureVisible(del);
    await t.pumpAndSettle();
    await t.tap(del);
    await t.pumpAndSettle();

    final confirm = find.widgetWithText(FilledButton, 'Delete for good');
    expect(t.widget<FilledButton>(confirm).onPressed, isNull, reason: 'needs the code and password');
    await t.enterText(find.byKey(const ValueKey('delete-code')), code.toLowerCase());
    await t.enterText(find.byKey(const ValueKey('delete-password')), 'secret1');
    await t.pumpAndSettle();
    await t.tap(confirm);
    await t.pumpAndSettle();

    expect(find.text('Welcome to PunchIt'), findsOneWidget);
    expect((await cloud.db.doc('tenants/$code').get()).exists, isFalse);
  });

  test('Plan list still has the trial first', () => expect(Plan.all.first, Plan.trial));
}
