import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/order_summary_screen.dart';
import 'package:punchit_app/screens/order_type_screen.dart';

import 'widget_test.dart' show buildApp;

Future<void> tapText(WidgetTester t, String s) async {
  final f = find.text(s).first;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> login(WidgetTester t, String id) async {
  await t.enterText(find.byType(TextFormField).at(0), id);
  await t.enterText(find.byType(TextFormField).at(1), '1234');
  await tapText(t, 'Sign in');
}

void phoneSize(WidgetTester t) {
  t.view.physicalSize = const Size(360 * 3, 740 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

const _reviewStaff = Staff(
  id: 1, employeeCode: 'TEST', name: 'Test Server', role: StaffRoles.server,
);

class _SubmissionRepository extends MockPosRepository {
  _SubmissionRepository() : super(latency: Duration.zero);

  Completer<int> submission = Completer<int>();
  int writes = 0;
  int reads = 0;

  @override
  Future<int> placeOrder({
    required OrderType type,
    int? tableId,
    required int serverId,
    String? customerName,
    String? customerPhone,
    required List<CartItem> items,
  }) {
    writes++;
    return submission.future;
  }

  @override
  Future<List<PlacedOrder>> getOrders({bool activeOnly = false}) async {
    if (++reads == 1) throw StateError('Read failed after save');
    return [
      PlacedOrder(
        id: 2042, type: OrderType.takeaway, server: _reviewStaff, items: [],
      ),
    ];
  }
}

Future<OrderProvider> _openReview(
  WidgetTester tester,
  _SubmissionRepository repository, {
  double width = 390,
  ThemeMode mode = ThemeMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 740);
  addTearDown(tester.view.reset);
  final draft = OrderProvider()
    ..login(_reviewStaff)
    ..startOrder(OrderType.takeaway)
    ..addToCart(CartItem(
      item: const MenuItem(
        id: 1, categoryId: 1, name: 'Signature burger with a long name', price: 100,
      ),
      modifiers: [],
      note: 'No onions',
    ));
  addTearDown(draft.dispose);
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<PosRepository>.value(value: repository),
      ChangeNotifierProvider<OrderProvider>.value(value: draft),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        settings: const RouteSettings(name: OrderTypeScreen.routeName),
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const OrderSummaryScreen()),
            ),
            child: const Text('Open review'),
          ),
        ),
      ),
    ),
  ));
  await tapText(tester, 'Open review');
  return draft;
}

void main() {
  testWidgets('PIN dikhao / chhupao', (t) async {
    phoneSize(t);
    await t.pumpWidget(buildApp());
    await t.enterText(find.byType(TextFormField).at(1), '1234');
    await t.pump();
    expect(find.byTooltip('PIN dikhao'), findsOneWidget);
    await t.tap(find.byTooltip('PIN dikhao'));
    await t.pump();
    expect(find.byTooltip('PIN chhupao'), findsOneWidget);
  });

  testWidgets('Search clear, clear cart, discount aur sign out confirm', (t) async {
    phoneSize(t);
    await t.pumpWidget(buildApp());
    await login(t, 'S101');

    await tapText(t, 'Takeaway');
    await t.enterText(find.byType(TextField).first, 'zinger');
    await t.pumpAndSettle();
    expect(find.text('SEARCH RESULTS'), findsOneWidget);
    await t.tap(find.byTooltip('Search clear karo'));
    await t.pumpAndSettle();
    expect(find.text('SEARCH RESULTS'), findsNothing);

    await tapText(t, 'Burgers');
    await t.tap(find.byTooltip('Add').first);
    await t.pumpAndSettle();
    await tapText(t, 'View order · 1 item · Rs 650');
    await tapText(t, 'Clear cart');
    await tapText(t, 'Haan, clear');
    expect(find.text('Cart khali hai. Wapas ja kar items add karo.'), findsOneWidget);

    await t.tap(find.byIcon(Icons.chevron_left).first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Add').first);
    await t.pumpAndSettle();
    await tapText(t, 'View order · 1 item · Rs 650');
    await tapText(t, 'Send to kitchen');
    await tapText(t, 'View active orders');
    await tapText(t, '#1001 · Takeaway');
    await tapText(t, 'Collect payment');
    expect(find.text('Rs 754'), findsWidgets);
    await t.enterText(find.widgetWithText(TextFormField, '0'), '50');
    await t.pumpAndSettle();
    expect(find.text('- Rs 50'), findsOneWidget);
    expect(find.text('Rs 696'), findsWidgets);
    await t.enterText(find.byType(TextFormField).at(0), '5000');
    await t.pumpAndSettle();
    expect(find.text('Discount subtotal se zyada nahi ho sakta'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), '50');
    await t.pumpAndSettle();
    await tapText(t, 'Confirm cash payment');
    expect(find.text('All settled.'), findsOneWidget);
    expect(find.text('- Rs 50'), findsOneWidget);
    await tapText(t, 'Back to home');

    await t.tap(find.byIcon(Icons.menu));
    await t.pumpAndSettle();
    await tapText(t, 'Sign out');
    await t.pumpAndSettle();
    await tapText(t, 'Nahi');
    expect(find.textContaining('Hello, Ali'), findsOneWidget);
    await t.tap(find.byIcon(Icons.menu));
    await t.pumpAndSettle();
    await tapText(t, 'Sign out');
    await t.pumpAndSettle();
    await tapText(t, 'Haan, sign out');
    await t.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Kitchen pe last updated time', (t) async {
    phoneSize(t);
    await t.pumpWidget(buildApp());
    await login(t, 'K101');
    expect(find.textContaining('Updated '), findsOneWidget);
    await t.pump(const Duration(seconds: 16));
    await t.pumpAndSettle();
    expect(find.textContaining('Updated '), findsOneWidget);
    await t.tap(find.byIcon(Icons.menu));
    await t.pumpAndSettle();
    await tapText(t, 'Sign out');
    await t.pumpAndSettle();
    await tapText(t, 'Haan, sign out');
    await t.pumpAndSettle();
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Review and confirmation fit ${mode.name} at $width', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repository = _SubmissionRepository();
        final draft = await _openReview(tester, repository, width: width, mode: mode);
        final send = find.widgetWithText(FilledButton, 'Send to kitchen');
        expect(tester.getSize(send).height, greaterThanOrEqualTo(48));

        final name = find.byType(TextFormField).first;
        await tester.enterText(name, 'Draft customer');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        await tester.tap(send);
        await tester.tap(send);
        await tester.pump();
        expect(repository.writes, 1);
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.text('Review order'), findsOneWidget);
        expect(draft.itemCount, 1);

        repository.submission.complete(2042);
        await tester.pumpAndSettle();
        expect(draft.hasUnsentOrder, isFalse);
        expect(find.text('Order #2042'), findsOneWidget);
        expect(find.text('Reload details'), findsOneWidget);
        await tapText(tester, 'Reload details');
        expect(find.text('#2042 · Takeaway'), findsOneWidget);
        expect(repository.writes, 1);
        expect(repository.reads, 2);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Unverified write preserves draft and requires confirmation to retry', (
    tester,
  ) async {
    final repo = _SubmissionRepository();
    final draft = await _openReview(tester, repo);
    await tester.tap(find.text('Send to kitchen'));
    await tester.pump();
    repo.submission.completeError(StateError('Internal write error'));
    await tester.pumpAndSettle();
    expect(draft.itemCount, 1);
    expect(find.textContaining('Could not verify'), findsOneWidget);
    expect(find.textContaining('Internal write error'), findsNothing);

    await tapText(tester, 'Review and retry');
    await tapText(tester, 'Cancel');
    expect(repo.writes, 1);
    expect(draft.itemCount, 1);

    repo.submission = Completer<int>();
    await tapText(tester, 'Review and retry');
    await tester.tap(find.text('Send again'));
    await tester.pump();
    expect(repo.writes, 2);
    repo.submission.complete(2042);
    await tester.pumpAndSettle();
    expect(find.text('Order #2042'), findsOneWidget);
    expect(draft.hasUnsentOrder, isFalse);
  });
}
