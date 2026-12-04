import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/screens/admin/floor_screen.dart';
import 'package:punchit_app/screens/admin/inventory_screen.dart';

import 'as_manager.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Floor and inventory fit ${mode.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final repository = MockPosRepository(latency: Duration.zero);
        Future<void> open(Widget screen) async {
          await tester.pumpWidget(asManager(Provider<PosRepository>.value(
            value: repository,
            child: MaterialApp(
              key: ValueKey(screen.runtimeType),
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: screen,
            ),
          )));
          await tester.pumpAndSettle();
        }

        await open(const FloorScreen());
        expect(find.text('Halls & Tables'), findsOneWidget);
        final addTable = find.widgetWithText(ActionChip, 'Add table').first;
        await tester.ensureVisible(addTable);
        expect(tester.getSize(addTable).height, greaterThanOrEqualTo(48));
        await tester.tap(addTable);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).first, '89');
        final dialogContext = tester.element(find.byType(AlertDialog));
        await Navigator.of(dialogContext).maybePop();
        await tester.pumpAndSettle();
        expect(find.textContaining('T89 ·'), findsNothing);
        expect(tester.takeException(), isNull);

        await open(const InventoryScreen());
        expect(find.text('Inventory & Procurement'), findsOneWidget);
        expect(find.text('Live inventory is unavailable for this restaurant.'), findsOneWidget);
        expect(find.text('Mozzarella Cheese'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
