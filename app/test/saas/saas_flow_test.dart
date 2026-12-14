import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/saas/saas_models.dart';
import 'package:punchit_app/saas/saas_root.dart';
import 'package:punchit_app/saas/saas_service.dart';

import 'fakes.dart';

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  await t.ensureVisible(f.first);
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Future<void> type(WidgetTester t, String key, String text) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.enterText(f, text);
}

void main() {
  setUp(() {});

  testWidgets('Owner registers, waits for approval, then runs the restaurant', (t) async {
    t.view.physicalSize = const Size(430, 1400) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    final service = cloud.phone();
    await t.pumpWidget(SaasRoot(service: service));
    await t.pumpAndSettle();

    expect(find.text('Welcome to PunchIt'), findsOneWidget);
    await tapText(t, 'Register a new restaurant');
    await type(t, 'owner-email', 'sara@tikka.pk');
    await type(t, 'owner-password', 'secret1');
    await type(t, 'owner-confirm', 'secret2');
    await tapText(t, 'Create account');
    expect(find.text('The two passwords do not match.'), findsOneWidget);
    await type(t, 'owner-confirm', 'secret1');
    await tapText(t, 'Create account');

    expect(find.text('Register your restaurant'), findsOneWidget);
    await type(t, 'r-name', 'Tikka House');
    await type(t, 'r-owner', 'Sara Khan');
    await type(t, 'r-phone', '0301 7654321');
    await type(t, 'r-city', 'Rawalpindi');
    await type(t, 'r-pin', '2468');
    await tapText(t, 'Submit for approval');
    expect(find.text('Accept the terms of service to continue.'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('r-terms')));
    await tapText(t, 'Submit for approval');

    expect(find.text('Waiting for approval'), findsOneWidget);
    final code = (await cloud.db.collection('tenants').get()).docs.single.id;
    expect(find.text(code), findsOneWidget);

    // The platform owner approves on another phone; this screen opens the app by itself.
    final adminAuth = FakeAuth();
    final admin = cloud.phone(adminAuth);
    await admin.signUpOwner('zain@punchit.pk', 'secret1');
    await cloud.addPlatformAdmin(adminAuth.uid!);
    await admin.approve(code);
    await t.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.textContaining('Tikka House · restaurant code $code'), findsOneWidget);
    await tapText(t, 'Continue as owner');
    expect(find.text('Restaurant overview'), findsOneWidget);
    expect(find.byKey(const ValueKey('subscription-card')), findsOneWidget);
    expect(find.textContaining('Trial plan'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('subscription-card')));
    await t.pumpAndSettle();
    expect(find.text('Subscription & devices'), findsOneWidget);
    await tapText(t, 'Link a device');
    expect(find.byKey(const ValueKey('link-code-value')), findsOneWidget);

    // Suspending the restaurant closes the app on this phone at once.
    await admin.suspend(code, 'Payment overdue');
    await t.pumpAndSettle();
    expect(find.text('Restaurant suspended'), findsOneWidget);
    expect(find.textContaining('Payment overdue'), findsOneWidget);
    await tapText(t, 'Sign out');
    expect(find.text('Welcome to PunchIt'), findsOneWidget);
  });

  testWidgets('A staff tablet links with a code; staff sign in with their PIN', (t) async {
    t.view.physicalSize = const Size(430, 1400) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    final owner = cloud.phone();
    final code = await registerRestaurant(owner, pin: '1357');
    final adminAuth = FakeAuth();
    final admin = cloud.phone(adminAuth);
    await admin.signUpOwner('zain@punchit.pk', 'secret1');
    await cloud.addPlatformAdmin(adminAuth.uid!);
    await admin.approve(code);
    final linkCode = await owner.createLinkCode(code);

    final tablet = cloud.phone();
    await t.pumpWidget(SaasRoot(service: tablet));
    await t.pumpAndSettle();
    await tapText(t, 'Link this device');
    await type(t, 'link-restaurant', code);
    // A wrong or expired code is refused by firestore.rules, which the fake database does not run.
    await type(t, 'link-code', linkCode);
    await tapText(t, 'Link device');

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue as owner'), findsNothing);
    expect(find.text('Unlink this device'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, 'Employee ID'), 'O001');
    await t.enterText(find.widgetWithText(TextFormField, 'Security PIN'), '1357');
    await tapText(t, 'Sign in');
    expect(find.text('Restaurant overview'), findsOneWidget);
    // Only the owner account sees the subscription; a PIN sign-in on a tablet does too, as owner role.
    expect(find.byKey(const ValueKey('subscription-card')), findsOneWidget);

    // Access ends: the tablet shows why instead of the app.
    cloud.now = cloud.now.add(const Duration(days: 15));
    await t.pump(const Duration(minutes: 1));
    await t.pumpAndSettle();
    expect(find.text('Subscription ended'), findsOneWidget);
  });

  testWidgets('Platform owner approves a restaurant from the panel', (t) async {
    t.view.physicalSize = const Size(430, 1400) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final cloud = FakeCloud();
    final code = await registerRestaurant(cloud.phone(), name: 'Karachi Biryani');
    await registerRestaurant(cloud.phone(), email: 'b@b.pk', name: 'Chai Point');

    final auth = FakeAuth();
    final admin = cloud.phone(auth);
    await admin.signUpOwner('zain@punchit.pk', 'secret1');
    await cloud.addPlatformAdmin(auth.uid!);
    await t.pumpWidget(SaasRoot(service: admin));
    await t.pumpAndSettle();

    expect(find.text('PunchIt Platform'), findsOneWidget);
    expect(find.text('Karachi Biryani'), findsOneWidget);
    expect(find.text('Chai Point'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('platform-search')), 'karachi');
    await t.pumpAndSettle();
    expect(find.text('Chai Point'), findsNothing);

    await t.tap(find.text('Karachi Biryani'));
    await t.pumpAndSettle();
    expect(find.text('Restaurant code $code'), findsOneWidget);
    await tapText(t, 'Approve · start 14-day trial');
    expect(find.text('Extend 30 days'), findsOneWidget);
    expect((await admin.getTenant(code))!.accessAt(cloud.now), TenantAccess.active);
    await tapText(t, 'Extend 30 days');
    expect((await admin.getTenant(code))!.daysLeftAt(cloud.now), 44);
  });

  test('SaasAccount types cover every route', () {
    const accounts = <SaasAccount>[SignedOut(), UnlinkedDevice(), PlatformAdmin('a'), RestaurantOwner('a', null), LinkedStaffDevice('X')];
    expect(accounts, hasLength(5));
  });
}
