import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';
import 'package:punchit_app/screens/admin/staff_screen.dart';

const _manager = Staff(
  id: 1,
  employeeCode: 'TEST',
  name: 'Test Manager',
  role: StaffRoles.manager,
);

class _StaffRepository extends MockPosRepository {
  bool fail = true;

  @override
  Future<List<Staff>> getAllStaff() async {
    if (fail) throw StateError('Staff unavailable');
    return const [_manager];
  }
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Staff access fits ${mode.name} at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final repository = _StaffRepository();
        await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<PosRepository>.value(value: repository),
            ChangeNotifierProvider(create: (_) => OrderProvider()..login(_manager)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: const StaffScreen(),
          ),
        ));
        await tester.pumpAndSettle();
        final retry = find.widgetWithText(FilledButton, 'Retry loading staff');
        expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
        repository.fail = false;
        await tester.tap(retry);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Test Manager'));
        await tester.pumpAndSettle();
        final role = tester.widget<DropdownButtonFormField<String>>(
          find.byType(DropdownButtonFormField<String>),
        );
        expect(role.onChanged, isNull);
        expect(find.byType(SwitchListTile), findsNothing);
        final pin = tester.widget<EditableText>(find.byType(EditableText).last);
        expect(pin.obscureText, isTrue);
        await tester.enterText(find.byType(TextFormField).first, 'Unsaved name');
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Test Manager'), findsOneWidget);
        expect(find.text('Unsaved name'), findsNothing);
        await tester.tap(find.text('Permissions'));
        await tester.pumpAndSettle();
        final managerPermissions = find.text('Manager · 1 active');
        await tester.scrollUntilVisible(managerPermissions, 120);
        expect(managerPermissions, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
