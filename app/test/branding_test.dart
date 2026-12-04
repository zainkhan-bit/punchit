import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/data/pos_repository.dart';
import 'package:punchit_app/main.dart';

import 'rotation_test.dart' show landscape, portrait, setScreen;
import 'server_flow_test.dart' show login, phone;

const credits = 'Developed by M. Zain Khan & Sameer Abdullah';

Finder logo() => find.byWidgetPredicate(
    (w) => w is Image && w.image is ResizeImage &&
        ((w.image as ResizeImage).imageProvider as AssetImage).assetName == 'assets/branding/logo.png');

void main() {
  for (final (name, size) in [('portrait', portrait), ('landscape', landscape)]) {
    testWidgets('Login pe logo aur credits, $name mein overflow nahi', (t) async {
      setScreen(t, size);
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await t.pumpAndSettle();
      expect(logo(), findsOneWidget);
      await t.scrollUntilVisible(find.text(credits), 100,
          scrollable: find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
      expect(find.text(credits), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Drawer ke neeche credits, $name', (t) async {
      setScreen(t, size);
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await login(t, 'M201');
      t.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await t.pumpAndSettle();
      expect(find.text(credits), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Startup pe logo aur app ka naam PunchIt', (t) async {
    setScreen(t, portrait);
    final pending = Completer<PosRepository>();
    await t.pumpWidget(WorkspaceStartup(open: () => pending.future));
    await t.pump();
    expect(logo(), findsOneWidget);
    expect(t.widget<MaterialApp>(find.byType(MaterialApp)).title, 'PunchIt');
  });
}
