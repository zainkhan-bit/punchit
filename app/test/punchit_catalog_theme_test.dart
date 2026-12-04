import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/main.dart';
import 'package:punchit_app/screens/admin/restaurant_settings_screen.dart';

import 'as_manager.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Catalog follows system ${brightness.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(asManager(Provider<PosRepository>.value(
          value: MockPosRepository(latency: Duration.zero),
          child: const PunchItApp(
            home: RestaurantSettingsScreen(),
            themeMode: ThemeMode.system,
          ),
        )));
        await tester.pumpAndSettle();

        final categories = find.text('Categories');
        await tester.scrollUntilVisible(
          categories.hitTestable(), 120, scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(categories);
        await tester.pumpAndSettle();
        final addCategory = find.widgetWithText(FloatingActionButton, 'Category');
        expect(Theme.of(tester.element(addCategory)).brightness, brightness);
        expect(tester.getSize(addCategory).height, greaterThanOrEqualTo(48));
        await tester.tap(addCategory);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.widgetWithText(TextFormField, 'Category name'), 'Unsaved category');
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Unsaved category'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final search = find.widgetWithText(TextField, 'Search products');
        await tester.enterText(search, 'xyz unmatched');
        await tester.pumpAndSettle();
        expect(find.text('No matching products'), findsOneWidget);
        await tester.enterText(search, '');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Add a product'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final field = find.widgetWithText(TextFormField, 'Product name');
        await tester.enterText(field, 'Unsaved product');
        final nextBrightness = brightness == Brightness.light ? Brightness.dark : Brightness.light;
        tester.platformDispatcher.platformBrightnessTestValue = nextBrightness;
        await tester.pumpAndSettle();
        expect(Theme.of(tester.element(field)).brightness, nextBrightness);
        expect(find.text('Unsaved product'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Manage menu'), findsOneWidget);
      });
    }
  }
}
