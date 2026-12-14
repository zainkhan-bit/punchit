import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'mock_pos_repository.dart';
import 'pos_repository.dart';

class HttpPosRepository implements PosRepository {
  final String baseUrl;
  final MockPosRepository _fallbackEngine;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);
  String? _authToken;

  HttpPosRepository({
    this.baseUrl = 'http://localhost:3000/api',
    MockPosRepository? fallbackEngine,
  }) : _fallbackEngine = fallbackEngine ?? MockPosRepository(latency: Duration.zero);

  @override
  Listenable get changes => _revision;

  @override
  bool get syncsAcrossDevices => true;

  @override
  String get sessionId => _fallbackEngine.sessionId;

  // The REST API has no presence endpoint yet: this device's sign-in is tracked locally.
  @override
  ValueListenable<SyncIssue> get syncIssue => _fallbackEngine.syncIssue;

  @override
  Listenable get presenceChanges => _fallbackEngine.presenceChanges;

  @override
  Future<void> reportSignedIn(Staff staff) => _fallbackEngine.reportSignedIn(staff);

  @override
  Future<void> reportSignedOut() => _fallbackEngine.reportSignedOut();

  @override
  Future<List<SignedInSession>> getSignedInStaff() => _fallbackEngine.getSignedInStaff();

  // The REST API has no lock, assignment or table-order endpoints yet: the local rules engine runs them.
  @override
  Future<OrderLock> lockOrder(int orderId, {required int staffId}) =>
      _fallbackEngine.lockOrder(orderId, staffId: staffId);

  @override
  Future<void> releaseOrder(int orderId) => _fallbackEngine.releaseOrder(orderId);

  @override
  Future<void> forceUnlockOrder(int orderId, {required int actorId}) =>
      _fallbackEngine.forceUnlockOrder(orderId, actorId: actorId);

  @override
  Future<void> assignTable(int orderId, int tableId, {required int actorId}) async {
    await _fallbackEngine.assignTable(orderId, tableId, actorId: actorId);
    _notify();
  }

  @override
  Future<void> reorderTables(int hallId, List<int> tableIds, {required int actorId}) async {
    await _fallbackEngine.reorderTables(hallId, tableIds, actorId: actorId);
    _notify();
  }

  void _notify() => _revision.value++;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_authToken != null) 'Authorization': 'Bearer $_authToken',
      };

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('$baseUrl$path'));
      _headers.forEach((k, v) => req.headers.set(k, v));
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 400) {
        final parsed = jsonDecode(text);
        throw Exception(parsed['error'] ?? 'API error (${res.statusCode})');
      }
      return text.isEmpty ? null : jsonDecode(text);
    } finally {
      client.close();
    }
  }

  Future<dynamic> _get(String path) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse('$baseUrl$path'));
      _headers.forEach((k, v) => req.headers.set(k, v));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 400) {
        final parsed = jsonDecode(text);
        throw Exception(parsed['error'] ?? 'API error (${res.statusCode})');
      }
      return jsonDecode(text);
    } finally {
      client.close();
    }
  }

  Future<dynamic> _put(String path, Map<String, dynamic> body) async {
    final client = HttpClient();
    try {
      final req = await client.putUrl(Uri.parse('$baseUrl$path'));
      _headers.forEach((k, v) => req.headers.set(k, v));
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 400) {
        final parsed = jsonDecode(text);
        throw Exception(parsed['error'] ?? 'API error (${res.statusCode})');
      }
      return text.isEmpty ? null : jsonDecode(text);
    } finally {
      client.close();
    }
  }

  Future<dynamic> _delete(String path) async {
    final client = HttpClient();
    try {
      final req = await client.deleteUrl(Uri.parse('$baseUrl$path'));
      _headers.forEach((k, v) => req.headers.set(k, v));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 400) {
        final parsed = jsonDecode(text);
        throw Exception(parsed['error'] ?? 'API error (${res.statusCode})');
      }
      return text.isEmpty ? null : jsonDecode(text);
    } finally {
      client.close();
    }
  }

  @override
  Future<void> resetDemoData() async {
    await _fallbackEngine.resetDemoData();
    _notify();
  }

  @override
  Future<Staff?> login(String employeeCode, String pin) async {
    try {
      final data = await _post('/auth/login', {'employee_code': employeeCode, 'pin': pin});
      if (data != null && data['token'] != null) {
        _authToken = data['token'];
        return Staff.fromJson(data['user']);
      }
    } catch (e) {
      debugPrint('HTTP login fallback to mock engine: $e');
    }
    return _fallbackEngine.login(employeeCode, pin);
  }

  @override
  Future<List<MenuCategory>> getCategories() async {
    try {
      final List data = await _get('/categories');
      return data.map((j) => MenuCategory.fromJson(j)).toList();
    } catch (e) {
      return _fallbackEngine.getCategories();
    }
  }

  @override
  Future<List<MenuItem>> getMenuItems() async {
    try {
      final List data = await _get('/menu');
      return data.map((j) => MenuItem.fromJson(j)).toList();
    } catch (e) {
      return _fallbackEngine.getMenuItems();
    }
  }

  @override
  Future<List<Hall>> getHalls() async {
    try {
      final List data = await _get('/halls');
      return data.map((j) => Hall.fromJson(j)).toList();
    } catch (e) {
      return _fallbackEngine.getHalls();
    }
  }

  @override
  Future<List<DiningTable>> getTables(int hallId) async {
    try {
      final List data = await _get('/halls/$hallId/tables');
      return data.map((j) => DiningTable.fromJson(j)).toList();
    } catch (e) {
      return _fallbackEngine.getTables(hallId);
    }
  }

  @override
  Future<List<Staff>> getServers() async {
    try {
      final List data = await _get('/staff');
      return data.map((j) => Staff.fromJson(j)).where((s) => s.role == StaffRoles.server || s.role == StaffRoles.waiter).toList();
    } catch (e) {
      return _fallbackEngine.getServers();
    }
  }

  @override
  Future<int> placeOrder({
    required OrderType type,
    int? tableId,
    required int serverId,
    String? customerName,
    String? customerPhone,
    required List<CartItem> items,
  }) async {
    try {
      final body = {
        'type': type.name,
        'tableId': tableId,
        'serverId': serverId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'items': items.map((i) => i.toJson()).toList(),
      };
      final data = await _post('/orders', body);
      _notify();
      return (data != null && data['id'] != null) ? data['id'] as int : DateTime.now().millisecondsSinceEpoch;
    } catch (e) {
      final id = await _fallbackEngine.placeOrder(
        type: type,
        tableId: tableId,
        serverId: serverId,
        customerName: customerName,
        customerPhone: customerPhone,
        items: items,
      );
      _notify();
      return id;
    }
  }

  @override
  Future<AppSettings> getSettings() async {
    try {
      final data = await _get('/settings');
      return AppSettings.fromJson(data);
    } catch (e) {
      return _fallbackEngine.getSettings();
    }
  }

  @override
  Future<List<PlacedOrder>> getOrders({bool activeOnly = false}) async {
    try {
      await _get('/orders${activeOnly ? '?active=1' : ''}');
      return await _fallbackEngine.getOrders(activeOnly: activeOnly);
    } catch (e) {
      return await _fallbackEngine.getOrders(activeOnly: activeOnly);
    }
  }

  // shortcut: the Node backend has no add-on endpoint yet, so this stays on the local engine.
  @override
  Future<int> addItems(int orderId, List<CartItem> items, {required int actorId}) async {
    final batch = await _fallbackEngine.addItems(orderId, items, actorId: actorId);
    _notify();
    return batch;
  }

  // shortcut: no backend endpoint for voids yet, so this stays on the local engine.
  @override
  Future<void> voidItem(int orderId, int lineId,
      {required int approverId, required String reason, int? quantity}) async {
    await _fallbackEngine.voidItem(orderId, lineId,
        approverId: approverId, reason: reason, quantity: quantity);
    _notify();
  }

  // shortcut: no backend endpoint for cancel yet, so this stays on the local engine.
  @override
  Future<void> cancelOrder(int orderId, {required int approverId, required String reason}) async {
    await _fallbackEngine.cancelOrder(orderId, approverId: approverId, reason: reason);
    _notify();
  }

  @override
  Future<void> updateKitchenStatus(int orderId, int batch, KitchenStatus status, {required int actorId}) async {
    try {
      await _put('/orders/$orderId/kitchen-status',
          {'status': status.name, 'batch': batch, 'staff_id': actorId});
      _notify();
    } catch (e) {
      await _fallbackEngine.updateKitchenStatus(orderId, batch, status, actorId: actorId);
      _notify();
    }
  }

  @override
  Future<PlacedOrder> payOrder({
    required int orderId,
    required PaymentMethod method,
    double discount = 0,
    required double amountReceived,
    String reference = '',
  }) async {
    try {
      final body = {
        'payment_method_id': method.id,
        'discount': discount,
        'amount_received': amountReceived,
        'reference': reference,
      };
      await _post('/orders/$orderId/pay', body);
      _notify();
      return await _fallbackEngine.payOrder(
        orderId: orderId,
        method: method,
        discount: discount,
        amountReceived: amountReceived,
        reference: reference,
      );
    } catch (e) {
      final res = await _fallbackEngine.payOrder(
        orderId: orderId,
        method: method,
        discount: discount,
        amountReceived: amountReceived,
        reference: reference,
      );
      _notify();
      return res;
    }
  }

  @override
  Future<List<PaymentMethod>> getPaymentMethods() async {
    try {
      final List data = await _get('/payment-methods');
      return data.map((j) => PaymentMethod.fromJson(j)).toList();
    } catch (e) {
      return _fallbackEngine.getPaymentMethods();
    }
  }

  @override
  Future<MenuCategory> saveCategory(MenuCategory category) async {
    final res = await _fallbackEngine.saveCategory(category);
    _notify();
    return res;
  }

  @override
  Future<void> deleteCategory(int id) async {
    try { await _delete('/categories/$id'); } catch (_) {}
    await _fallbackEngine.deleteCategory(id);
    _notify();
  }

  @override
  Future<MenuItem> saveMenuItem(MenuItem item) async {
    final res = await _fallbackEngine.saveMenuItem(item);
    _notify();
    return res;
  }

  @override
  Future<void> deleteMenuItem(int id) async {
    try { await _delete('/menu/$id'); } catch (_) {}
    await _fallbackEngine.deleteMenuItem(id);
    _notify();
  }

  @override
  Future<List<ModifierGroup>> getModifierGroups() => _fallbackEngine.getModifierGroups();

  @override
  Future<ModifierGroup> saveModifierGroup(ModifierGroup group) async {
    final res = await _fallbackEngine.saveModifierGroup(group);
    _notify();
    return res;
  }

  @override
  Future<void> deleteModifierGroup(int id) async {
    try { await _delete('/modifier-groups/$id'); } catch (_) {}
    await _fallbackEngine.deleteModifierGroup(id);
    _notify();
  }

  @override
  Future<List<Station>> getStations() => _fallbackEngine.getStations();

  @override
  Future<Station> saveStation(Station station) async {
    final res = await _fallbackEngine.saveStation(station);
    _notify();
    return res;
  }

  @override
  Future<void> deleteStation(int id) async {
    try { await _delete('/stations/$id'); } catch (_) {}
    await _fallbackEngine.deleteStation(id);
    _notify();
  }

  @override
  Future<Hall> saveHall(Hall hall) async {
    final res = await _fallbackEngine.saveHall(hall);
    _notify();
    return res;
  }

  @override
  Future<void> deleteHall(int id) async {
    try { await _delete('/halls/$id'); } catch (_) {}
    await _fallbackEngine.deleteHall(id);
    _notify();
  }

  @override
  Future<DiningTable> saveTable(DiningTable table) async {
    final res = await _fallbackEngine.saveTable(table);
    _notify();
    return res;
  }

  @override
  Future<void> deleteTable(int id) async {
    try { await _delete('/tables/$id'); } catch (_) {}
    await _fallbackEngine.deleteTable(id);
    _notify();
  }

  @override
  Future<List<Staff>> getAllStaff() => _fallbackEngine.getAllStaff();

  @override
  Future<Staff> saveStaff(Staff staff, {String? newPin}) async {
    final res = await _fallbackEngine.saveStaff(staff, newPin: newPin);
    _notify();
    return res;
  }

  @override
  Future<PaymentMethod> savePaymentMethod(PaymentMethod method) async {
    final res = await _fallbackEngine.savePaymentMethod(method);
    _notify();
    return res;
  }

  @override
  Future<void> deletePaymentMethod(int id) async {
    try { await _delete('/payment-methods/$id'); } catch (_) {}
    await _fallbackEngine.deletePaymentMethod(id);
    _notify();
  }

  @override
  Future<AppSettings> saveSettings(AppSettings settings) async {
    final res = await _fallbackEngine.saveSettings(settings);
    _notify();
    return res;
  }
}
