import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:punchit_app/data/mock_pos_repository.dart';

import 'server_flow_test.dart' show login, phone;

const _server = ['Dashboard Overview', 'POS Order Punching', 'Tables & Floor Layout', 'Active & Paid Orders'];
const _kitchen = 'Kitchen Display Queue';

Future<void> openDrawer(WidgetTester t, String employee) async {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
  await login(t, employee);
  t.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
  await t.pumpAndSettle();
}

void main() {
  group('Drawer', () {
    testWidgets('Server ke drawer mein Kitchen queue nahi', (t) async {
      await openDrawer(t, 'S101');
      for (final label in _server) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text(_kitchen), findsNothing);
      expect(find.text('MANAGEMENT'), findsNothing);
    });

    testWidgets('Kitchen ke drawer mein sirf Kitchen queue', (t) async {
      await openDrawer(t, 'K101');
      expect(find.text(_kitchen), findsOneWidget);
      for (final label in _server) {
        expect(find.text(label), findsNothing, reason: label);
      }
      expect(find.text('MANAGEMENT'), findsNothing);
    });

    testWidgets('Manager aur Owner ko sab kuch', (t) async {
      for (final id in ['M201', 'O301']) {
        await openDrawer(t, id);
        for (final label in [..._server, _kitchen, 'MANAGEMENT']) {
          expect(find.text(label), findsOneWidget, reason: '$id $label');
        }
      }
    });
  });
}
