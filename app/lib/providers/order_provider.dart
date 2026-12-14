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

  void addToCart(CartItem item) {
    cart.add(item);
    notifyListeners();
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
      final updated = CartItem(
        item: item,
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
