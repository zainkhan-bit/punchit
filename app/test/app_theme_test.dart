import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/core/app_theme.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('$mode controls fit at $width logical pixels', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 700);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(AppDimensions.screenPadding),
              children: [
                const TextField(decoration: InputDecoration(labelText: 'Field')),
                ElevatedButton(onPressed: () {}, child: const Text('Continue')),
                FilledButton(onPressed: () {}, child: const Text('Confirm')),
                OutlinedButton(onPressed: () {}, child: const Text('Cancel')),
                TextButton(onPressed: () {}, child: const Text('Back')),
              ],
            ),
          ),
        ));

        final theme = Theme.of(tester.element(find.byType(Scaffold)));
        final isDark = mode == ThemeMode.dark;
        expect(theme.scaffoldBackgroundColor,
            isDark ? AppColors.darkBackground : AppColors.background);
        expect(theme.colorScheme.surface,
            isDark ? AppColors.darkCard : AppColors.card);
        expect(theme.colorScheme.onSurface,
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary);

        for (final label in ['Continue', 'Confirm', 'Cancel', 'Back']) {
          final button = find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
          );
          final size = tester.getSize(button);
          expect(size.height, greaterThanOrEqualTo(AppDimensions.minTouchTarget));
          expect(size.width, lessThanOrEqualTo(width));
        }

        await tester.enterText(find.byType(TextField), 'Order 12');
        await tester.pump();
        expect(tester.testTextInput.isVisible, isTrue);
        expect(find.text('Order 12'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
