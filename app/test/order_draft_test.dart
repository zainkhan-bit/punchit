import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/order_type_screen.dart';

Future<void> _openDashboard(WidgetTester tester, OrderProvider order) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 820);
  addTearDown(tester.view.reset);
  order.login(const Staff(id: 1, employeeCode: 'TEST1', name: 'Test Server', role: StaffRoles.server));
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<PosRepository>(create: (_) => MockPosRepository(latency: Duration.zero)),
      ChangeNotifierProvider<OrderProvider>.value(value: order),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.light,
      onGenerateRoute: (_) => OrderTypeScreen.route(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Tabs and drawer preserve a draft until discard is confirmed', (tester) async {
    final order = OrderProvider();
    addTearDown(order.dispose);
    await _openDashboard(tester, order);
    order.startOrder(OrderType.takeaway);
    order.setCustomer('Draft customer', '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tables'));
    await tester.pumpAndSettle();
    expect(order.customerName, 'Draft customer');
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dashboard Overview'));
    await tester.pumpAndSettle();
    expect(order.customerName, 'Draft customer');

    await tester.tap(find.text('New dine-in order'));
    await tester.pumpAndSettle();
    expect(find.text('Discard unsent order?'), findsOneWidget);
    await tester.tap(find.text('Keep draft'));
    await tester.pumpAndSettle();
    expect(order.orderType, OrderType.takeaway);
    expect(order.customerName, 'Draft customer');

    await tester.tap(find.text('Resume takeaway order'));
    await tester.pumpAndSettle();
    expect(find.text('Take an order'), findsOneWidget);
    expect(order.customerName, 'Draft customer');
    expect(tester.takeException(), isNull);
  });

  test('Provider resumes same-type drafts and requires permission to replace them', () {
    final order = OrderProvider();
    addTearDown(order.dispose);
    expect(order.startOrder(OrderType.takeaway), isTrue);
    order.addToCart(CartItem(
      item: const MenuItem(id: 1, categoryId: 1, name: 'Item', price: 100),
      modifiers: [],
    ));
    order.setCustomer('Draft customer', '5550100');

    expect(order.startOrder(OrderType.takeaway), isTrue);
    expect(order.startOrder(OrderType.dineIn), isFalse);
    expect(order.itemCount, 1);
    expect(order.customerPhone, '5550100');
    expect(order.startOrder(OrderType.dineIn, discardDraft: true), isTrue);
    expect(order.orderType, OrderType.dineIn);
    expect(order.hasUnsentOrder, isFalse);
  });

  testWidgets('Confirmed draft replacement and sign-out clear draft state', (tester) async {
    final order = OrderProvider();
    addTearDown(order.dispose);
    await _openDashboard(tester, order);
    order.startOrder(OrderType.takeaway);
    order.setCustomer('Draft customer', '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('New dine-in order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard draft'));
    await tester.pumpAndSettle();
    expect(find.text('Select an available table'), findsOneWidget);
    expect(order.orderType, OrderType.dineIn);
    expect(order.hasUnsentOrder, isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    order.setCustomer('Another draft', '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard and sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(order.loggedInStaff, isNull);
    expect(order.hasUnsentOrder, isFalse);
    expect(tester.takeException(), isNull);
  });
}
