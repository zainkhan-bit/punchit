import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';

import 'server_flow_test.dart' show phone;

const portrait = Size(360, 800);
const landscape = Size(800, 360);

void setScreen(WidgetTester t, Size size) {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Width the screens inside the app see.
double innerWidth(WidgetTester t) =>
    MediaQuery.sizeOf(t.element(find.text('Welcome back'))).width;

void main() {
  group('Frame', () {
    testWidgets('Android landscape: frame nahi, poori screen', (t) async {
      setScreen(t, landscape);
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await t.pumpAndSettle();
      expect(innerWidth(t), 800);
      expect(t.getSize(find.byType(Scaffold).first).width, 800);
    });

    testWidgets('Desktop/web 800 width: 480 frame, andar MediaQuery width 480', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      setScreen(t, const Size(800, 700));
      await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(Scaffold).first).width, 480);
      expect(innerWidth(t), 480);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
