import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/screens/admin/modifier_groups_screen.dart';
import 'package:punchit_app/screens/admin/stations_screen.dart';

import 'as_manager.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Modifiers and stations fit ${mode.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repo = MockPosRepository(latency: Duration.zero);

        Future<void> open(Widget screen) async {
          await tester.pumpWidget(asManager(Provider<PosRepository>.value(
            value: repo,
            child: MaterialApp(
              key: ValueKey(screen.runtimeType),
              home: screen,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
            ),
          )));
          await tester.pumpAndSettle();
        }

        await open(const ModifierGroupsScreen());
        final addGroup = find.widgetWithText(FloatingActionButton, 'Group');
        expect(tester.getSize(addGroup).height, greaterThanOrEqualTo(48));
        await tester.tap(addGroup);
        await tester.pumpAndSettle();
        expect(find.text('New Group'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Option'), 120, scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text('Option'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextFormField, 'Option name'), 'Test topping');
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Test topping'), findsNothing);
        expect(tester.takeException(), isNull);

        await open(const StationsScreen());
        final addStation = find.widgetWithText(FloatingActionButton, 'Station');
        expect(tester.getSize(addStation).height, greaterThanOrEqualTo(48));
        await tester.tap(addStation);
        await tester.pumpAndSettle();
        expect(find.text('Station type'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Kitchen Stations'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
