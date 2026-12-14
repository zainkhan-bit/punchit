import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/choose_table_screen.dart';

const _employee = Staff(
  id: 1,
  employeeCode: 'TEST',
  name: 'Test Server',
  role: StaffRoles.server,
);

class _TableRepository extends MockPosRepository {
  _TableRepository() : super(latency: Duration.zero);

  TableStatus firstStatus = TableStatus.free;

  @override
  Future<List<Hall>> getHalls() async => const [
    Hall(id: 1, name: 'Main dining'),
    Hall(id: 2, name: 'Terrace'),
  ];

  @override
  Future<List<Staff>> getServers() async => const [_employee];

  @override
  Future<List<DiningTable>> getTables(int hallId) async => switch (hallId) {
    1 => [
      DiningTable(
        id: 1, hallId: 1, tableNumber: 1, capacity: 4, status: firstStatus,
      ),
      const DiningTable(
        id: 2, hallId: 1, tableNumber: 2, capacity: 6, status: TableStatus.billed,
      ),
    ],
    _ => const [DiningTable(id: 3, hallId: 2, tableNumber: 3, capacity: 4)],
  };
}

Future<void> _openPicker(
  WidgetTester tester,
  _TableRepository repository,
  OrderProvider draft, {
  double width = 390,
  ThemeMode mode = ThemeMode.light,
  bool changeOnly = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 740);
  addTearDown(tester.view.reset);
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
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ChooseTableScreen(changeOnly: changeOnly),
              ),
            ),
            child: const Text('Open picker'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open picker'));
  await tester.pumpAndSettle();
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Table selection fits ${mode.name} at $width', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repo = _TableRepository();
        final draft = OrderProvider()..startOrder(OrderType.dineIn);
        await _openPicker(tester, repo, draft, width: width, mode: mode);

        final button = find.widgetWithText(FilledButton, 'Continue to menu');
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.tap(find.text('T02 · Billed'));
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(button).onPressed, isNull);

        final available = find.text('T01 · Available');
        expect(tester.getSize(find.ancestor(
          of: available,
          matching: find.byType(InkWell),
        ).first).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        await tester.tap(available);
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);

        await tester.tap(find.text('Terrace'));
        await tester.pumpAndSettle();
        expect(find.text('T03 · Available'), findsOneWidget);
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        expect(draft.table, isNull);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Changed availability keeps the existing table and draft', (
    tester,
  ) async {
    final repo = _TableRepository();
    final draft = OrderProvider()..startOrder(OrderType.dineIn);
    draft.setCustomer('Draft customer', '');
    draft.setTableDetails(
      hall: const Hall(id: 2, name: 'Terrace'),
      table: const DiningTable(id: 3, hallId: 2, tableNumber: 3, capacity: 4),
      server: _employee,
    );
    await _openPicker(tester, repo, draft, changeOnly: true);
    await tester.tap(find.text('Main dining'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('T01 · Available'));
    await tester.pumpAndSettle();

    repo.firstStatus = TableStatus.occupied;
    await tester.tap(find.text('Save table'));
    await tester.pumpAndSettle();
    expect(find.text('T01 · Occupied'), findsOneWidget);
    expect(find.textContaining('no longer available'), findsOneWidget);
    expect(draft.table?.id, 3);
    expect(draft.customerName, 'Draft customer');

    repo.firstStatus = TableStatus.free;
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('T01 · Available'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save table'));
    await tester.pumpAndSettle();

    expect(find.text('Open picker'), findsOneWidget);
    expect(draft.hall?.id, 1);
    expect(draft.table?.id, 1);
    expect(draft.server, _employee);
    expect(draft.customerName, 'Draft customer');
  });

  testWidgets('All tables taken: send now and assign a table later', (tester) async {
    final repo = _TableRepository()..firstStatus = TableStatus.occupied;
    final draft = OrderProvider()..startOrder(OrderType.dineIn);
    await _openPicker(tester, repo, draft, changeOnly: true);

    expect(find.textContaining('Saari tables bhari hain'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Save table');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.tap(find.text('Table baad mein (waiting)'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Open picker'), findsOneWidget);
    expect(draft.waitingForTable, isTrue);
    expect(draft.table, isNull);
    expect(draft.hasTableDetails, isTrue);
    expect(tester.takeException(), isNull);
  });
}
