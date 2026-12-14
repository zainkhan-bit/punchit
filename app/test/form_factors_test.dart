import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/core/layout.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';

import 'server_flow_test.dart' show phone, tap, tapText;

/// Every main screen of each role must fit without overflow on each kind of screen.
const screens = {
  'small phone, large text': (Size(360, 640), 1.3),
  'phone on its side, large text': (Size(780, 360), 1.3),
  'big phone on its side': (Size(915, 412), 1.0),
  'tablet': (Size(1024, 768), 1.0),
  'tablet upright': (Size(800, 1280), 1.0),
  'desktop': (Size(1440, 900), 1.0),
};

/// Signs in, scrolling to the fields first on short screens.
Future<void> login(WidgetTester t, String id) async {
  Future<void> fill(String label, String text) async {
    final field = find.widgetWithText(TextFormField, label);
    if (field.evaluate().isEmpty) {
      await t.scrollUntilVisible(field, 100, scrollable: find.byType(Scrollable).first);
    }
    await t.ensureVisible(field);
    await t.enterText(field, text);
  }

  await fill('Employee ID', id);
  await fill('Security PIN', '1234');
  final signIn = find.text('Sign in');
  await t.ensureVisible(signIn);
  await tapText(t, 'Sign in');
}

void main() {
  test('form factor from the screen size', () {
    expect(formFactorFor(const Size(390, 844)), FormFactor.phone);
    expect(formFactorFor(const Size(844, 390)), FormFactor.phoneLandscape);
    expect(formFactorFor(const Size(1024, 768)), FormFactor.tablet);
    expect(formFactorFor(const Size(800, 1280)), FormFactor.tablet);
    expect(formFactorFor(const Size(1440, 900)), FormFactor.desktop);
  });

  for (final entry in screens.entries) {
    final (size, scale) = entry.value;
    testWidgets('${entry.key}: every role\'s tabs fit', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = MockPosRepository(latency: Duration.zero);

      Future<void> visitTabs(List<String> tabs) async {
        for (final tab in tabs) {
          final f = find.text(tab);
          if (f.evaluate().isEmpty) continue;
          await tap(t, f.last);
        }
      }

      await t.pumpWidget(phone(repo));
      await login(t, 'S101');
      expect(find.text('New dine-in order'), findsOneWidget);
      await visitTabs(['Orders', 'Tables', 'Home']);
      await tapText(t, 'Takeaway');
      expect(find.text('Search menu'), findsOneWidget);

      await t.pumpWidget(phone(repo));
      await login(t, 'K101');
      await visitTabs(['Ready', 'History', 'Queue']);

      await t.pumpWidget(phone(repo));
      await login(t, 'O301');
      expect(find.text('Restaurant overview'), findsOneWidget);
      await visitTabs(['Menu', 'Reports', 'Settings', 'Home']);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a phone on its side uses the slim bottom bar; upright uses the normal one', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = MockPosRepository(latency: Duration.zero);
    t.view.physicalSize = const Size(844, 390);
    await t.pumpWidget(phone(repo));
    await login(t, 'S101');
    expect(find.byKey(const ValueKey('nav-Orders')), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    t.view.physicalSize = const Size(390, 844);
    await t.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
