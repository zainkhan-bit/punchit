import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/menu_screen.dart';

const _item = MenuItem(
  id: 1,
  categoryId: 1,
  name: 'Signature burger with a long name',
  price: 100,
  modifierGroups: [
    ModifierGroup(
      id: 1,
      name: 'Add-ons',
      minSelect: 1,
      maxSelect: 2,
      options: [
        ModifierOption(id: 1, name: 'Cheese', price: 20),
        ModifierOption(id: 2, name: 'Pickles'),
        ModifierOption(id: 3, name: 'Onions'),
      ],
    ),
  ],
);

class _MenuRepository extends MockPosRepository {
  _MenuRepository() : super(latency: Duration.zero);

  @override
  Future<List<MenuCategory>> getCategories() async => const [
    MenuCategory(id: 1, name: 'Burgers'),
  ];

  @override
  Future<List<MenuItem>> getMenuItems() async => const [_item];
}

Future<void> _openMenu(
  WidgetTester tester,
  OrderProvider draft, {
  ThemeMode mode = ThemeMode.light,
  double width = 390,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 740);
  addTearDown(tester.view.reset);
  addTearDown(draft.dispose);

  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<PosRepository>(create: (_) => _MenuRepository()),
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
              MaterialPageRoute<void>(builder: (_) => const MenuScreen()),
            ),
            child: const Text('Open menu'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('Open menu'));
  await tester.pumpAndSettle();
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Menu and options fit ${mode.name} at $width', (tester) async {
        final draft = OrderProvider()..startOrder(OrderType.takeaway);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _openMenu(tester, draft, mode: mode, width: width);

        final search = find.byType(TextField);
        await tester.enterText(search, 'signature');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(find.text('SEARCH RESULTS'), findsOneWidget);
        expect(find.text(_item.name), findsOneWidget);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        final add = find.byTooltip('Add');
        expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(find.text('Customize your item'), findsOneWidget);
        expect(draft.cart, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Required modifiers, maximum choices, quantity and notes survive add', (
    tester,
  ) async {
    final draft = OrderProvider()..startOrder(OrderType.takeaway);
    await _openMenu(tester, draft);
    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 to order · Rs 100'));
    await tester.pumpAndSettle();
    expect(find.text('Select Add-ons'), findsOneWidget);

    await tester.tap(find.text('Cheese +Rs 20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pickles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Onions'));
    await tester.pumpAndSettle();
    expect(find.textContaining(': select up to 2'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('No onion'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('No onion'));
    await tester.pumpAndSettle();

    final increase = find.byTooltip('Increase quantity');
    await tester.scrollUntilVisible(
      increase,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(increase).height, greaterThanOrEqualTo(48));
    await tester.tap(increase);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 2 to order · Rs 240'));
    await tester.pumpAndSettle();

    final line = draft.cart.single;
    expect(line.quantity, 2);
    expect(line.modifiers.map((option) => option.id), [1, 2]);
    expect(line.note, 'No onion');

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep draft'));
    await tester.pumpAndSettle();
    expect(find.text('Open menu'), findsOneWidget);
    expect(draft.cart.single, same(line));
  });
}
