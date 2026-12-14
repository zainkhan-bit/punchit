import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// A business rule rejected the request, so nothing was saved.
class PosRuleException implements Exception {
  const PosRuleException(this.message);

  final String message;

  @override
  String toString() => 'Exception: $message';
}

abstract class PosRepository {
  Listenable get changes;

  bool get syncsAcrossDevices;

  /// This app run. An order locked by another session is read-only here.
  String get sessionId;

  /// Connection problems shown in the banner at the top of every screen.
  ValueListenable<SyncIssue> get syncIssue;

  /// Fires when someone signs in or out on any device.
  Listenable get presenceChanges;

  /// Records [staff] as signed in on this device; call again as a heartbeat.
  Future<void> reportSignedIn(Staff staff);

  /// Removes this device from the signed-in list.
  Future<void> reportSignedOut();

  /// Staff signed in right now, newest sign-in first.
  Future<List<SignedInSession>> getSignedInStaff();

  Future<void> resetDemoData();

  Future<Staff?> login(String employeeCode, String pin);

  Future<List<MenuCategory>> getCategories();

  Future<List<MenuItem>> getMenuItems();

  Future<List<Hall>> getHalls();

  Future<List<DiningTable>> getTables(int hallId);

  Future<List<Staff>> getServers();

  /// A dine-in order with no [tableId] waits for a table (see [assignTable]).
  Future<int> placeOrder({
    required OrderType type,
    int? tableId,
    required int serverId,
    String? customerName,
    String? customerPhone,
    required List<CartItem> items,
  });

  /// Sends more items on an active order as a new KOT; returns its batch number.
  /// [actorId] must be an active server, manager or owner.
  Future<int> addItems(int orderId, List<CartItem> items, {required int actorId});

  /// Marks [quantity] (default: all) of a sent line as voided; a partial void splits the line.
  /// [approverId] must be an active manager or owner.
  Future<void> voidItem(int orderId, int lineId,
      {required int approverId, required String reason, int? quantity});

  /// Cancels an unpaid order: frees its table and keeps it out of sales.
  /// [approverId] must be an active manager or owner.
  Future<void> cancelOrder(int orderId, {required int approverId, required String reason});

  /// Opens [orderId] on this device for [lockDuration]; call again as a heartbeat.
  /// Fails while another device holds a live lock.
  Future<OrderLock> lockOrder(int orderId, {required int staffId});

  /// Drops this device's lock, if it holds one.
  Future<void> releaseOrder(int orderId);

  /// Manager or owner clears a lock left by another device.
  Future<void> forceUnlockOrder(int orderId, {required int actorId});

  /// Gives a waiting dine-in order a free table.
  Future<void> assignTable(int orderId, int tableId, {required int actorId});

  /// Saves the order of a hall's tables as the manager arranged them.
  Future<void> reorderTables(int hallId, List<int> tableIds, {required int actorId});

  Future<AppSettings> getSettings();

  Future<List<PlacedOrder>> getOrders({bool activeOnly = false});

  /// Moves one KOT ([batch]) of the order. [actorId] is the logged-in staff member;
  /// only kitchen staff and admins may do this. Setting a cancelled order's ticket
  /// to served dismisses it from the kitchen.
  Future<void> updateKitchenStatus(int orderId, int batch, KitchenStatus status, {required int actorId});

  Future<PlacedOrder> payOrder({
    required int orderId,
    required PaymentMethod method,
    double discount = 0,
    required double amountReceived,
    String reference = '',
  });

  Future<List<PaymentMethod>> getPaymentMethods();

  Future<MenuCategory> saveCategory(MenuCategory category);
  Future<void> deleteCategory(int id);

  Future<MenuItem> saveMenuItem(MenuItem item);
  Future<void> deleteMenuItem(int id);

  Future<List<ModifierGroup>> getModifierGroups();
  Future<ModifierGroup> saveModifierGroup(ModifierGroup group);
  Future<void> deleteModifierGroup(int id);

  Future<List<Station>> getStations();
  Future<Station> saveStation(Station station);
  Future<void> deleteStation(int id);

  Future<Hall> saveHall(Hall hall);
  Future<void> deleteHall(int id);

  Future<DiningTable> saveTable(DiningTable table);
  Future<void> deleteTable(int id);

  Future<List<Staff>> getAllStaff();

  Future<Staff> saveStaff(Staff staff, {String? newPin});

  Future<PaymentMethod> savePaymentMethod(PaymentMethod method);
  Future<void> deletePaymentMethod(int id);

  Future<AppSettings> saveSettings(AppSettings settings);
}
