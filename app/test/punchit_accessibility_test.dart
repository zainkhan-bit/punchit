import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/main.dart';
import 'package:punchit_app/providers/order_provider.dart';

void main() {
  testWidgets('App defaults to light even when the system is dark', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const PunchItApp(home: Scaffold(body: Text('Theme probe'))));
    final context = tester.element(find.text('Theme probe'));
    expect(Theme.of(context).brightness, Brightness.light);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Sign-in accessibility in ${brightness.name} mode', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 820);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<PosRepository>(create: (_) => MockPosRepository()),
            ChangeNotifierProvider(create: (_) => OrderProvider()),
          ],
          child: const PunchItApp(themeMode: ThemeMode.system),
        ));
        await tester.pumpAndSettle();

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        semantics.dispose();
      }
    });
  }
}
