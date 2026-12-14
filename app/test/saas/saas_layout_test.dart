import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'saas_screens.dart';

void main() {
  for (final size in const [Size(320, 640), Size(800, 360), Size(1024, 768)]) {
    testWidgets('SaaS screens fit ${size.width.toInt()}×${size.height.toInt()} without overflow', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = size.width == 320 ? 1.3 : 1.0;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final seen = <String>[];
      await walkSaasScreens(t, (name) async => seen.add(name));
      expect(seen, hasLength(7));
    });
  }
}
