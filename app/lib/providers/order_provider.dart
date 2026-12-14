import 'package:flutter/foundation.dart';

import '../models/models.dart';

class OrderProvider extends ChangeNotifier {
  Staff? loggedInStaff;

  OrderType? orderType;

  Hall? hall;
  DiningTable? table;
  Staff? server;

  /// Dine-in sent without a table (all full); a table is assigned after sending.
  bool waitingForTable = false;

  String customerName = '';
  String customerPhone = '';

  final List<CartItem> cart = [];

  /// Set while adding items to an order already sent; the cart becomes its next KOT.
  PlacedOrder? addOnTo;

  int get itemCount => cart.fold(0, (sum, c) => sum + c.quantity);

  double get subtotal => cart.fold(0.0, (sum, c) => sum + c.lineTotal);

  bool get hasUnsentOrder =>
      cart.isNotEmpty ||
      (addOnTo == null && (table != null || waitingForTable)) ||
      customerName.trim().isNotEmpty ||
      customerPhone.trim().isNotEmpty;

  bool get isDineIn => orderType == OrderType.dineIn;

  bool get hasTableDetails =>
      !isDineIn || ((table != null || waitingForTable) && server != null);

  void login(Staff staff) {
    loggedInStaff = staff;
    notifyListeners();
  }

  void logout() {
    loggedInStaff = null;
    resetOrder();
  }

  bool startOrder(OrderType type, {bool discardDraft = false}) {
    if (hasUnsentOrder && !discardDraft) return orderType == type;

    resetOrder(notify: false);
    orderType = type;
    server = loggedInStaff;
    notifyListeners();
    return true;
  }

  void startAddOn(PlacedOrder order) {
    resetOrder(notify: false);
    addOnTo = order;
    orderType = order.type;
    hall = order.hall;
    table = order.table;
    waitingForTable = order.awaitsTable;
    server = order.server;
    notifyListeners();
  }

  void setTableDetails({
    required Hall hall,
    required DiningTable table,
    required Staff server,
  }) {
    this.hall = hall;
    this.table = table;
    this.server = server;
    waitingForTable = false;
    notifyListeners();
  }

  void setWaitingForTable({required Staff server}) {
    hall = null;
    table = null;
    this.server = server;
    waitingForTable = true;
    notifyListeners();
  }

  void setCustomer(String name, String phone) {
    customerName = name;
    customerPhone = phone;
    notifyListeners();
  }

  /// Adds a line; the same product, size, options and note joins the line already there.
  void addToCart(CartItem item) {
    final same = cart.where((c) => isSameLine(c, item)).firstOrNull;
    if (same != null) {
      same.quantity += item.quantity;
    } else {
      cart.add(item);
    }
    notifyListeners();
  }

  static bool isSameLine(CartItem a, CartItem b) {
    if (a.item.id != b.item.id || a.size?.id != b.size?.id || a.note != b.note) return false;
    final ma = a.modifiers.map((m) => m.id).toSet();
    final mb = b.modifiers.map((m) => m.id).toSet();
    return ma.length == mb.length && ma.containsAll(mb);
  }

  void updateCartItem(int index, CartItem updated) {
    cart[index] = updated;
    notifyListeners();
  }

  /// Updates cart prices to the current menu; the server prices the order the same way.
  void syncPrices(List<MenuItem> menu) {
    final byId = {for (final m in menu) m.id: m};
    var changed = false;
    for (var i = 0; i < cart.length; i++) {
      final line = cart[i];
      final item = byId[line.item.id];
      if (item == null) continue;
      final options = {for (final g in item.modifierGroups) for (final o in g.options) o.id: o};
      final size = line.size == null ? null : item.sizes.where((s) => s.id == line.size!.id).firstOrNull ?? line.size;
      final updated = CartItem(
        item: item,
        size: size,
        modifiers: [for (final m in line.modifiers) options[m.id] ?? m],
        quantity: line.quantity,
        note: line.note,
      );
      if (updated.unitTotal != line.unitTotal) {
        cart[i] = updated;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void changeQty(int index, int delta) {
    final c = cart[index];
    c.quantity += delta;
    if (c.quantity <= 0) cart.removeAt(index);
    notifyListeners();
  }

  void removeFromCart(int index) {
    cart.removeAt(index);
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
  }

  void resetOrder({bool notify = true}) {
    orderType = null;
    hall = null;
    table = null;
    waitingForTable = false;
    server = null;
    customerName = '';
    customerPhone = '';
    cart.clear();
    addOnTo = null;
    if (notify) notifyListeners();
  }
}
