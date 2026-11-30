import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/main.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';

Widget buildApp({PosRepository? repository}) => MultiProvider(
  providers: [
    Provider<PosRepository>(create: (_) => repository ?? MockPosRepository()),
    ChangeNotifierProvider(create: (_) => OrderProvider()),
  ],
  child: const PunchItApp(),
);

void main() {
  testWidgets('App login screen pe khulti hai', (tester) async {
    await tester.pumpWidget(buildApp());
    expect(find.text('punchit.'), findsOneWidget);
    expect(find.text('Employee ID'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Server login karke Home pe jata hai', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 892 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildApp());
    await tester.enterText(find.byType(TextFormField).at(0), 'S101');
    await tester.enterText(find.byType(TextFormField).at(1), '1234');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Ali'), findsOneWidget);
    expect(find.text('Ready for the rush?'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('Login fits ${brightness.name} at $width with keyboard', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(buildApp());
        final code = find.byType(TextFormField).at(0);
        final pin = find.byType(TextFormField).at(1);
        await tester.enterText(code, 'employee');
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(find.byType(EditableText).at(1)).focusNode.hasFocus, isTrue);

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        await tester.ensureVisible(pin);
        expect(tester.getSize(find.byTooltip('PIN dikhao')).width, greaterThanOrEqualTo(48));
        final submit = find.widgetWithText(FilledButton, 'Sign in');
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        expect(tester.getSize(submit).height, greaterThanOrEqualTo(48));
        expect(submit.hitTestable(), findsOneWidget);
        expect(find.textContaining('Demo PIN'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Login rejects invalid input and handles repository retries', (
    tester,
  ) async {
    final repository = _ControlledLoginRepository();
    await tester.pumpWidget(buildApp(repository: repository));
    final submit = find.text('Sign in');
    final code = find.byType(TextFormField).at(0);
    final pin = find.byType(TextFormField).at(1);

    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Enter your employee ID.'), findsOneWidget);

    await tester.enterText(code, 'employee');
    await tester.enterText(pin, '12');
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Enter a four-digit PIN.'), findsOneWidget);
    expect(repository.attempts, 0);

    await tester.enterText(pin, '3456');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    // Trigger the old, still-rendered CTA before the next frame.
    await tester.tap(submit);
    await tester.pump();
    expect(repository.attempts, 1);

    repository.response.completeError(StateError('Internal repository detail'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to sign in right now. Try again.'), findsOneWidget);
    expect(find.textContaining('Internal repository detail'), findsNothing);

    repository.response = Completer<Staff?>();
    await tester.tap(submit);
    await tester.pump();
    expect(repository.attempts, 2);
    repository.response.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Employee ID or PIN is incorrect.'), findsOneWidget);
    final pinInput = tester.widget<EditableText>(find.byType(EditableText).at(1));
    expect(pinInput.controller.text, isEmpty);
  });
}

class _ControlledLoginRepository extends MockPosRepository {
  Completer<Staff?> response = Completer<Staff?>();
  int attempts = 0;

  @override
  Future<Staff?> login(String employeeCode, String pin) {
    attempts++;
    return response.future;
  }
}
