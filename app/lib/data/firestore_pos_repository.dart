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
  final bool _cacheFirst;
  final bool _sampleOrders;
  final DateTime Function()? _clock;

  @override
  final String sessionId = MockPosRepository.newSessionId();

  late MockPosRepository _engine;
  bool _disposed = false;
  String? _lastJson;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  final ValueNotifier<SyncIssue> _syncIssue = ValueNotifier<SyncIssue>(SyncIssue.none);
  final ValueNotifier<int> _presenceRevision = ValueNotifier<int>(0);
  Map<String, SignedInSession> _presence = const {};
  Timer? _offlineTimer;
  Timer? _stuckTimer;
  int _pendingWrites = 0;
  bool _offline = false;
  bool _stuck = false;

  /// Reading only from the phone's cache this long means the server cannot be reached.
  static const offlineAfter = Duration(seconds: 4);

  /// A write still waiting on the network after this is reported as stuck.
  static const stuckAfter = Duration(seconds: 6);

  FirestorePosRepository(
    this._db, {
    String path = 'punchit/state',
    bool allowDemoData = false,
    bool? cacheFirst,
    bool sampleOrders = true,
    DateTime Function()? clock,
  })  : _doc = _db.doc(path),
        _allowDemoData = allowDemoData,
        _cacheFirst = cacheFirst ?? allowDemoData,
        _sampleOrders = sampleOrders,
        _clock = clock;

  @override
  Listenable get changes => _revision;

  @override
  bool get syncsAcrossDevices => true;

  @override
  ValueListenable<SyncIssue> get syncIssue => _syncIssue;

  @override
  Listenable get presenceChanges => _presenceRevision;

  DateTime _now() => _clock?.call() ?? DateTime.now();

  Future<void> start() async {
    if (_disposed) throw StateError('Repository is closed.');
    if (_sub != null) return;

    final options = GetOptions(
      source: _cacheFirst ? Source.serverAndCache : Source.server,
    );
    // The app's own workspace opens from the device cache when it has one; the
    // listener below then brings the server copy.
    DocumentSnapshot<Map<String, dynamic>>? cached;
    if (_cacheFirst) {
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
    _usePresence(state.data());
    _sub = _doc.snapshots(includeMetadataChanges: true).listen(
      (snapshot) {
        _watchConnection(snapshot.metadata.isFromCache);
        _usePresence(snapshot.data());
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
    _offlineTimer?.cancel();
    _stuckTimer?.cancel();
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

  void _watchConnection(bool fromCache) {
    if (_disposed) return;
    if (!fromCache) {
      _offlineTimer?.cancel();
      _offlineTimer = null;
      _offline = false;
      _showIssue();
    } else if (!_offline) {
      // A cached snapshot also comes right before the server's one; wait before warning.
      _offlineTimer ??= Timer(offlineAfter, () {
        _offlineTimer = null;
        _offline = true;
        _showIssue();
      });
    }
  }

  void _showIssue() {
    if (_disposed) return;
    _syncIssue.value = _stuck
        ? SyncIssue.stuck
        : _offline
            ? SyncIssue.offline
            : SyncIssue.none;
  }

  void _usePresence(Map<String, dynamic>? data) {
    final raw = data?['presence'];
    final next = <String, SignedInSession>{};
    if (raw is Map) {
      for (final entry in raw.entries) {
        try {
          next['${entry.key}'] = SignedInSession.fromJson(Map<String, dynamic>.from(entry.value as Map));
        } catch (_) {
          // Skip an entry this version cannot read.
        }
      }
    }
    if (mapEquals(_sessionKeys(next), _sessionKeys(_presence))) return;
    _presence = next;
    _presenceRevision.value++;
  }

  static Map<String, String> _sessionKeys(Map<String, SignedInSession> m) =>
      {for (final e in m.entries) e.key: '${e.value.staffId}|${e.value.lastSeen.toIso8601String()}'};

  /// Presence lives beside the workspace JSON, so a heartbeat never rewrites orders.
  Future<void> _updatePresence(Map<String, Object?> fields) async {
    try {
      // Offline, the update waits in the phone's queue; do not block the screen on it.
      await _doc.update(fields).timeout(const Duration(seconds: 5));
    } catch (_) {
      // The next heartbeat tries again.
    }
  }

  @override
  Future<void> reportSignedIn(Staff staff) async {
    final now = _now();
    final previous = _presence[sessionId];
    final mine = SignedInSession(
      session: sessionId,
      staffId: staff.id,
      staffName: staff.name,
      employeeCode: staff.employeeCode,
      role: staff.role,
      signedInAt: previous != null && previous.staffId == staff.id ? previous.signedInAt : now,
      lastSeen: now,
    );
    _usePresence({
      'presence': {
        for (final e in _presence.entries) e.key: e.value.toJson(),
        sessionId: mine.toJson(),
      },
    });
    await _updatePresence({
      'presence.$sessionId': mine.toJson(),
      // Devices that went away long ago are cleared so the list stays small.
      for (final e in _presence.entries)
        if (e.key != sessionId && now.difference(e.value.lastSeen) > const Duration(hours: 12))
          'presence.${e.key}': FieldValue.delete(),
    });
  }

  @override
  Future<void> reportSignedOut() async {
    if (_presence.containsKey(sessionId)) {
      _usePresence({
        'presence': {
          for (final e in _presence.entries)
            if (e.key != sessionId) e.key: e.value.toJson(),
        },
      });
    }
    await _updatePresence({'presence.$sessionId': FieldValue.delete()});
  }

  @override
  Future<List<SignedInSession>> getSignedInStaff() async =>
      MockPosRepository.liveSessions(_presence.values, _now());

  Future<T> _write<T>(Future<T> Function(MockPosRepository engine) op) async {
    _pendingWrites++;
    _stuckTimer ??= Timer(stuckAfter, () {
      _stuck = true;
      _showIssue();
    });
    try {
      return await _runWrite(op);
    } finally {
      _pendingWrites--;
      if (_pendingWrites == 0) {
        _stuckTimer?.cancel();
        _stuckTimer = null;
        _stuck = false;
        _showIssue();
      }
    }
  }

  Future<T> _runWrite<T>(Future<T> Function(MockPosRepository engine) op) async {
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
      if (e.code == 'unavailable') {
        _offline = true;
        throw Exception('No internet. The order was not sent. Check the connection and try again.');
      }
      if (e.code == 'permission-denied') {
        throw Exception('This restaurant has no access right now. Ask the owner to check the PunchIt subscription.');
      }
      throw Exception('Could not sync data (${e.code}). Try again.');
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
      throw Exception('Could not reset (${e.code}). Try again.');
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
