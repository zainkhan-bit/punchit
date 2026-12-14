// Generates the README / report screenshots in docs/screenshots.
// Run: flutter test --update-goldens test/screenshots_test.dart
// Normal `flutter test` runs skip this file, because font rendering differs between machines.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/core/app_theme.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/screens/admin/admin_home_screen.dart';
import 'package:punchit_app/screens/admin/daily_report_screen.dart';
import 'package:punchit_app/screens/admin/monthly_report_screen.dart';
import 'package:punchit_app/widgets/order_card.dart';

import 'as_manager.dart';
import 'saas/saas_screens.dart';
import 'server_flow_test.dart' show login, phone, quickAdd, tap, tapText;

const phoneSize = Size(390, 844);
const landscapeSize = Size(844, 390);
final skip = !autoUpdateGoldenFiles;

Future<void> loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void setScreen(WidgetTester t, Size size) {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

Future<void> shot(WidgetTester t, String name) async {
  await t.pumpAndSettle();
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('../../docs/screenshots/$name.png'));
}

Future<void> clearSearch(WidgetTester t) async {
  final field = find.widgetWithText(TextField, 'Search menu');
  if (field.evaluate().isNotEmpty) await t.enterText(field, '');
}

MockPosRepository demo() => MockPosRepository(latency: Duration.zero);

/// A workspace whose send is waiting on the network, to show the top banner.
class _StuckRepo extends MockPosRepository {
  _StuckRepo() : super(latency: Duration.zero);

  final _issue = ValueNotifier(SyncIssue.stuck);

  @override
  ValueListenable<SyncIssue> get syncIssue => _issue;
}

Widget adminScreen(PosRepository repo, Widget screen) => asManager(Provider<PosRepository>.value(
      value: repo,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: screen,
      ),
    ));

void main() {
  setUpAll(() async {
    await loadFont('Inter', 'assets/fonts/Inter-Variable.ttf');
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null) {
      final fonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
      await loadFont('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
      // Material widgets that set no family use Roboto, as on Android.
      for (final file in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']) {
        await loadFont('Roboto', '$fonts/$file.ttf');
      }
    }
  });

  testWidgets('Server: login to receipt', skip: skip, (t) async {
    setScreen(t, phoneSize);
    await t.pumpWidget(phone(demo()));
    await shot(t, '01-login');

    await login(t, 'S101');
    await shot(t, '02-order-type');

    await tapText(t, 'New dine-in order');
    await shot(t, '03-tables');

    await tapText(t, 'T01 · Available');
    await tapText(t, 'Continue to menu');
    await tapText(t, 'Chicken Tikka Pizza');
    await tapText(t, 'Medium · Rs 1,450');
    await tapText(t, 'Stuffed Crust +Rs 300');
    await t.drag(find.byType(ListView).last, const Offset(0, 2000));
    await t.pumpAndSettle();
    await shot(t, '05-item-options');

    await tap(t, find.textContaining('Add 1 to order'));
    await t.fling(find.byType(ListView).first, const Offset(0, 2000), 3000);
    await quickAdd(t, 'Fries');
    await clearSearch(t);
    await shot(t, '04-menu');

    await tap(t, find.textContaining('View order'));
    await shot(t, '06-review');

    await tapText(t, 'Send to kitchen');
    await tapText(t, 'View active orders');
    await tap(t, find.ancestor(of: find.textContaining('#998'), matching: find.byType(OrderCard)));
    await shot(t, '08-order-detail');

    await tap(t, find.text('Void').first);
    await shot(t, '09-approval');
    await t.tap(find.text('Cancel').last);
    await t.pumpAndSettle();

    await tapText(t, 'Collect payment');
    final cashField = find.byKey(const ValueKey('cash-received'));
    await t.scrollUntilVisible(cashField, 100,
        scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    await t.enterText(cashField, '5000');
    await shot(t, '10-payment');

    await tap(t, find.widgetWithText(FilledButton, 'Confirm cash payment'));
    await shot(t, '11-receipt');
  });

  testWidgets('Kitchen queue', skip: skip, (t) async {
    setScreen(t, phoneSize);
    await t.pumpWidget(phone(demo()));
    await login(t, 'K101');
    await shot(t, '07-kitchen');
  });

  testWidgets('Network banner', skip: skip, (t) async {
    setScreen(t, phoneSize);
    await t.pumpWidget(phone(_StuckRepo()));
    await login(t, 'S101');
    await shot(t, '16-network-banner');
  });

  testWidgets('Manager screens', skip: skip, (t) async {
    setScreen(t, phoneSize);
    final repo = demo();
    await repo.reportSignedIn(const Staff(id: 5, employeeCode: 'M201', name: 'Zain', role: StaffRoles.manager));
    await t.pumpWidget(adminScreen(repo, const AdminHomeScreen()));
    await shot(t, '12-admin');
    await t.pumpWidget(adminScreen(repo, const DailyReportScreen()));
    await shot(t, '13-daily-report');
    await t.pumpWidget(adminScreen(repo, const MonthlyReportScreen()));
    await shot(t, '14-monthly-report');
  });

  testWidgets('Landscape menu', skip: skip, (t) async {
    setScreen(t, landscapeSize);
    await t.pumpWidget(phone(demo()));
    await login(t, 'S101');
    await tapText(t, 'New dine-in order');
    await tapText(t, 'T01 · Available');
    await tapText(t, 'Continue to menu');
    await quickAdd(t, 'Fries');
    await clearSearch(t);
    await shot(t, '15-landscape');
  });

  testWidgets('SaaS screens', skip: skip, (t) async {
    setScreen(t, phoneSize);
    await walkSaasScreens(t, (name) => shot(t, name));
  });

  testWidgets('Phone on its side with large text', skip: skip, (t) async {
    setScreen(t, const Size(858, 390));
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final repo = demo();
    await t.pumpWidget(phone(repo));
    await shot(t, '24-landscape-login');
    await login(t, 'S101');
    await shot(t, '25-landscape-home');
    await tapText(t, 'Takeaway');
    await shot(t, '26-landscape-menu');
    await t.pumpWidget(phone(repo));
    await login(t, 'K101');
    await shot(t, '27-landscape-kitchen');
    await t.pumpWidget(phone(repo));
    await login(t, 'O301');
    await shot(t, '28-landscape-admin');
  });
}
