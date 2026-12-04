import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/screens/admin/restaurant_settings_screen.dart';

import 'as_manager.dart';

class _SettingsRepository extends MockPosRepository {
  _SettingsRepository() : super(latency: Duration.zero);

  bool fail = true;

  @override
  Future<AppSettings> getSettings() async {
    if (fail) throw StateError('Settings unavailable');
    return super.getSettings();
  }
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Restaurant settings fit ${mode.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final repo = _SettingsRepository();
        await tester.pumpWidget(asManager(Provider<PosRepository>.value(
          value: repo,
          child: MaterialApp(
            home: const RestaurantSettingsScreen(),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
          ),
        )));
        await tester.pumpAndSettle();
        expect(find.text('Could not load restaurant details.'), findsOneWidget);
        repo.fail = false;
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('Could not load restaurant details.'), findsNothing);
        expect(find.text('Reset demo data'), findsNothing);

        final tax = find.text('Tax & payments');
        await tester.ensureVisible(tax);
        await tester.tap(tax);
        await tester.pumpAndSettle();
        expect(find.text('Tax & Settings'), findsOneWidget);
        final save = find.text('Save Settings');
        expect(tester.getSize(save).height, greaterThan(0));
        final method = find.text('Method');
        await tester.ensureVisible(method);
        await tester.tap(method);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Payment method name'),
          'Unsaved method',
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Unsaved method'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Restaurant settings'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
