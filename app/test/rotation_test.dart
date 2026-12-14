import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/widgets/order_card.dart';
import 'package:punchit_app/widgets/ui_kit.dart';
import 'package:punchit_app/screens/admin/categories_screen.dart';
import 'package:punchit_app/screens/admin/daily_report_screen.dart';
import 'package:punchit_app/screens/admin/floor_screen.dart';
import 'package:punchit_app/screens/admin/inventory_screen.dart';
import 'package:punchit_app/screens/admin/modifier_groups_screen.dart';
import 'package:punchit_app/screens/admin/order_history_screen.dart';
import 'package:punchit_app/screens/admin/product_form_screen.dart';
import 'package:punchit_app/screens/admin/products_screen.dart';
import 'package:punchit_app/screens/admin/restaurant_settings_screen.dart';
import 'package:punchit_app/screens/admin/staff_screen.dart';
import 'package:punchit_app/screens/admin/stations_screen.dart';
import 'package:punchit_app/screens/admin/tax_settings_screen.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';

import 'as_manager.dart';
import 'server_flow_test.dart' show chooseSizeIfAsked, login, phone, quickAdd, tap, tapText;

import 'sizes_helper.dart';

const portrait = Size(360, 800);
const landscape = Size(800, 360);

void setScreen(WidgetTester t, Size size) {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Width the screens inside the app see.
double innerWidth(WidgetTester t) =>
    MediaQuery.sizeOf(t.element(find.text('Welcome back'))).width;

void main() {
  testWidgets('Tablet categories filter the menu beside the current order', (t) async {
    setScreen(t, const Size(1180, 760));
    final repository = MockPosRepository(latency: Duration.zero);
    await t.pumpWidget(phone(repository));
    await login(t, 'S101');
    await tapText(t, 'New dine-in order');
    await tapText(t, 'T01 · Available');
    await tapText(t, 'Continue to menu');
    expect(t.getTopLeft(find.text('Starters')).dx,
        lessThan(t.getTopLeft(find.text('Search menu')).dx));
    await tapText(t, 'Starters');
    expect(find.text('Chicken Tikka Pizza'), findsNothing);
    final addFries = find.descendant(
      of: find.widgetWithText(InfoCard, 'Fries'),
      matching: find.byTooltip('Add'),
    );
    await tap(t, addFries);
    await chooseSizeIfAsked(t);
    final draftButton = find.byWidgetPredicate(
      (widget) => widget is PrimaryButton && widget.label.startsWith('View order ·'),
    );
    final draftLabel = t.widget<PrimaryButton>(draftButton).label;
    expect(find.text('Subtotal'), findsOneWidget);
    expect(t.getTopLeft(find.text('Current order')).dx,
        greaterThan(t.getTopLeft(find.text('Search menu')).dx));
    await tapText(t, 'Recall Order');
    expect(find.text('Recall pending orders'), findsOneWidget);
    expect(find.text('Completed'), findsNothing);
    await tap(t, find.ancestor(
      of: find.textContaining('#998'),
      matching: find.byType(OrderCard),
    ));
    await tapText(t, 'Keep draft');
    expect(find.text('Current order'), findsOneWidget);
    expect(t.widget<PrimaryButton>(draftButton).label, draftLabel);
    await tapText(t, 'Recall Order');
    await tap(t, find.ancestor(
      of: find.textContaining('#998'),
      matching: find.byType(OrderCard),
    ));
    await tapText(t, 'Discard draft and recall');
    expect(find.text('Order #998'), findsOneWidget);
    expect(find.text('Already sent'), findsOneWidget);
    await tap(t, addFries);
    await chooseSizeIfAsked(t);
    await tap(t, draftButton);
    await tapText(t, 'Send add-on');
    final orders = (await t.runAsync(repository.getOrders))!;
    final recalled = orders.singleWhere((order) => order.id == 998);
    expect(recalled.tickets.last.batch, 2);
    expect(recalled.linesOf(2).single.item.name, 'Fries');
  });

  group('Frame', () {
    testWidgets('Android landscape: frame nahi, poori screen', (t) async {
      setScreen(t, landscape);
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await t.pumpAndSettle();
      expect(innerWidth(t), 800);
      expect(t.getSize(find.byType(Scaffold).first).width, 800);
    });

    testWidgets('Desktop/web 800 width: 480 frame, andar MediaQuery width 480', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      setScreen(t, const Size(800, 700));
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(Scaffold).first).width, 480);
      expect(innerWidth(t), 480);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  for (final (name, size) in [('portrait', portrait), ('landscape', landscape)]) {
    group(name, () {
      testWidgets('Server: login se receipt tak overflow nahi', (t) async {
        setScreen(t, size);
        await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
        await login(t, 'S101');
        await tapText(t, 'New dine-in order');
        await tapText(t, 'T01 · Available');
        await tapText(t, 'Continue to menu');
        await tapText(t, 'Chicken Tikka Pizza');
        await tapText(t, 'Medium · Rs 1,450');
        await tapText(t, 'Stuffed Crust +Rs 300');
        await tap(t, find.textContaining('Add 1 to order'));
        // Back to the top of the menu, where the search field is.
        await t.fling(find.byType(ListView).first, const Offset(0, 2000), 3000);
        await t.pumpAndSettle();
        await quickAdd(t, 'Fries');
        await tap(t, find.textContaining('View order'));
        await tapText(t, 'Send to kitchen');
        expect(find.text('Sent to kitchen'), findsWidgets);
        await tapText(t, 'View active orders');
        final orderSearch = find.widgetWithText(TextField, 'Search orders');
        await t.enterText(orderSearch, 'no matching order');
        await t.pumpAndSettle();
        expect(find.byType(OrderCard), findsNothing);
        await t.enterText(orderSearch, '#998');
        await t.pumpAndSettle();
        await tap(t, find.ancestor(
          of: find.textContaining('#998'),
          matching: find.byType(OrderCard),
        ));
        await tapText(t, 'Collect payment');
        final cashField = find.byKey(const ValueKey('cash-received'));
        await t.scrollUntilVisible(cashField, 100,
            scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
        await t.enterText(cashField, '5000');
        await t.pumpAndSettle();
        await tap(t, find.widgetWithText(FilledButton, 'Confirm cash payment'));
        expect(find.text('Payment successful'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('Kitchen queue overflow nahi', (t) async {
        setScreen(t, size);
        await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
        await login(t, 'K101');
        expect(find.text('Kitchen queue'), findsOneWidget);
        await tapText(t, 'Ready');
        expect(t.takeException(), isNull);
      });

      testWidgets('Manager home overflow nahi', (t) async {
        setScreen(t, size);
        await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
        await login(t, 'M201');
        expect(find.text('Restaurant overview'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      final admin = <String, Widget>{
        'Products': const ProductsScreen(),
        'ProductForm': const ProductFormScreen(),
        'Categories': const CategoriesScreen(),
        'ModifierGroups': const ModifierGroupsScreen(),
        'Staff': const StaffScreen(),
        'DailyReport': const DailyReportScreen(),
        'OrderHistory': const OrderHistoryScreen(),
        'RestaurantSettings': const RestaurantSettingsScreen(),
        'TaxSettings': const TaxSettingsScreen(),
        'Stations': const StationsScreen(),
        'Floor': const FloorScreen(),
        'Inventory': const InventoryScreen(),
      };
      for (final e in admin.entries) {
        testWidgets('Admin ${e.key} overflow nahi', (t) async {
          setScreen(t, size);
          await t.pumpWidget(asManager(Provider<PosRepository>.value(
            value: MockPosRepository(latency: Duration.zero),
            child: MaterialApp(home: e.value),
          )));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        });
      }
    });
  }

  testWidgets('Kitchen landscape mein tickets columns mein, portrait mein ek ke neeche ek', (t) async {
    final repo = MockPosRepository(latency: Duration.zero);
    final fries = (await t.runAsync(repo.getMenuItems))!.firstWhere((i) => i.name == 'Fries');
    await t.runAsync(() => repo.placeOrder(
        type: OrderType.takeaway, serverId: 1, items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])]));
    Offset at(int id) =>
        t.getTopLeft(find.ancestor(of: find.textContaining('#$id / '), matching: find.byType(InfoCard)).first);

    setScreen(t, landscape);
    await t.pumpWidget(phone(repo));
    await login(t, 'K101');
    expect(at(999).dy, at(1001).dy);
    expect(at(1001).dx, greaterThan(at(999).dx));

    setScreen(t, portrait);
    await t.pumpAndSettle();
    expect(at(1001).dy, greaterThan(at(999).dy));
    expect(t.takeException(), isNull);
  });

  group('Rotate pe state qaim', () {
    testWidgets('Login fields, cart aur cash amount', (t) async {
      setScreen(t, portrait);
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await t.enterText(find.byType(TextFormField).at(0), 'S101');
      setScreen(t, landscape);
      await t.pumpAndSettle();
      expect(find.text('S101'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).at(1), '1234');
      setScreen(t, portrait);
      await t.pumpAndSettle();
      await tapText(t, 'Sign in');
      expect(find.text('Hello, Ali'), findsOneWidget);

      await tapText(t, 'Takeaway');
      await quickAdd(t, 'Fries');
      await quickAdd(t, 'Fries');
      expect(find.text('2 items · Rs 700'), findsOneWidget);
      setScreen(t, landscape);
      await t.pumpAndSettle();
      expect(find.text('2 × Fries (Regular)'), findsOneWidget); // side panel
      setScreen(t, portrait);
      await t.pumpAndSettle();
      expect(find.text('2 items · Rs 700'), findsOneWidget);

      await tap(t, find.textContaining('View order'));
      await t.enterText(find.widgetWithText(TextFormField, 'Customer name (optional)'), 'Sana');
      setScreen(t, landscape);
      await t.pumpAndSettle();
      expect(find.text('Sana'), findsOneWidget);
      expect(find.text('2 × Fries (Regular)'), findsOneWidget);
      await tapText(t, 'Send to kitchen');
      await tapText(t, 'View active orders');
      await tap(t, find.textContaining('#1001'));
      await tapText(t, 'Collect payment');
      setScreen(t, portrait);
      await t.pumpAndSettle();
      final cashField = find.byKey(const ValueKey('cash-received'));
      await t.scrollUntilVisible(cashField, 100,
          scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
      await t.enterText(cashField, '2500');
      setScreen(t, landscape);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(cashField, 100,
          scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
      expect(t.widget<EditableText>(find.descendant(of: cashField, matching: find.byType(EditableText))).controller.text,
          '2500');
      expect(t.takeException(), isNull);
    });
  });
}
