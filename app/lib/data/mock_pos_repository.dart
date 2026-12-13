import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/bill_calculator.dart';
import '../models/models.dart';
import 'local_store.dart';
import 'pos_repository.dart';

class MockPosRepository implements PosRepository {
  final LocalStore? _store;
  final Duration _delay;

  /// Demo orders for tests and walkthroughs; the app starts without them.
  final bool _sampleOrders;
  final DateTime Function() _now;

  @override
  final String sessionId;

  /// How long an opened order stays locked without a heartbeat.
  static const lockDuration = Duration(seconds: 90);

  MockPosRepository({
    LocalStore? store,
    Duration latency = const Duration(milliseconds: 250),
    bool sampleOrders = true,
    String? sessionId,
    DateTime Function()? clock,
  })  : _store = store,
        _delay = latency,
        _sampleOrders = sampleOrders,
        sessionId = sessionId ?? newSessionId(),
        _now = clock ?? DateTime.now {
    final saved = store?.read();
    if (saved != null) {
      try {
        _restore(jsonDecode(saved) as Map<String, dynamic>);
      } catch (_) {
        store?.clear();
      }
    }
  }

  static String newSessionId() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  int _nextId = 1000;
  int _newId() => _nextId++;

  int _nextOrderId = 1001;

  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  Listenable get changes => _revision;

  @override
  bool get syncsAcrossDevices => false;

  String exportJson() => jsonEncode(_snapshot());

  void _changed() {
    _revision.value++;
    _store?.write(jsonEncode(_snapshot()));
  }

  @override
  Future<void> resetDemoData() async {
    await _store?.clear();
    final fresh = MockPosRepository(sampleOrders: _sampleOrders);
    _restore(fresh._snapshot());
    _revision.value++;
  }

  Map<String, dynamic> _menuItemJson(MenuItem it) => {
        ...it.toJson(),
        'modifier_groups': it.modifierGroups.map((g) => g.toJson()).toList(),
      };

  Map<String, dynamic> _tableJson(DiningTable t) => {
        ...t.toJson(),
        'order_status': switch (t.status) {
          TableStatus.free => null,
          TableStatus.occupied => 'open',
          TableStatus.billed => 'billed',
        },
      };

  Map<String, dynamic> _orderJson(PlacedOrder o) => {
        'id': o.id,
        'type': o.type.name,
        'hall': o.hall?.toJson(),
        'table': o.table == null ? null : _tableJson(o.table!),
        'server': o.server.toJson(),
        'customer_name': o.customerName,
        'customer_phone': o.customerPhone,
        'items': [
          for (final c in o.items)
            {
              'item': c.item.toJson(),
              'modifiers': c.modifiers.map((m) => m.toJson()).toList(),
              'quantity': c.quantity,
              'note': c.note,
              'line_id': c.lineId,
              'batch': c.batch,
              'voided': c.voided?.toJson(),
            },
        ],
        'created_at': o.createdAt.toIso8601String(),
        'status': o.status.name,
        'kitchen_status': o.kitchenStatus.name,
        'tickets': o.tickets.map((t) => t.toJson()).toList(),
        'cancelled': o.cancelled?.toJson(),
        if (o.lock != null) 'lock': o.lock!.toJson(),
        'payment_method': o.paymentMethod?.toJson(),
        'discount': o.discount,
        'service_charge': o.serviceCharge,
        'tax_percent': o.taxPercent,
        'tax': o.tax,
        'total': o.total,
        'amount_received': o.amountReceived,
        'payment_reference': o.paymentReference,
        'closed_at': o.closedAt?.toIso8601String(),
      };

  PlacedOrder _orderFromJson(Map<String, dynamic> j) {
    final o = PlacedOrder(
      id: j['id'],
      type: OrderType.values.byName(j['type']),
      hall: j['hall'] == null ? null : Hall.fromJson(j['hall']),
      table: j['table'] == null ? null : DiningTable.fromJson(j['table']),
      server: Staff.fromJson(j['server']),
      customerName: j['customer_name'] ?? '',
      customerPhone: j['customer_phone'] ?? '',
      items: [
        for (final c in (j['items'] as List))
          CartItem(
            item: MenuItem.fromJson(c['item']),
            modifiers: [
              for (final m in (c['modifiers'] as List)) ModifierOption.fromJson(m),
            ],
            quantity: c['quantity'],
            note: c['note'] ?? '',
            lineId: c['line_id'] ?? 0,
            batch: c['batch'] ?? 0,
            voided: c['voided'] == null ? null : Approval.fromJson(c['voided']),
          ),
      ],
      status: OrderStatus.values.byName(j['status']),
      // Older saves have no tickets; the order then becomes KOT #1 with this status.
      kitchenStatus: KitchenStatus.values.byName(j['kitchen_status']),
      tickets: j['tickets'] == null
          ? null
          : [for (final t in j['tickets'] as List) KitchenTicket.fromJson(t)],
      createdAt: DateTime.parse(j['created_at']),
    );
    o
      ..cancelled = j['cancelled'] == null ? null : Approval.fromJson(j['cancelled'])
      ..lock = j['lock'] == null ? null : OrderLock.fromJson(j['lock'])
      ..paymentMethod =
          j['payment_method'] == null ? null : PaymentMethod.fromJson(j['payment_method'])
      ..discount = (j['discount'] as num).toDouble()
      ..serviceCharge = (j['service_charge'] as num).toDouble()
      ..taxPercent = (j['tax_percent'] as num).toDouble()
      ..tax = (j['tax'] as num).toDouble()
      ..total = (j['total'] as num).toDouble()
      ..amountReceived = (j['amount_received'] as num).toDouble()
      ..paymentReference = j['payment_reference'] ?? ''
      ..closedAt = j['closed_at'] == null ? null : DateTime.parse(j['closed_at']);
    return o;
  }

  Map<String, dynamic> _snapshot() => {
        'next_id': _nextId,
        'next_order_id': _nextOrderId,
        'staff': _staff.map((s) => s.toJson()).toList(),
        'pins': _pins.map((k, v) => MapEntry('$k', v)),
        'stations': _stations.map((s) => s.toJson()).toList(),
        'groups': _groups.map((g) => g.toJson()).toList(),
        'categories': _categories.map((c) => c.toJson()).toList(),
        'items': _items.map(_menuItemJson).toList(),
        'halls': _halls.map((h) => h.toJson()).toList(),
        'tables': _tables.map(_tableJson).toList(),
        'payment_methods': _paymentMethods.map((m) => m.toJson()).toList(),
        'settings': _settings.toJson(),
        'orders': _orders.map(_orderJson).toList(),
      };

  void _restore(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        [for (final e in (j[key] as List)) f(e as Map<String, dynamic>)];

    final staff = list('staff', Staff.fromJson);
    final stations = list('stations', Station.fromJson);
    final groups = list('groups', ModifierGroup.fromJson);
    final categories = list('categories', MenuCategory.fromJson);
    final items = list('items', MenuItem.fromJson);
    final halls = list('halls', Hall.fromJson);
    final tables = list('tables', DiningTable.fromJson);
    final methods = list('payment_methods', PaymentMethod.fromJson);
    final orders = list('orders', _orderFromJson);
    final pins = (j['pins'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(int.parse(k), v as String));
    final settings = AppSettings.fromJson(j['settings']);

    _nextId = j['next_id'];
    _nextOrderId = j['next_order_id'];
    _staff..clear()..addAll(staff);
    _pins..clear()..addAll(pins);
    _stations..clear()..addAll(stations);
    _groups..clear()..addAll(groups);
    _categories..clear()..addAll(categories);
    _items..clear()..addAll(items);
    _halls..clear()..addAll(halls);
    _tables..clear()..addAll(tables);
    _paymentMethods..clear()..addAll(methods);
    _settings = settings;
    // Assign, not clear(): clear() would first build the demo orders, whose
    // paid sample fails validation once prices or tax have changed.
    _orders = orders;
  }

  final List<Staff> _staff = [
    const Staff(id: 1, employeeCode: 'S101', name: 'Ali', role: 'server'),
    const Staff(id: 2, employeeCode: 'S102', name: 'Hamza', role: 'server'),
    const Staff(id: 3, employeeCode: 'S103', name: 'Ayesha', role: 'server'),
    const Staff(id: 4, employeeCode: 'K101', name: 'Bilal', role: 'kitchen'),
    const Staff(id: 5, employeeCode: 'M201', name: 'Zain', role: 'manager'),
    const Staff(id: 6, employeeCode: 'O301', name: 'Owner', role: 'owner'),
  ];
  final Map<int, String> _pins = {1: '1234', 2: '1234', 3: '1234', 4: '1234', 5: '1234', 6: '1234'};

  final List<Station> _stations = [
    const Station(id: 1, name: 'Pizza Make Table'),
    const Station(id: 2, name: 'Starter Station'),
    const Station(id: 3, name: 'Grill Station'),
    const Station(id: 4, name: 'Cut Table', type: StationType.expo),
  ];

  final List<ModifierGroup> _groups = [
    const ModifierGroup(id: 1, name: 'Crust', minSelect: 1, maxSelect: 1, options: [
      ModifierOption(id: 1, name: 'Regular'),
      ModifierOption(id: 2, name: 'Stuffed Crust', price: 300),
      ModifierOption(id: 3, name: 'Thin Crust'),
    ]),
    const ModifierGroup(id: 2, name: 'Extra Toppings', minSelect: 0, maxSelect: 5, options: [
      ModifierOption(id: 4, name: 'Extra Cheese', price: 200),
      ModifierOption(id: 5, name: 'Olives', price: 100),
      ModifierOption(id: 6, name: 'Jalapeno', price: 100),
      ModifierOption(id: 7, name: 'Mushroom', price: 150),
      ModifierOption(id: 8, name: 'Extra Chicken', price: 250),
    ]),
    const ModifierGroup(id: 3, name: 'Add-ons', minSelect: 0, maxSelect: 3, options: [
      ModifierOption(id: 9, name: 'Cheese Slice', price: 100),
      ModifierOption(id: 10, name: 'Extra Patty', price: 300),
      ModifierOption(id: 11, name: 'Make it Spicy'),
    ]),
  ];

  final List<MenuCategory> _categories = [
    const MenuCategory(id: 1, name: 'Pizza', stationId: 1, sortOrder: 1),
    const MenuCategory(id: 2, name: 'Starters', stationId: 2, sortOrder: 2),
    const MenuCategory(id: 3, name: 'Burgers', stationId: 3, sortOrder: 3),
    const MenuCategory(id: 4, name: 'Drinks', sortOrder: 4),
  ];

  late final List<MenuItem> _items = [
    _item(1, 1, 'Chicken Tikka Pizza (M)', 1450, groups: [1, 2]),
    _item(2, 1, 'Fajita Pizza (M)', 1450, groups: [1, 2]),
    _item(3, 1, 'Veggie Pizza (M)', 1250, groups: [1, 2]),
    _item(4, 2, 'Nuggets (6pc)', 450),
    _item(5, 2, 'Fries', 350),
    _item(6, 2, 'Oven Baked Wings', 650),
    _item(7, 3, 'Zinger Burger', 650, groups: [3]),
    _item(8, 3, 'Beef Burger', 750, groups: [3]),
    _item(9, 4, 'Soft Drink', 150),
    _item(10, 4, 'Mineral Water', 100),
    _item(11, 4, 'Mint Margarita', 350, available: false),
  ];

  MenuItem _item(int id, int cat, String name, double price,
      {List<int> groups = const [], bool available = true}) {
    return MenuItem(
      id: id,
      categoryId: cat,
      name: name,
      price: price,
      isAvailable: available,
      modifierGroups: _groups.where((g) => groups.contains(g.id)).toList(),
    );
  }

  final List<Hall> _halls = [
    const Hall(id: 1, name: 'Main Hall'),
    const Hall(id: 2, name: 'Family Hall'),
  ];

  // Tables 2 and 6 hold the sample orders; without them every table starts free.
  late final List<DiningTable> _tables = [
    const DiningTable(id: 1, hallId: 1, tableNumber: 1, capacity: 4),
    DiningTable(id: 2, hallId: 1, tableNumber: 2, capacity: 4,
        status: _sampleOrders ? TableStatus.occupied : TableStatus.free),
    const DiningTable(id: 3, hallId: 1, tableNumber: 3, capacity: 6),
    const DiningTable(id: 4, hallId: 1, tableNumber: 4, capacity: 2),
    const DiningTable(id: 5, hallId: 2, tableNumber: 1, capacity: 4),
    DiningTable(id: 6, hallId: 2, tableNumber: 2, capacity: 6,
        status: _sampleOrders ? TableStatus.billed : TableStatus.free),
    const DiningTable(id: 7, hallId: 2, tableNumber: 3, capacity: 8),
    const DiningTable(id: 8, hallId: 2, tableNumber: 4, capacity: 4),
  ];

  final List<PaymentMethod> _paymentMethods = [
    const PaymentMethod(id: 1, name: 'Cash', taxPercent: 16),
    const PaymentMethod(id: 2, name: 'Card', taxPercent: 5),
  ];

  late List<PlacedOrder> _orders = _sampleOrders ? _sampleOrderList() : [];

  List<PlacedOrder> _sampleOrderList() => [
    PlacedOrder(
      id: 999,
      type: OrderType.takeaway,
      server: _staff[1],
      customerName: 'Usman',
      items: [CartItem(item: _items[6], modifiers: [], quantity: 2)],
      kitchenStatus: KitchenStatus.preparing,
      createdAt: DateTime.now().subtract(const Duration(minutes: 6)),
    ),
    PlacedOrder(
      id: 998,
      type: OrderType.dineIn,
      hall: _halls[0],
      table: _tables[1],
      server: _staff[0],
      items: [
        CartItem(item: _items[0], modifiers: [_groups[0].options[0]]),
        CartItem(item: _items[8], modifiers: [], quantity: 2),
      ],
      kitchenStatus: KitchenStatus.ready,
      createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
    ),
    PlacedOrder(
      id: 997,
      type: OrderType.dineIn,
      hall: _halls[1],
      table: _tables[5],
      server: _staff[2],
      items: [
        CartItem(item: _items[7], modifiers: []),
        CartItem(item: _items[4], modifiers: []),
      ],
      status: OrderStatus.billed,
      kitchenStatus: KitchenStatus.served,
      createdAt: DateTime.now().subtract(const Duration(minutes: 40)),
    ),
    _paidSample(),
  ];

  PlacedOrder _paidSample() {
    final o = PlacedOrder(
      id: 996,
      type: OrderType.dineIn,
      hall: _halls[0],
      table: _tables[0],
      server: _staff[0],
      items: [CartItem(item: _items[2], modifiers: [_groups[0].options[0]])],
      kitchenStatus: KitchenStatus.served,
      createdAt: DateTime.now().subtract(const Duration(minutes: 95)),
    );
    _applyPayment(o, _paymentMethods[0], 0, 1500, '');
    o.closedAt = o.createdAt.add(const Duration(minutes: 35));
    return o;
  }

  AppSettings _settings = const AppSettings(
    restaurantName: 'PunchIt Demo Restaurant',
    serviceChargePercent: 0,
    serviceChargeDineInOnly: true,
    receiptFooter: 'Thank you! Dobara zaroor aayein.',
  );

  void _require(bool ok, String message) {
    if (!ok) throw PosRuleException(message);
  }

  T _upsert<T>(List<T> list, T value, int Function(T) idOf, T Function(int) withId) {
    final id = idOf(value);
    if (id == 0) {
      final created = withId(_newId());
      list.add(created);
      _changed();
      return created;
    }
    final i = list.indexWhere((e) => idOf(e) == id);
    _require(i != -1, 'Record nahi mila');
    list[i] = value;
    _changed();
    return value;
  }

  @override
  Future<Staff?> login(String employeeCode, String pin) async {
    await Future.delayed(_delay);
    final code = employeeCode.trim().toUpperCase();
    for (final s in _staff) {
      if (s.employeeCode.toUpperCase() == code && s.isActive && _pins[s.id] == pin) {
        _require(StaffRoles.canSignIn(s.role), 'Is role ka access abhi available nahi');
        return s;
      }
    }
    return null;
  }

  @override
  Future<List<MenuCategory>> getCategories() async {
    await Future.delayed(_delay);
    return List.of(_categories)..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  @override
  Future<List<MenuItem>> getMenuItems() async {
    await Future.delayed(_delay);
    return _items.map((it) {
      final ids = it.modifierGroups.map((g) => g.id).toSet();
      return it.withGroups(_groups.where((g) => ids.contains(g.id)).toList());
    }).toList();
  }

  @override
  Future<List<Hall>> getHalls() async {
    await Future.delayed(_delay);
    return List.of(_halls);
  }

  @override
  Future<List<DiningTable>> getTables(int hallId) async {
    await Future.delayed(_delay);
    return _tables.where((t) => t.hallId == hallId).toList()..sort(DiningTable.compare);
  }

  @override
  Future<List<Staff>> getServers() async {
    await Future.delayed(_delay);
    return _staff.where((s) => s.role == StaffRoles.server && s.isActive).toList();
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
    await Future.delayed(_delay);
    final lines = _freshLines(items);

    final server = _staff.where((s) => s.id == serverId).firstOrNull;
    _require(server != null, 'Server select karo');

    Hall? hall;
    DiningTable? table;
    // A dine-in order without a table waits for one; it is assigned later.
    if (type == OrderType.dineIn && tableId != null) {
      final i = _tables.indexWhere((t) => t.id == tableId);
      _require(i != -1, 'Table select karo');
      final t = _tables[i];
      _require(t.status == TableStatus.free, 'Table ${t.tableNumber} already occupied hai');
      table = t.withStatus(TableStatus.occupied);
      _tables[i] = table;
      hall = _halls.firstWhere((h) => h.id == t.hallId);
    }

    final order = PlacedOrder(
      id: _nextOrderId++,
      type: type,
      hall: hall,
      table: table,
      server: server!,
      customerName: customerName ?? '',
      customerPhone: customerPhone ?? '',
      items: lines,
    );
    _orders.insert(0, order);
    _changed();
    return order.id;
  }

  /// The cart holds copies; rebuild its lines from the menu as it is now (availability and prices).
  List<CartItem> _freshLines(List<CartItem> items) {
    _require(items.isNotEmpty, 'Kam az kam 1 item add karo');
    final options = {for (final g in _groups) for (final o in g.options) o.id: o};
    final lines = <CartItem>[];
    for (final line in items) {
      final current = _items.where((i) => i.id == line.item.id).firstOrNull;
      _require(current != null && current.isAvailable, '${line.item.name} abhi available nahi');
      final modifiers = [for (final m in line.modifiers) options[m.id]];
      _require(!modifiers.contains(null), '${line.item.name} ke options badal gaye hain. Item dobara add karo.');
      _require(line.quantity > 0, 'Quantity kam az kam 1 ho');
      lines.add(CartItem(
        item: current!,
        modifiers: modifiers.cast<ModifierOption>(),
        quantity: line.quantity,
        note: line.note,
      ));
    }
    return lines;
  }

  /// An order that can still change: not paid and not cancelled.
  PlacedOrder _openOrder(int orderId, String paidMessage) {
    final o = _orders.where((x) => x.id == orderId).firstOrNull;
    _require(o != null, 'Order nahi mila');
    _require(!o!.isPaid, paidMessage);
    _require(o.status != OrderStatus.cancelled, 'Order #$orderId cancel ho chuka hai');
    return o;
  }

  /// Another device has this order open: its changes would overwrite what that device shows.
  void _requireNotLockedByOther(PlacedOrder o) {
    final lock = o.lock;
    if (lock == null || lock.session == sessionId || !lock.isLiveAt(_now())) return;
    _require(false, 'Order #${o.id} kisi aur device pe khula hai (${lock.staffName})');
  }

  Staff _activeStaff(int id, String message) {
    final s = _staff.where((x) => x.id == id).firstOrNull;
    _require(s != null && s.isActive, message);
    return s!;
  }

  @override
  Future<OrderLock> lockOrder(int orderId, {required int staffId}) async {
    await Future.delayed(_delay);
    final staff = _activeStaff(staffId, 'Staff nahi mila');
    final o = _orders.where((x) => x.id == orderId).firstOrNull;
    _require(o != null, 'Order nahi mila');
    _requireNotLockedByOther(o!);
    final lock = OrderLock(
      session: sessionId,
      staffId: staff.id,
      staffName: staff.name,
      until: _now().add(lockDuration),
    );
    o.lock = lock;
    _changed();
    return lock;
  }

  @override
  Future<void> releaseOrder(int orderId) async {
    // No delay: this runs while a screen closes.
    final o = _orders.where((x) => x.id == orderId).firstOrNull;
    if (o == null || o.lock?.session != sessionId) return;
    o.lock = null;
    _changed();
  }

  @override
  Future<void> forceUnlockOrder(int orderId, {required int actorId}) async {
    await Future.delayed(_delay);
    final actor = _activeStaff(actorId, 'Sirf manager ya owner unlock kar sakta hai');
    _require(actor.isAdmin, 'Sirf manager ya owner unlock kar sakta hai');
    final o = _orders.where((x) => x.id == orderId).firstOrNull;
    _require(o != null, 'Order nahi mila');
    if (o!.lock == null) return;
    o.lock = null;
    _changed();
  }

  @override
  Future<void> assignTable(int orderId, int tableId, {required int actorId}) async {
    await Future.delayed(_delay);
    final actor = _activeStaff(actorId, 'Sirf server, manager ya owner table assign kar sakta hai');
    _require(actor.role != StaffRoles.kitchen, 'Sirf server, manager ya owner table assign kar sakta hai');
    final o = _openOrder(orderId, 'Order #$orderId ki payment ho chuki hai');
    _require(o.isDineIn, 'Takeaway order ko table nahi chahiye');
    _require(o.table == null, 'Order #$orderId ko pehle se table mil chuki hai');
    _requireNotLockedByOther(o);
    final i = _tables.indexWhere((t) => t.id == tableId);
    _require(i != -1, 'Table nahi mili');
    final t = _tables[i];
    _require(t.status == TableStatus.free, 'Table ${t.tableNumber} free nahi hai');
    final taken = t.withStatus(
        o.status == OrderStatus.billed ? TableStatus.billed : TableStatus.occupied);
    _tables[i] = taken;
    o
      ..table = taken
      ..hall = _halls.where((h) => h.id == t.hallId).firstOrNull;
    _changed();
  }

  @override
  Future<void> reorderTables(int hallId, List<int> tableIds, {required int actorId}) async {
    await Future.delayed(_delay);
    final actor = _activeStaff(actorId, 'Sirf manager ya owner tables ki tarteeb badal sakta hai');
    _require(actor.isAdmin, 'Sirf manager ya owner tables ki tarteeb badal sakta hai');
    final inHall = _tables.where((t) => t.hallId == hallId).map((t) => t.id).toSet();
    _require(inHall.length == tableIds.length && inHall.containsAll(tableIds),
        'Tables ki list purani hai. Screen refresh karo.');
    for (var n = 0; n < tableIds.length; n++) {
      final i = _tables.indexWhere((t) => t.id == tableIds.elementAt(n));
      _tables[i] = _tables[i].withSortOrder(n + 1);
    }
    _changed();
  }

  @override
  Future<int> addItems(int orderId, List<CartItem> items, {required int actorId}) async {
    await Future.delayed(_delay);
    final actor = _staff.where((s) => s.id == actorId).firstOrNull;
    _require(actor != null && actor.isActive && actor.role != StaffRoles.kitchen && StaffRoles.canSignIn(actor.role),
        'Sirf server, manager ya owner add-on bhej sakta hai');
    final o = _openOrder(orderId, 'Order #$orderId ki payment ho chuki hai, add-on nahi lag sakta');
    _requireNotLockedByOther(o);
    final lines = _freshLines(items);
    final batch = o.tickets.map((t) => t.batch).reduce((a, b) => a > b ? a : b) + 1;
    var lineId = o.items.map((l) => l.lineId).fold(0, (a, b) => a > b ? a : b);
    for (final l in lines) {
      l
        ..lineId = ++lineId
        ..batch = batch;
    }
    o.items.addAll(lines);
    o.tickets.add(KitchenTicket(
      batch: batch,
      createdAt: DateTime.now(),
      addedById: actor!.id,
      addedByName: actor.name,
    ));
    // A printed bill is out of date once more food is added.
    if (o.status == OrderStatus.billed) {
      o.status = OrderStatus.open;
      final i = _tables.indexWhere((t) => t.id == o.table?.id);
      if (i != -1) _tables[i] = _tables[i].withStatus(TableStatus.occupied);
    }
    _changed();
    return batch;
  }

  /// Void and cancel need an active manager or owner, and a reason.
  Approval _approval(int approverId, String reason, String who) {
    final approver = _staff.where((s) => s.id == approverId).firstOrNull;
    _require(
        approver != null &&
            approver.isActive &&
            (approver.role == StaffRoles.manager || approver.role == StaffRoles.owner),
        'Sirf manager ya owner $who kar sakta hai');
    return Approval(
      approverId: approver!.id,
      approverName: approver.name,
      at: DateTime.now(),
      reason: reason.trim(),
    );
  }

  @override
  Future<void> voidItem(int orderId, int lineId,
      {required int approverId, required String reason, int? quantity}) async {
    await Future.delayed(_delay);
    final approval = _approval(approverId, reason, 'void');
    _require(approval.reason.isNotEmpty, 'Void ki wajah likho');
    final o = _openOrder(orderId, 'Order #$orderId ki payment ho chuki hai, void nahi ho sakta');
    _requireNotLockedByOther(o);
    final i = o.items.indexWhere((l) => l.lineId == lineId);
    _require(i != -1, 'Item nahi mila');
    final line = o.items[i];
    _require(!line.isVoided, 'Yeh item pehle se void hai');
    final qty = quantity ?? line.quantity;
    _require(qty >= 1 && qty <= line.quantity, 'Void quantity 1 se ${line.quantity} ke beech ho');
    final othersLeft = o.liveItems.any((l) => l != line);
    _require(othersLeft || qty < line.quantity, 'Aakhri item void nahi ho sakta, poora order cancel karo');

    if (qty == line.quantity) {
      line.voided = approval;
    } else {
      // Keep the rest running; the voided part becomes its own line in the same KOT.
      line.quantity -= qty;
      o.items.insert(
        i + 1,
        CartItem(
          item: line.item,
          modifiers: line.modifiers,
          quantity: qty,
          note: line.note,
          lineId: o.items.map((l) => l.lineId).reduce((a, b) => a > b ? a : b) + 1,
          batch: line.batch,
          voided: approval,
        ),
      );
    }
    _changed();
  }

  @override
  Future<void> cancelOrder(int orderId, {required int approverId, required String reason}) async {
    await Future.delayed(_delay);
    final approval = _approval(approverId, reason, 'cancel');
    _require(approval.reason.isNotEmpty, 'Cancel ki wajah likho');
    final o = _openOrder(orderId, 'Order #$orderId ki payment ho chuki hai, cancel nahi ho sakta');
    _requireNotLockedByOther(o);
    o
      ..lock = null
      ..status = OrderStatus.cancelled
      ..cancelled = approval
      ..closedAt = approval.at;
    final i = _tables.indexWhere((t) => t.id == o.table?.id);
    if (i != -1) _tables[i] = _tables[i].withStatus(TableStatus.free);
    _changed();
  }

  @override
  Future<List<PlacedOrder>> getOrders({bool activeOnly = false}) async {
    await Future.delayed(_delay);
    final list = activeOnly ? _orders.where((o) => o.isActive) : _orders;
    return list.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> updateKitchenStatus(int orderId, int batch, KitchenStatus status, {required int actorId}) async {
    await Future.delayed(_delay);
    final actor = _staff.where((s) => s.id == actorId).firstOrNull;
    _require(actor != null && actor.isActive && actor.canRunKitchen,
        'Sirf kitchen ya manager order ka status badal sakta hai');
    final o = _orders.where((x) => x.id == orderId).firstOrNull;
    _require(o != null, 'Order nahi mila');
    final dismiss = o!.status == OrderStatus.cancelled && status == KitchenStatus.served;
    _require(o.isActive || dismiss, 'Order #$orderId band ho chuka hai');
    final ticket = o.tickets.where((t) => t.batch == batch).firstOrNull;
    _require(ticket != null, 'KOT #$batch nahi mila');
    if (ticket!.status == KitchenStatus.served && status == KitchenStatus.served) return;
    ticket
      ..status = status
      ..completedById = status == KitchenStatus.served ? actorId : null;
    _changed();
  }

  @override
  Future<PlacedOrder> payOrder({
    required int orderId,
    required PaymentMethod method,
    double discount = 0,
    required double amountReceived,
    String reference = '',
  }) async {
    await Future.delayed(_delay);
    final o = _orders.where((x) => x.id == orderId).firstOrNull;
    _require(o != null, 'Order nahi mila');
    _require(o!.isActive, 'Order #$orderId ki payment pehle ho chuki hai');
    _require(!o.awaitsTable, 'Pehle table assign karo');
    _requireNotLockedByOther(o);
    // Use the stored method: the caller's copy may be stale (turned off or tax changed).
    final current = _paymentMethods.where((m) => m.id == method.id).firstOrNull;
    _require(current != null && current.isActive, '${method.name} abhi band hai');
    _applyPayment(o, current!, discount, amountReceived, reference.trim());
    o.lock = null;

    final i = _tables.indexWhere((t) => t.id == o.table?.id);
    if (i != -1) _tables[i] = _tables[i].withStatus(TableStatus.free);
    _changed();
    return o;
  }

  void _applyPayment(PlacedOrder o, PaymentMethod method, double discount,
      double amountReceived, String reference) {
    final bill = BillCalculator.calculate(
      subtotal: o.subtotal,
      discount: discount,
      method: method,
      settings: _settings,
      isDineIn: o.isDineIn,
    );
    _require(amountReceived >= bill.total, 'Received amount bill ke total se kam hai');
    o
      ..paymentMethod = method
      ..discount = bill.discount
      ..serviceCharge = bill.serviceCharge
      ..taxPercent = bill.taxPercent
      ..tax = bill.tax
      ..total = bill.total
      ..amountReceived = amountReceived
      ..paymentReference = reference
      ..status = OrderStatus.paid
      ..closedAt = DateTime.now();
  }

  @override
  Future<AppSettings> getSettings() async {
    await Future.delayed(_delay);
    return _settings;
  }

  @override
  Future<List<PaymentMethod>> getPaymentMethods() async {
    await Future.delayed(_delay);
    return List.of(_paymentMethods);
  }

  @override
  Future<MenuCategory> saveCategory(MenuCategory c) async {
    await Future.delayed(_delay);
    final name = c.name.trim();
    _require(name.isNotEmpty, 'Category ka naam likho');
    _require(
      !_categories.any((x) => x.id != c.id && x.name.toLowerCase() == name.toLowerCase()),
      '"$name" naam ki category pehle se hai',
    );
    final clean = MenuCategory(id: c.id, name: name, stationId: c.stationId, sortOrder: c.sortOrder);
    return _upsert<MenuCategory>(_categories, clean, (x) => x.id,
            (id) => MenuCategory(id: id, name: name, stationId: c.stationId, sortOrder: c.sortOrder));
  }

  @override
  Future<void> deleteCategory(int id) async {
    await Future.delayed(_delay);
    final count = _items.where((i) => i.categoryId == id).length;
    _require(count == 0, 'Is category mein $count products hain. Pehle unhein delete ya move karo.');
    _categories.removeWhere((c) => c.id == id);
    _changed();
  }

  @override
  Future<MenuItem> saveMenuItem(MenuItem item) async {
    await Future.delayed(_delay);
    final name = item.name.trim();
    _require(name.isNotEmpty, 'Product ka naam likho');
    _require(item.price >= 0, 'Price sahi likho');
    _require(_categories.any((c) => c.id == item.categoryId), 'Category select karo');
    _require(
      !_items.any((x) => x.id != item.id && x.name.toLowerCase() == name.toLowerCase()),
      '"$name" naam ka product pehle se hai',
    );
    MenuItem build(int id) => MenuItem(
      id: id,
      categoryId: item.categoryId,
      name: name,
      price: item.price,
      stationId: item.stationId,
      isAvailable: item.isAvailable,
      modifierGroups: item.modifierGroups,
    );
    return _upsert<MenuItem>(_items, build(item.id), (x) => x.id, build);
  }

  @override
  Future<void> deleteMenuItem(int id) async {
    await Future.delayed(_delay);
    _items.removeWhere((i) => i.id == id);
    _changed();
  }

  @override
  Future<List<ModifierGroup>> getModifierGroups() async {
    await Future.delayed(_delay);
    return List.of(_groups);
  }

  @override
  Future<ModifierGroup> saveModifierGroup(ModifierGroup g) async {
    await Future.delayed(_delay);
    final name = g.name.trim();
    _require(name.isNotEmpty, 'Group ka naam likho');
    _require(g.options.isNotEmpty, 'Kam az kam 1 option add karo');
    _require(g.maxSelect >= 1, 'Max select kam az kam 1 ho');
    _require(g.minSelect >= 0 && g.minSelect <= g.maxSelect, 'Min select, max se zyada nahi ho sakta');
    _require(g.minSelect <= g.options.length, 'Min select options se zyada hai');

    final options = g.options
        .map((o) => o.id == 0
        ? ModifierOption(id: _newId(), name: o.name.trim(), price: o.price, isAvailable: o.isAvailable)
        : o)
        .toList();

    ModifierGroup build(int id) =>
        ModifierGroup(id: id, name: name, minSelect: g.minSelect, maxSelect: g.maxSelect, options: options);
    return _upsert<ModifierGroup>(_groups, build(g.id), (x) => x.id, build);
  }

  @override
  Future<void> deleteModifierGroup(int id) async {
    await Future.delayed(_delay);
    _groups.removeWhere((g) => g.id == id);
    for (var i = 0; i < _items.length; i++) {
      final it = _items[i];
      if (it.modifierGroups.any((g) => g.id == id)) {
        _items[i] = it.withGroups(it.modifierGroups.where((g) => g.id != id).toList());
      }
    }
    _changed();
  }

  @override
  Future<List<Station>> getStations() async {
    await Future.delayed(_delay);
    return List.of(_stations);
  }

  @override
  Future<Station> saveStation(Station s) async {
    await Future.delayed(_delay);
    final name = s.name.trim();
    _require(name.isNotEmpty, 'Station ka naam likho');
    final ip = (s.printerIp ?? '').trim();
    _require(ip.isEmpty || RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(ip), 'Printer IP sahi likho (e.g. 192.168.1.50)');
    Station build(int id) => Station(
      id: id,
      name: name,
      type: s.type,
      printerIp: ip.isEmpty ? null : ip,
      printerPort: s.printerPort,
      isActive: s.isActive,
    );
    return _upsert<Station>(_stations, build(s.id), (x) => x.id, build);
  }

  @override
  Future<void> deleteStation(int id) async {
    await Future.delayed(_delay);
    _stations.removeWhere((s) => s.id == id);
    for (var i = 0; i < _categories.length; i++) {
      final c = _categories[i];
      if (c.stationId == id) {
        _categories[i] = MenuCategory(id: c.id, name: c.name, sortOrder: c.sortOrder);
      }
    }
    for (var i = 0; i < _items.length; i++) {
      final it = _items[i];
      if (it.stationId == id) {
        _items[i] = MenuItem(
          id: it.id,
          categoryId: it.categoryId,
          name: it.name,
          price: it.price,
          isAvailable: it.isAvailable,
          modifierGroups: it.modifierGroups,
        );
      }
    }
    _changed();
  }

  @override
  Future<Hall> saveHall(Hall h) async {
    await Future.delayed(_delay);
    final name = h.name.trim();
    _require(name.isNotEmpty, 'Hall ka naam likho');
    return _upsert<Hall>(_halls, Hall(id: h.id, name: name), (x) => x.id, (id) => Hall(id: id, name: name));
  }

  @override
  Future<void> deleteHall(int id) async {
    await Future.delayed(_delay);
    final count = _tables.where((t) => t.hallId == id).length;
    _require(count == 0, 'Is hall mein $count tables hain. Pehle tables delete karo.');
    _halls.removeWhere((h) => h.id == id);
    _changed();
  }

  @override
  Future<DiningTable> saveTable(DiningTable t) async {
    await Future.delayed(_delay);
    _require(t.tableNumber > 0, 'Table number sahi likho');
    _require(t.capacity > 0, 'Seats kam az kam 1');
    _require(
      !_tables.any((x) => x.id != t.id && x.hallId == t.hallId && x.tableNumber == t.tableNumber),
      'Is hall mein Table ${t.tableNumber} pehle se hai',
    );
    final old = _tables.where((x) => x.id == t.id).firstOrNull;
    DiningTable build(int id) => DiningTable(
      id: id,
      hallId: t.hallId,
      tableNumber: t.tableNumber,
      capacity: t.capacity,
      status: old?.status ?? TableStatus.free,
      sortOrder: old?.sortOrder ?? 0,
    );
    return _upsert<DiningTable>(_tables, build(t.id), (x) => x.id, build);
  }

  @override
  Future<void> deleteTable(int id) async {
    await Future.delayed(_delay);
    final t = _tables.firstWhere((x) => x.id == id);
    _require(t.status == TableStatus.free, 'Table ${t.tableNumber} pe order chal raha hai, abhi delete nahi ho sakti');
    _tables.removeWhere((x) => x.id == id);
    _changed();
  }

  @override
  Future<List<Staff>> getAllStaff() async {
    await Future.delayed(_delay);
    return List.of(_staff);
  }

  @override
  Future<Staff> saveStaff(Staff s, {String? newPin}) async {
    await Future.delayed(_delay);
    final name = s.name.trim();
    final code = s.employeeCode.trim().toUpperCase();
    _require(name.isNotEmpty, 'Naam likho');
    _require(code.isNotEmpty, 'Employee code likho');
    _require(StaffRoles.all.contains(s.role), 'Role select karo');
    _require(!_staff.any((x) => x.id != s.id && x.employeeCode.toUpperCase() == code),
        'Employee code $code pehle se kisi aur ka hai');
    if (s.id == 0) _require(newPin != null, 'Naye staff ka PIN zaroori hai');
    if (newPin != null) _require(RegExp(r'^\d{4}$').hasMatch(newPin), 'PIN 4 digits ka ho');

    final old = _staff.where((x) => x.id == s.id).firstOrNull;
    if (old?.role != s.role) {
      _require(StaffRoles.assignable.contains(s.role), 'Yeh role abhi assign nahi ho sakta');
    }
    final wasActiveAdmin = old != null && old.isActive && old.isAdmin;
    final staysActiveAdmin = s.isActive && s.isAdmin;
    if (wasActiveAdmin && !staysActiveAdmin) {
      final otherAdmins = _staff.where((x) => x.id != s.id && x.isActive && x.isAdmin).length;
      _require(otherAdmins > 0, 'Kam az kam 1 active Manager/Owner hona zaroori hai');
    }

    Staff build(int id) => Staff(id: id, employeeCode: code, name: name, role: s.role, isActive: s.isActive);
    final saved = _upsert<Staff>(_staff, build(s.id), (x) => x.id, build);
    if (newPin != null) {
      _pins[saved.id] = newPin;
      _changed();
    }
    return saved;
  }

  @override
  Future<PaymentMethod> savePaymentMethod(PaymentMethod m) async {
    await Future.delayed(_delay);
    final name = m.name.trim();
    _require(name.isNotEmpty, 'Payment method ka naam likho');
    _require(m.taxPercent >= 0 && m.taxPercent <= 100, 'Tax 0 se 100% ke beech ho');
    _require(!_paymentMethods.any((x) => x.id != m.id && x.name.toLowerCase() == name.toLowerCase()),
        '"$name" pehle se hai');
    if (!m.isActive) {
      final otherActive = _paymentMethods.where((x) => x.id != m.id && x.isActive).length;
      _require(otherActive > 0, 'Kam az kam 1 payment method active hona chahiye');
    }
    PaymentMethod build(int id) => PaymentMethod(id: id, name: name, taxPercent: m.taxPercent, isActive: m.isActive);
    return _upsert<PaymentMethod>(_paymentMethods, build(m.id), (x) => x.id, build);
  }

  @override
  Future<void> deletePaymentMethod(int id) async {
    await Future.delayed(_delay);
    final otherActive = _paymentMethods.where((x) => x.id != id && x.isActive).length;
    _require(otherActive > 0, 'Kam az kam 1 payment method active hona chahiye');
    _paymentMethods.removeWhere((x) => x.id == id);
    _changed();
  }

  @override
  Future<AppSettings> saveSettings(AppSettings s) async {
    await Future.delayed(_delay);
    _require(s.restaurantName.trim().isNotEmpty, 'Restaurant ka naam likho');
    _require(s.serviceChargePercent >= 0 && s.serviceChargePercent <= 100, 'Service charge 0 se 100% ke beech ho');
    _settings = s;
    _changed();
    return s;
  }
}
