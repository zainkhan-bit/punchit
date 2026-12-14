import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'local_store.dart';
import 'mock_pos_repository.dart';
import 'pos_repository.dart';

class FirestorePosRepository implements PosRepository {
  final FirebaseFirestore _db;
  final DocumentReference<Map<String, dynamic>> _doc;
  final bool _allowDemoData;
  final bool _sampleOrders;
  final DateTime Function()? _clock;

  @override
  final String sessionId = MockPosRepository.newSessionId();

  late MockPosRepository _engine;
  bool _disposed = false;
  String? _lastJson;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  FirestorePosRepository(
    this._db, {
    String path = 'punchit/state',
    bool allowDemoData = false,
    bool sampleOrders = true,
    DateTime Function()? clock,
  })  : _doc = _db.doc(path),
        _allowDemoData = allowDemoData,
        _sampleOrders = sampleOrders,
        _clock = clock;

  @override
  Listenable get changes => _revision;

  @override
  bool get syncsAcrossDevices => true;

  Future<void> start() async {
    if (_disposed) throw StateError('Repository is closed.');
    if (_sub != null) return;

    final options = GetOptions(
      source: _allowDemoData ? Source.serverAndCache : Source.server,
    );
    // The app's own workspace opens from the device cache when it has one; the
    // listener below then brings the server copy.
    DocumentSnapshot<Map<String, dynamic>>? cached;
    if (_allowDemoData) {
      try {
        cached = await _doc.get(const GetOptions(source: Source.cache));
      } on FirebaseException {
        // Nothing cached yet (first launch): read from the server.
      }
    }
    final cachedJson = cached?.data()?['json'];
    var state = cachedJson is String && cachedJson.trim().isNotEmpty ? cached! : await _doc.get(options);
    if (_disposed) return;

    if (_allowDemoData && state.data()?['json'] == null) {
      await _db.runTransaction((tx) async {
        final snapshot = await tx.get(_doc);
        if (!_disposed && snapshot.data()?['json'] == null) {
          final demo = MockPosRepository(latency: Duration.zero, sampleOrders: _sampleOrders).exportJson();
          tx.set(_doc, _payload(demo));
        }
      });
      state = await _doc.get(options);
    }
    if (_disposed || _sub != null) return;

    _useJson(_readState(state));
    _sub = _doc.snapshots().listen(
      (snapshot) {
        try {
          _useJson(_readState(snapshot));
        } on StateError {
          // Keep the last valid state. Transactions still require valid data.
        }
      },
      onError: (Object error) {
        // Keep the last valid state. Firestore enforces authorization on writes.
      },
    );
  }

  Future<void> dispose() async {
    _disposed = true;
    await _sub?.cancel();
    _sub = null;
  }

  Map<String, dynamic> _payload(String json) => {
        'json': json,
        'updated_at': FieldValue.serverTimestamp(),
      };

  static String _readState(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final json = snapshot.data()?['json'];
    if (json is! String || json.trim().isEmpty) {
      throw StateError('Workspace data is missing or invalid.');
    }
    return json;
  }

  MockPosRepository _restoreEngine(MemoryStore store) {
    final engine = MockPosRepository(
      store: store,
      latency: Duration.zero,
      sessionId: sessionId,
      clock: _clock,
    );
    // The local engine clears the store when restoration fails.
    if (store.read() == null) {
      throw StateError('Workspace data is invalid.');
    }
    return engine;
  }

  void _useJson(String json) {
    if (_disposed || json == _lastJson) return;
    _engine = _restoreEngine(MemoryStore(json));
    _lastJson = json;
    _revision.value++;
  }

  Future<T> _write<T>(Future<T> Function(MockPosRepository engine) op) async {
    late T result;
    Object? failure;
    String? written;
    MockPosRepository? writtenEngine;
    try {
      await _db.runTransaction((tx) async {
        failure = null;
        written = null;
        writtenEngine = null;
        final snap = await tx.get(_doc);
        final before = _readState(snap);
        final store = MemoryStore(before);
        final engine = _restoreEngine(store);
        try {
          result = await op(engine);
        } catch (e) {
          failure = e;
          return;
        }
        final after = store.read();
        if (after != null && after != before) {
          tx.set(_doc, _payload(after));
          written = after;
          writtenEngine = engine;
        }
      });
    } on FirebaseException catch (e) {
      throw Exception(e.code == 'unavailable'
          ? 'Internet nahi hai. Connection check kar ke dobara koshish karein.'
          : 'Data sync nahi hua (${e.code}). Dobara koshish karein.');
    }
    if (failure != null) throw failure!;
    // The engine already holds the written state; decoding the JSON again costs as much as the write.
    if (written != null && !_disposed && written != _lastJson) {
      _engine = writtenEngine!;
      _lastJson = written;
      _revision.value++;
    }
    return result;
  }

  @override
  Future<void> resetDemoData() async {
    if (!_allowDemoData) throw StateError('Demo reset is unavailable.');
    final fresh = MockPosRepository(latency: Duration.zero, sampleOrders: _sampleOrders).exportJson();
    try {
      await _db.runTransaction((tx) async {
        await tx.get(_doc);
        tx.set(_doc, _payload(fresh));
      });
    } on FirebaseException catch (e) {
      throw Exception('Reset nahi hua (${e.code}). Dobara koshish karein.');
    }
    _useJson(fresh);
  }

  @override
  Future<Staff?> login(String employeeCode, String pin) => _engine.login(employeeCode, pin);

  @override
  Future<List<MenuCategory>> getCategories() => _engine.getCategories();

  @override
  Future<List<MenuItem>> getMenuItems() => _engine.getMenuItems();

  @override
  Future<List<Hall>> getHalls() => _engine.getHalls();

  @override
  Future<List<DiningTable>> getTables(int hallId) => _engine.getTables(hallId);

  @override
  Future<List<Staff>> getServers() => _engine.getServers();

  @override
  Future<int> placeOrder({
    required OrderType type,
    int? tableId,
    required int serverId,
    String? customerName,
    String? customerPhone,
    required List<CartItem> items,
  }) =>
      _write((e) => e.placeOrder(
            type: type,
            tableId: tableId,
            serverId: serverId,
            customerName: customerName,
            customerPhone: customerPhone,
            items: items,
          ));

  @override
  Future<int> addItems(int orderId, List<CartItem> items, {required int actorId}) =>
      _write((e) => e.addItems(orderId, items, actorId: actorId));

  @override
  Future<void> voidItem(int orderId, int lineId,
          {required int approverId, required String reason, int? quantity}) =>
      _write((e) => e.voidItem(orderId, lineId,
          approverId: approverId, reason: reason, quantity: quantity));

  @override
  Future<void> cancelOrder(int orderId, {required int approverId, required String reason}) =>
      _write((e) => e.cancelOrder(orderId, approverId: approverId, reason: reason));

  @override
  Future<OrderLock> lockOrder(int orderId, {required int staffId}) =>
      _write((e) => e.lockOrder(orderId, staffId: staffId));

  @override
  Future<void> releaseOrder(int orderId) => _write((e) => e.releaseOrder(orderId));

  @override
  Future<void> forceUnlockOrder(int orderId, {required int actorId}) =>
      _write((e) => e.forceUnlockOrder(orderId, actorId: actorId));

  @override
  Future<void> assignTable(int orderId, int tableId, {required int actorId}) =>
      _write((e) => e.assignTable(orderId, tableId, actorId: actorId));

  @override
  Future<void> reorderTables(int hallId, List<int> tableIds, {required int actorId}) =>
      _write((e) => e.reorderTables(hallId, tableIds, actorId: actorId));

  @override
  Future<AppSettings> getSettings() => _engine.getSettings();

  @override
  Future<List<PlacedOrder>> getOrders({bool activeOnly = false}) =>
      _engine.getOrders(activeOnly: activeOnly);

  @override
  Future<void> updateKitchenStatus(int orderId, int batch, KitchenStatus status, {required int actorId}) =>
      _write((e) => e.updateKitchenStatus(orderId, batch, status, actorId: actorId));

  @override
  Future<PlacedOrder> payOrder({
    required int orderId,
    required PaymentMethod method,
    double discount = 0,
    required double amountReceived,
    String reference = '',
  }) =>
      _write((e) => e.payOrder(
            orderId: orderId,
            method: method,
            discount: discount,
            amountReceived: amountReceived,
            reference: reference,
          ));

  @override
  Future<List<PaymentMethod>> getPaymentMethods() => _engine.getPaymentMethods();

  @override
  Future<MenuCategory> saveCategory(MenuCategory category) =>
      _write((e) => e.saveCategory(category));

  @override
  Future<void> deleteCategory(int id) => _write((e) => e.deleteCategory(id));

  @override
  Future<MenuItem> saveMenuItem(MenuItem item) => _write((e) => e.saveMenuItem(item));

  @override
  Future<void> deleteMenuItem(int id) => _write((e) => e.deleteMenuItem(id));

  @override
  Future<List<ModifierGroup>> getModifierGroups() => _engine.getModifierGroups();

  @override
  Future<ModifierGroup> saveModifierGroup(ModifierGroup group) =>
      _write((e) => e.saveModifierGroup(group));

  @override
  Future<void> deleteModifierGroup(int id) => _write((e) => e.deleteModifierGroup(id));

  @override
  Future<List<Station>> getStations() => _engine.getStations();

  @override
  Future<Station> saveStation(Station station) => _write((e) => e.saveStation(station));

  @override
  Future<void> deleteStation(int id) => _write((e) => e.deleteStation(id));

  @override
  Future<Hall> saveHall(Hall hall) => _write((e) => e.saveHall(hall));

  @override
  Future<void> deleteHall(int id) => _write((e) => e.deleteHall(id));

  @override
  Future<DiningTable> saveTable(DiningTable table) => _write((e) => e.saveTable(table));

  @override
  Future<void> deleteTable(int id) => _write((e) => e.deleteTable(id));

  @override
  Future<List<Staff>> getAllStaff() => _engine.getAllStaff();

  @override
  Future<Staff> saveStaff(Staff staff, {String? newPin}) =>
      _write((e) => e.saveStaff(staff, newPin: newPin));

  @override
  Future<PaymentMethod> savePaymentMethod(PaymentMethod method) =>
      _write((e) => e.savePaymentMethod(method));

  @override
  Future<void> deletePaymentMethod(int id) => _write((e) => e.deletePaymentMethod(id));

  @override
  Future<AppSettings> saveSettings(AppSettings settings) =>
      _write((e) => e.saveSettings(settings));
}
