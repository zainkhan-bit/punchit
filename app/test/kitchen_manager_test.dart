import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/kitchen/kitchen_queue_screen.dart';

import 'widget_test.dart' show buildApp;

Future<void> tapText(WidgetTester t, String s, {bool last = false}) async {
  final f = last ? find.text(s).last : find.text(s).first;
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

const _server = Staff(
  id: 1, employeeCode: 'TEST', name: 'Test Server', role: StaffRoles.server,
);

class _KitchenRepository extends MockPosRepository {
  _KitchenRepository() : super(latency: Duration.zero);

  final revision = ValueNotifier<int>(0);
  bool readFails = false;
  int writes = 0;
  Completer<void>? response;
  KitchenStatus status = KitchenStatus.pending;

  @override
  Listenable get changes => revision;

  @override
  Future<List<PlacedOrder>> getOrders({bool activeOnly = false}) async {
    if (readFails) throw StateError('Internal read error');
    return [
      PlacedOrder(
        id: 1042,
        type: OrderType.takeaway,
        server: _server,
        kitchenStatus: status,
        items: [
          CartItem(
            item: const MenuItem(
              id: 1, categoryId: 1, name: 'Signature burger with a long name', price: 100,
            ),
            modifiers: const [ModifierOption(id: 1, name: 'Extra cheese')],
            note: 'No onions',
          ),
        ],
      ),
    ];
  }

  @override
  Future<void> updateKitchenStatus(int orderId, int batch, KitchenStatus next, {required int actorId}) async {
    writes++;
    await response?.future;
    status = next;
    revision.value++;
  }
}

Future<void> _openQueue(
  WidgetTester tester,
  _KitchenRepository repository, {
  double width = 390,
  ThemeMode mode = ThemeMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 740);
  addTearDown(tester.view.reset);
  addTearDown(repository.revision.dispose);
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<PosRepository>.value(value: repository),
      ChangeNotifierProvider(create: (_) => OrderProvider()
        ..login(const Staff(id: 4, employeeCode: 'K101', name: 'Bilal', role: StaffRoles.kitchen))),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: const KitchenQueueScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Kitchen order ko ready karta hai', (t) async {
    phoneSize(t);
    final repository = MockPosRepository(latency: Duration.zero);
    await t.runAsync(() async {
      await repository.saveStaff(
        const Staff(id: 0, employeeCode: 'K102', name: 'Sara', role: StaffRoles.kitchen),
        newPin: '1234',
      );
    });
    await t.pumpWidget(buildApp(repository: repository));
    await login(t, 'K101');
    expect(find.text('Kitchen queue'), findsOneWidget);
    expect(find.text('#999 / Takeaway · Usman'), findsOneWidget);
    await tapText(t, 'Mark ready');
    expect(find.textContaining('Order #999 ready hai'), findsOneWidget);
    await tapText(t, 'Ready', last: true);
    expect(find.text('Ready for pickup'), findsOneWidget);
    expect(find.text('#999 / Takeaway · Usman'), findsOneWidget);
    expect(find.text('#998 / Main Hall · T2'), findsOneWidget);
    await tapText(t, 'Handed over');
    expect(find.text('#999 / Takeaway · Usman'), findsNothing);
    await tapText(t, 'History');
    expect(find.text('Order history'), findsOneWidget);
    expect(find.text('#999 / Takeaway · Usman'), findsOneWidget);
    expect(find.text('#998 / Main Hall · T2'), findsNothing);
    expect(find.text('Handed over'), findsNothing);
    await t.tap(find.byIcon(Icons.menu));
    await t.pumpAndSettle();
    await tapText(t, 'Sign out');
    await t.pumpAndSettle();
    expect(find.text('Sign out karna hai?'), findsOneWidget);
    await tapText(t, 'Haan, sign out');
    await t.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    await login(t, 'K102');
    await tapText(t, 'History');
    expect(find.text('#999 / Takeaway · Usman'), findsNothing);
    expect(find.text('No completed kitchen tickets yet.'), findsOneWidget);
  });

  testWidgets('Manager panel ki screens khulti hain', (t) async {
    phoneSize(t);
    await t.pumpWidget(buildApp());
    await login(t, 'M201');
    expect(find.text('Restaurant overview'), findsOneWidget);
    expect(find.text('Rs 1,450'), findsOneWidget);

    await tapText(t, 'Menu');
    expect(find.text('Manage menu'), findsOneWidget);
    await tapText(t, 'Unavailable · 1');
    expect(find.text('Mint Margarita'), findsOneWidget);
    await tapText(t, 'All products');
    await t.tap(find.byType(Switch).first);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.textContaining('ab unavailable hai'), findsOneWidget);

    await tapText(t, 'Reports');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.text('Daily report'), findsOneWidget);
    expect(find.text('Cash · 1 order'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Order history'), 150,
        scrollable: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tapText(t, 'Order history');
    expect(find.text('#996 · Main Hall · T1'), findsOneWidget);
    await tapText(t, 'Back to daily report');

    await tapText(t, 'Settings');
    expect(find.text('Restaurant settings'), findsOneWidget);
    await tapText(t, 'Halls & tables');
    expect(find.text('Halls & Tables'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    await tapText(t, 'Home');
    await t.scrollUntilVisible(find.text('Staff & access'), 150);
    await tapText(t, 'Staff & access');
    expect(find.text('Staff & access'), findsWidgets);
    await tapText(t, 'Permissions');
    expect(find.textContaining('Kitchen · 1 active'), findsOneWidget);
    await t.tap(find.byIcon(Icons.chevron_left).first);
    await t.pumpAndSettle();

    await tapText(t, 'Take order');
    expect(find.text('Hello, Zain'), findsOneWidget);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Kitchen tickets fit ${mode.name} at $width', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repository = _KitchenRepository();
        await _openQueue(tester, repository, width: width, mode: mode);

        expect(find.text('Note: No onions'), findsOneWidget);
        expect(find.text('Extra cheese'), findsOneWidget);
        final start = find.widgetWithText(FilledButton, 'Start preparing');
        expect(tester.getSize(start).height, greaterThanOrEqualTo(48));
        await tapText(tester, 'New · 1');

        repository.status = KitchenStatus.preparing;
        repository.revision.value++;
        await tester.pumpAndSettle();
        expect(find.text('No tickets in this view.'), findsOneWidget);
        await tapText(tester, 'Preparing · 1');
        expect(find.text('Mark ready'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('A failed kitchen update keeps the ticket and allows retry', (
    tester,
  ) async {
    final repository = _KitchenRepository()..response = Completer<void>();
    await _openQueue(tester, repository);
    final start = find.text('Start preparing');

    await tester.tap(start);
    await tester.tap(start);
    await tester.pump();
    expect(repository.writes, 1);
    repository.response!.completeError(StateError('Internal write error'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not update order #1042'), findsOneWidget);
    expect(find.textContaining('Internal write error'), findsNothing);
    expect(find.text('#1042 / Takeaway'), findsOneWidget);

    repository.readFails = true;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('#1042 / Takeaway'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Start preparing');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    repository.readFails = false;
    repository.response = null;
    await tapText(tester, 'Try again');
    await tapText(tester, 'Start preparing');
    expect(repository.writes, 2);
    expect(find.text('Mark ready'), findsOneWidget);
  });
}
