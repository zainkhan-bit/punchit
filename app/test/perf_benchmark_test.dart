// Measures, does not judge: prints numbers for the speed report. Run alone with
// `flutter test test/perf_benchmark_test.dart` (debug/JIT, so slower than a release build).
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:punchit_app/data/firestore_pos_repository.dart';
import 'package:punchit_app/data/local_store.dart';
import 'package:punchit_app/data/mock_pos_repository.dart';
import 'package:punchit_app/models/models.dart';

import 'server_flow_test.dart' show login, phone, tapText;

import 'sizes_helper.dart';

/// Demo workspace JSON with [n] orders (copies of the demo orders with new ids).
String workspaceWith(int n) {
  final json = jsonDecode(MockPosRepository(latency: Duration.zero).exportJson()) as Map<String, dynamic>;
  final demo = (json['orders'] as List).cast<Map<String, dynamic>>();
  json['orders'] = [
    for (var i = 0; i < n; i++) {...demo[i % demo.length], 'id': 5000 + i},
  ];
  json['next_order_id'] = 5000 + n;
  return jsonEncode(json);
}

int ms(Stopwatch s) => s.elapsedMicroseconds ~/ 1000;

void report(String line) {
  // ignore: avoid_print
  print('PERF $line');
}

void main() {
  for (final n in [50, 300, 1000]) {
    test('Workspace JSON with $n orders', () async {
      final json = workspaceWith(n);
      // Warm up the JIT once so the numbers are steadier.
      MockPosRepository(latency: Duration.zero, store: MemoryStore(json)).exportJson();

      final decode = Stopwatch()..start();
      final repo = MockPosRepository(latency: Duration.zero, store: MemoryStore(json));
      decode.stop();
      final encode = Stopwatch()..start();
      repo.exportJson();
      encode.stop();
      expect((await repo.getOrders()).length, n);

      final db = FakeFirebaseFirestore();
      await db.doc('punchit/state').set({'json': json});
      final fs = FirestorePosRepository(db, allowDemoData: true);
      addTearDown(fs.dispose);
      await fs.start();
      var notifies = 0;
      fs.changes.addListener(() => notifies++);
      final fries = (await fs.getMenuItems()).firstWhere((i) => i.name == 'Fries');
      final place = Stopwatch()..start();
      final id = await fs.placeOrder(
          type: OrderType.takeaway, serverId: 1, items: [CartItem(item: fries, size: fries.defaultSize, modifiers: [])]);
      place.stop();
      final status = Stopwatch()..start();
      await fs.updateKitchenStatus(id, 1, KitchenStatus.preparing, actorId: 4);
      status.stop();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      report('orders=$n json=${(json.length / 1024).round()}KB decode=${ms(decode)}ms '
          'encode=${ms(encode)}ms firestore placeOrder=${ms(place)}ms '
          'statusChange=${ms(status)}ms changeNotifications=$notifies');
    });
  }

  testWidgets('Rebuilds for one quick add on the menu', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(phone(MockPosRepository(latency: Duration.zero)));
    await login(t, 'S101');
    await tapText(t, 'Takeaway');
    var rebuilt = 0;
    debugOnRebuildDirtyWidget = (e, builtOnce) => rebuilt++;
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final add = find.descendant(
      of: find.ancestor(of: find.text('Fries'), matching: find.byType(Row)).last,
      matching: find.byTooltip('Add'),
    );
    await t.tap(add);
    final frame = Stopwatch()..start();
    await t.pump();
    frame.stop();
    await t.pumpAndSettle();
    debugOnRebuildDirtyWidget = null;
    var total = 0;
    void count(Element e) {
      total++;
      e.visitChildren(count);
    }
    t.binding.rootElement!.visitChildren(count);
    report('menu quickAdd rebuiltElements=$rebuilt of $total firstFrame=${frame.elapsedMicroseconds / 1000}ms');
  });
}
