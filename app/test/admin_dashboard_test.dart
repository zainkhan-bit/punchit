import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/admin/admin_home_screen.dart';
import 'package:punchit_app/screens/admin/daily_report_screen.dart';

const _employee = Staff(
  id: 1,
  employeeCode: 'TEST',
  name: 'Test Employee',
  role: StaffRoles.server,
);

class _DashboardRepository extends MockPosRepository {
  _DashboardRepository() : super(latency: Duration.zero);

  bool fail = false;
  double today = 1650;

  @override
  Future<List<PlacedOrder>> getOrders({bool activeOnly = false}) async {
    if (fail) throw StateError('Internal dashboard error');
    final now = DateTime.now();
    return [
      PlacedOrder(
        id: 10,
        type: OrderType.takeaway,
        server: _employee,
        items: [],
        status: OrderStatus.paid,
      )..total = today
       ..closedAt = now,
      PlacedOrder(
        id: 11,
        type: OrderType.takeaway,
        server: _employee,
        items: [],
        status: OrderStatus.paid,
      )..total = 500
       ..closedAt = DateTime(now.year, now.month, now.day)
           .subtract(const Duration(milliseconds: 1)),
      PlacedOrder(
        id: 12,
        type: OrderType.takeaway,
        server: _employee,
        items: [],
      ),
    ];
  }
}

Future<void> _openDashboard(
  WidgetTester tester,
  _DashboardRepository repository, {
  required String role,
  ThemeMode mode = ThemeMode.light,
  double width = 390,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 780);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<PosRepository>.value(value: repository),
      ChangeNotifierProvider(
        create: (_) => OrderProvider()..login(
          Staff(id: 99, employeeCode: 'ADMIN', name: 'Test Admin', role: role),
        ),
      ),
    ],
    child: MaterialApp(
      home: const AdminHomeScreen(),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 150, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Admin dashboard fits ${mode.name} at $width', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _openDashboard(
          tester,
          _DashboardRepository(),
          role: mode == ThemeMode.dark ? StaffRoles.owner : StaffRoles.manager,
          mode: mode,
          width: width,
        );
        expect(find.text('Rs 1,650'), findsOneWidget);
        expect(find.text('Rs 1,650 per order'), findsOneWidget);
        expect(find.text('Rs 500'), findsNothing);
        expect(find.text('Staff on shift'), findsNothing);
        expect(find.text('Active staff accounts'), findsOneWidget);
        final report = find.widgetWithText(FilledButton, 'View daily report');
        await _scrollTo(tester, report);
        expect(tester.getSize(report).height, greaterThanOrEqualTo(48));
        await tester.tap(report);
        await tester.pumpAndSettle();
        expect(find.text('Daily report'), findsOneWidget);
        expect(find.text('Rs 1,650'), findsWidgets);
        expect(find.text('Rs 500'), findsNothing);
        expect(find.text('Paid orders'), findsOneWidget);
        await _scrollTo(tester, find.text('Order history'));
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();

        await _scrollTo(tester, find.text('Inventory & procurement'));
        if (mode == ThemeMode.dark) {
          await _scrollTo(tester, find.text('Super Admin & SaaS Dashboard'));
        } else {
          expect(find.text('Super Admin & SaaS Dashboard'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Daily report retries and retains zero-value payments', (tester) async {
    final repository = _DashboardRepository()
      ..fail = true
      ..today = 0;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(Provider<PosRepository>.value(
      value: repository,
      child: MaterialApp(theme: AppTheme.light, home: const DailyReportScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Could not load the daily report.'), findsOneWidget);
    repository.fail = false;
    final retry = find.widgetWithText(FilledButton, 'Try again');
    expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('Rs 0'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'\d+[ap], Rs 0')), findsWidgets);
    semantics.dispose();
    repository.fail = true;
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing the last loaded report'), findsOneWidget);
    expect(find.text('Rs 0'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard keeps last totals after refresh failure and retries', (tester) async {
    final repository = _DashboardRepository();
    await _openDashboard(tester, repository, role: StaffRoles.superAdmin);
    expect(find.text('Rs 1,650'), findsOneWidget);
    repository.fail = true;
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing the last loaded totals'), findsOneWidget);
    expect(find.text('Rs 1,650'), findsOneWidget);
    expect(find.textContaining('Internal dashboard error'), findsNothing);

    repository.fail = false;
    repository.today = 1800;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Rs 1,800'), findsOneWidget);
    expect(find.text('Rs 1,650'), findsNothing);
    await _scrollTo(tester, find.text('Super Admin & SaaS Dashboard'));
  });
}
