import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/admin/super_admin_screen.dart';

void main() {
  const demo = bool.fromEnvironment('PUNCHIT_DEMO_MODE');
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Platform dashboard fits ${mode.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final session = OrderProvider();
        addTearDown(session.dispose);
        void login(String role) => session.login(
          Staff(id: 1, employeeCode: 'TEST', name: 'Test Staff', role: role),
        );
        login(StaffRoles.manager);
        await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<PosRepository>.value(value: MockPosRepository()),
            ChangeNotifierProvider.value(value: session),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: const SuperAdminScreen(),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('This dashboard requires Super Admin access.'), findsOneWidget);
        login(StaffRoles.owner);
        await tester.pumpAndSettle();
        expect(find.text('This dashboard requires Super Admin access.'), findsOneWidget);
        login(StaffRoles.superAdmin);
        await tester.pumpAndSettle();
        if (demo) {
          expect(find.text('Sample data · Changes reset when you leave'), findsOneWidget);
          final add = find.text('Add sample restaurant');
          await tester.scrollUntilVisible(add.hitTestable(), 120);
          await tester.pumpAndSettle();
          await tester.tap(add);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Add sample'));
          await tester.pumpAndSettle();
          expect(find.text('Enter a name'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
        } else {
          expect(find.text('Live tenant management and subscription billing are unavailable.'), findsOneWidget);
          expect(find.text('Add sample restaurant'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
