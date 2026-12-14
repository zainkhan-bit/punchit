import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/saas/saas_models.dart';
import 'package:punchit_app/saas/saas_root.dart';

import 'fakes.dart';

/// Walks every SaaS screen on [cloud], calling [at] on each with a name.
Future<void> walkSaasScreens(WidgetTester t, Future<void> Function(String name) at) async {
  Future<void> reveal(Finder f) async {
    if (f.evaluate().isEmpty) {
      // Lazy lists build only what is on screen.
      await t.scrollUntilVisible(f, 150,
          scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    }
    await t.ensureVisible(f.first);
  }

  Future<void> tapText(String text) async {
    final f = find.text(text);
    await reveal(f);
    await t.pumpAndSettle();
    await t.tap(f.first, warnIfMissed: false);
    await t.pumpAndSettle();
  }

  Future<void> type(String key, String text) async {
    final f = find.byKey(ValueKey(key));
    await reveal(f);
    await t.enterText(f, text);
    await t.pumpAndSettle();
  }

  final cloud = FakeCloud();
  await t.pumpWidget(SaasRoot(key: UniqueKey(), service: cloud.phone()));
  await t.pumpAndSettle();
  // Let the logo image decode before the picture is taken.
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await t.pumpAndSettle();
  await at('17-saas-welcome');

  final owner = cloud.phone();
  await owner.signUpOwner('sara@tikka.pk', 'secret1');
  await t.pumpWidget(SaasRoot(key: UniqueKey(), service: owner));
  await t.pumpAndSettle();
  await type('r-name', 'Tikka House');
  await type('r-owner', 'Sara Khan');
  await type('r-phone', '0301 7654321');
  await type('r-city', 'Rawalpindi');
  await type('r-pin', '2468');
  final terms = find.byKey(const ValueKey('r-terms'));
  await reveal(terms);
  await t.pumpAndSettle();
  await t.tap(terms);
  await t.pumpAndSettle();
  await at('18-saas-register');
  await tapText('Submit for approval');
  await at('19-saas-waiting');
  final tikka = (await cloud.db.collection('tenants').get()).docs.single.id;

  final others = [
    await registerRestaurant(cloud.phone(), email: 'ali@grill.pk', name: 'Ali Grill'),
    await registerRestaurant(cloud.phone(), email: 'chai@point.pk', name: 'Chai Point'),
    await registerRestaurant(cloud.phone(), email: 'bbq@tonight.pk', name: 'BBQ Corner'),
  ];
  final adminAuth = FakeAuth();
  final admin = cloud.phone(adminAuth);
  await admin.signUpOwner('zain@punchit.pk', 'secret1');
  await cloud.addPlatformAdmin(adminAuth.uid!);
  await admin.approve(others[0]);
  await admin.setPlan(others[0], Plan.basic);
  await admin.extendAccess((await admin.getTenant(others[0]))!, 30);
  await admin.reportUsage(others[0], TenantUsage(staff: 9, devices: 3, ordersThisMonth: 412, lastActiveAt: cloud.now));
  await admin.approve(others[1]);
  await admin.suspend(others[1], 'Payment overdue');
  await admin.approve(others[2]);

  await t.pumpWidget(SaasRoot(key: UniqueKey(), service: admin));
  await t.pumpAndSettle();
  await at('20-platform-console');
  await tapText('Ali Grill');
  await at('21-platform-restaurant');

  await admin.approve(tikka);
  final ownerAgain = cloud.phone();
  await ownerAgain.signIn('sara@tikka.pk', 'secret1');
  await cloud.phone().linkThisDevice(
      restaurantCode: tikka, linkCode: await ownerAgain.createLinkCode(tikka), deviceName: 'Counter tablet');
  await t.pumpWidget(SaasRoot(key: UniqueKey(), service: ownerAgain));
  await t.pumpAndSettle();
  await at('23-saas-staff-login');
  await tapText('Continue as owner');
  await reveal(find.byKey(const ValueKey('subscription-card')));
  await t.tap(find.byKey(const ValueKey('subscription-card')));
  await t.pumpAndSettle();
  await tapText('Link a device');
  await at('22-saas-subscription');
}
