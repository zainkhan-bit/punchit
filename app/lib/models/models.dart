enum OrderType { dineIn, takeaway }

enum TableStatus { free, occupied, billed }

enum StationType { item, expo }

double _toDouble(dynamic v) => v == null ? 0 : double.parse(v.toString());
bool _toBool(dynamic v) => v == true || v == 1 || v == '1';

class StaffRoles {
  static const superAdmin = 'super_admin';
  static const owner = 'owner';
  static const manager = 'manager';
  static const waiter = 'waiter';
  static const server = 'server';
  static const kitchen = 'kitchen';
  static const cashier = 'cashier';
  static const inventoryManager = 'inventory_manager';
  static const accountant = 'accountant';

  /// Roles that can be assigned now; the others stay only for older records.
  static const assignable = [server, kitchen, manager, owner];

  static bool canSignIn(String role) => assignable.contains(role) || role == superAdmin;

  static const all = [
    superAdmin,
    owner,
    manager,
    waiter,
    server,
    kitchen,
    cashier,
    inventoryManager,
    accountant,
  ];

  static String label(String role) => switch (role) {
    superAdmin => 'Super Admin',
    owner => 'Owner',
    manager => 'Manager',
    waiter || server => 'Server',
    kitchen => 'Kitchen',
    cashier => 'Cashier',
    inventoryManager => 'Inventory Manager',
    accountant => 'Accountant',
    _ => role,
  };
}

class Staff {
  final int id;
  final String employeeCode;
  final String name;
  final String role;
  final bool isActive;

  const Staff({
    required this.id,
    required this.employeeCode,
    required this.name,
    required this.role,
    this.isActive = true,
  });

  bool get isAdmin =>
      role == StaffRoles.manager ||
      role == StaffRoles.owner ||
      role == StaffRoles.superAdmin;

  /// Kitchen staff and admins can move tickets through the kitchen.
  bool get canRunKitchen => role == StaffRoles.kitchen || isAdmin;

  factory Staff.fromJson(Map<String, dynamic> j) => Staff(
    id: j['id'],
    employeeCode: j['employee_code'],
    name: j['name'],
    role: j['role'],
    isActive: j['is_active'] == null ? true : _toBool(j['is_active']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'employee_code': employeeCode,
    'name': name,
    'role': role,
    'is_active': isActive,
  };
}

class Station {
  final int id;
  final String name;
  final StationType type;
  final String? printerIp;
  final int printerPort;
  final bool isActive;

  const Station({
    required this.id,
    required this.name,
    this.type = StationType.item,
    this.printerIp,
    this.printerPort = 9100,
    this.isActive = true,
  });

  factory Station.fromJson(Map<String, dynamic> j) => Station(
    id: j['id'],
    name: j['name'],
    type: j['station_type'] == 'expo' ? StationType.expo : StationType.item,
    printerIp: j['printer_ip'],
    printerPort: j['printer_port'] ?? 9100,
    isActive: _toBool(j['is_active']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'station_type': type.name,
    'printer_ip': printerIp,
    'printer_port': printerPort,
    'is_active': isActive,
  };
}

class MenuCategory {
  final int id;
  final String name;
  final int? stationId;
  final int sortOrder;

  const MenuCategory({
    required this.id,
    required this.name,
    this.stationId,
    this.sortOrder = 0,
  });

  factory MenuCategory.fromJson(Map<String, dynamic> j) => MenuCategory(
    id: j['id'],
    name: j['name'],
    stationId: j['station_id'],
    sortOrder: j['sort_order'] ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'station_id': stationId,
    'sort_order': sortOrder,
  };
}

class ModifierOption {
  final int id;
  final String name;
  final double price;
  final bool isAvailable;

  const ModifierOption({
    required this.id,
    required this.name,
    this.price = 0,
    this.isAvailable = true,
  });

  factory ModifierOption.fromJson(Map<String, dynamic> j) => ModifierOption(
    id: j['id'],
    name: j['name'],
    price: _toDouble(j['price']),
    isAvailable:
    j['is_available'] == null ? true : _toBool(j['is_available']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'is_available': isAvailable,
  };
}

/// One size of a product with its own full price, e.g. Pizza Small / Medium / Large.
class ItemSize {
  final int id;
  final String name;
  final double price;
  final bool isAvailable;

  const ItemSize({
    required this.id,
    required this.name,
    required this.price,
    this.isAvailable = true,
  });

  ItemSize copyWith({int? id, String? name, double? price, bool? isAvailable}) => ItemSize(
        id: id ?? this.id,
        name: name ?? this.name,
        price: price ?? this.price,
        isAvailable: isAvailable ?? this.isAvailable,
      );

  factory ItemSize.fromJson(Map<String, dynamic> j) => ItemSize(
        id: j['id'],
        name: j['name'],
        price: _toDouble(j['price']),
        isAvailable: j['is_available'] == null ? true : _toBool(j['is_available']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'is_available': isAvailable,
      };
}

class ModifierGroup {
  final int id;
  final String name;
  final int minSelect;
  final int maxSelect;
  final List<ModifierOption> options;

  const ModifierGroup({
    required this.id,
    required this.name,
    required this.minSelect,
    required this.maxSelect,
    required this.options,
  });

  bool get isSingle => maxSelect == 1;

  List<ModifierOption> get availableOptions =>
      options.where((o) => o.isAvailable).toList();

  factory ModifierGroup.fromJson(Map<String, dynamic> j) => ModifierGroup(
    id: j['id'],
    name: j['name'],
    minSelect: j['min_select'],
    maxSelect: j['max_select'],
    options: ((j['options'] ?? []) as List)
        .map((o) => ModifierOption.fromJson(o))
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'min_select': minSelect,
    'max_select': maxSelect,
    'options': options.map((o) => o.toJson()).toList(),
  };
}

class MenuItem {
  final int id;
  final int categoryId;
  final String name;
  final double price;
  final int? stationId;
  final bool isAvailable;
  final List<ModifierGroup> modifierGroups;

  /// Sizes with their own prices. Empty: the product has one size at [price].
  final List<ItemSize> sizes;

  const MenuItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.price,
    this.stationId,
    this.isAvailable = true,
    this.modifierGroups = const [],
    this.sizes = const [],
  });

  bool get hasSizes => sizes.isNotEmpty;

  List<ItemSize> get availableSizes => sizes.where((s) => s.isAvailable).toList();

  /// Options open before adding: a size to choose or option groups.
  bool get hasOptions => modifierGroups.isNotEmpty || hasSizes;

  /// The lowest price a customer can pay, for "from Rs …" on the menu.
  double get startingPrice {
    final live = availableSizes;
    if (live.isEmpty) return hasSizes ? sizes.map((s) => s.price).reduce((a, b) => a < b ? a : b) : price;
    return live.map((s) => s.price).reduce((a, b) => a < b ? a : b);
  }

  MenuItem copyWith({
    int? id,
    int? categoryId,
    String? name,
    double? price,
    int? stationId,
    bool clearStation = false,
    bool? isAvailable,
    List<ModifierGroup>? modifierGroups,
    List<ItemSize>? sizes,
  }) =>
      MenuItem(
        id: id ?? this.id,
        categoryId: categoryId ?? this.categoryId,
        name: name ?? this.name,
        price: price ?? this.price,
        stationId: clearStation ? null : (stationId ?? this.stationId),
        isAvailable: isAvailable ?? this.isAvailable,
        modifierGroups: modifierGroups ?? this.modifierGroups,
        sizes: sizes ?? this.sizes,
      );

  MenuItem withGroups(List<ModifierGroup> groups) => copyWith(modifierGroups: groups);

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
    id: j['id'],
    categoryId: j['category_id'],
    name: j['name'],
    price: _toDouble(j['price']),
    stationId: j['station_id'],
    isAvailable: _toBool(j['is_available']),
    modifierGroups: ((j['modifier_groups'] ?? []) as List)
        .map((g) => ModifierGroup.fromJson(g))
        .toList(),
    sizes: [for (final s in (j['sizes'] ?? const []) as List) ItemSize.fromJson(s)],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'category_id': categoryId,
    'name': name,
    'price': price,
    'station_id': stationId,
    'is_available': isAvailable,
    'modifier_group_ids': modifierGroups.map((g) => g.id).toList(),
    if (sizes.isNotEmpty) 'sizes': sizes.map((s) => s.toJson()).toList(),
  };
}

class Hall {
  final int id;
  final String name;

  const Hall({required this.id, required this.name});

  factory Hall.fromJson(Map<String, dynamic> j) =>
      Hall(id: j['id'], name: j['name']);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class DiningTable {
  final int id;
  final int hallId;
  final int tableNumber;
  final int capacity;
  final TableStatus status;

  /// Position in the hall's list as the manager arranged it; 0 = not arranged yet.
  final int sortOrder;

  const DiningTable({
    required this.id,
    required this.hallId,
    required this.tableNumber,
    required this.capacity,
    this.status = TableStatus.free,
    this.sortOrder = 0,
  });

  DiningTable withStatus(TableStatus s) => DiningTable(
    id: id,
    hallId: hallId,
    tableNumber: tableNumber,
    capacity: capacity,
    status: s,
    sortOrder: sortOrder,
  );

  DiningTable withSortOrder(int order) => DiningTable(
    id: id,
    hallId: hallId,
    tableNumber: tableNumber,
    capacity: capacity,
    status: status,
    sortOrder: order,
  );

  /// Arranged tables first in the manager's order; tables never arranged follow by number.
  static int compare(DiningTable a, DiningTable b) {
    final byOrder = (a.sortOrder == 0 ? 1 << 30 : a.sortOrder)
        .compareTo(b.sortOrder == 0 ? 1 << 30 : b.sortOrder);
    return byOrder != 0 ? byOrder : a.tableNumber.compareTo(b.tableNumber);
  }

  factory DiningTable.fromJson(Map<String, dynamic> j) => DiningTable(
    id: j['id'],
    hallId: j['hall_id'],
    tableNumber: j['table_number'],
    capacity: j['capacity'],
    status: switch (j['order_status']) {
      'open' => TableStatus.occupied,
      'billed' => TableStatus.billed,
      _ => TableStatus.free,
    },
    sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'hall_id': hallId,
    'table_number': tableNumber,
    'capacity': capacity,
    if (sortOrder != 0) 'sort_order': sortOrder,
  };
}

class PaymentMethod {
  final int id;
  final String name;
  final double taxPercent;
  final bool isActive;

  const PaymentMethod({
    required this.id,
    required this.name,
    required this.taxPercent,
    this.isActive = true,
  });

  factory PaymentMethod.fromJson(Map<String, dynamic> j) => PaymentMethod(
    id: j['id'],
    name: j['name'],
    taxPercent: _toDouble(j['tax_percent']),
    isActive: _toBool(j['is_active']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'tax_percent': taxPercent,
    'is_active': isActive,
  };
}

class AppSettings {
  final String restaurantName;
  final double serviceChargePercent;
  final bool serviceChargeDineInOnly;
  final String receiptFooter;

  const AppSettings({
    required this.restaurantName,
    this.serviceChargePercent = 0,
    this.serviceChargeDineInOnly = true,
    this.receiptFooter = '',
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    restaurantName: j['restaurant_name'],
    serviceChargePercent: _toDouble(j['service_charge_percent']),
    serviceChargeDineInOnly: _toBool(j['service_charge_dine_in_only']),
    receiptFooter: j['receipt_footer'] ?? '',
  );

  Map<String, dynamic> toJson() => {
    'restaurant_name': restaurantName,
    'service_charge_percent': serviceChargePercent,
    'service_charge_dine_in_only': serviceChargeDineInOnly,
    'receipt_footer': receiptFooter,
  };
}

/// Who approved a void or cancel, when, and why.
class Approval {
  final int approverId;
  final String approverName;
  final DateTime at;
  final String reason;

  const Approval({
    required this.approverId,
    required this.approverName,
    required this.at,
    required this.reason,
  });

  factory Approval.fromJson(Map<String, dynamic> j) => Approval(
    approverId: j['approver_id'],
    approverName: j['approver_name'],
    at: DateTime.parse(j['at']),
    reason: j['reason'],
  );

  Map<String, dynamic> toJson() => {
    'approver_id': approverId,
    'approver_name': approverName,
    'at': at.toIso8601String(),
    'reason': reason,
  };
}

class CartItem {
  final MenuItem item;

  /// The chosen size, for products with sizes.
  final ItemSize? size;
  final List<ModifierOption> modifiers;
  int quantity;
  String note;

  /// Set once the line is sent: its number in the order and its KOT batch.
  int lineId;
  int batch;
  Approval? voided;

  CartItem({
    required this.item,
    this.size,
    required this.modifiers,
    this.quantity = 1,
    this.note = '',
    this.lineId = 0,
    this.batch = 0,
    this.voided,
  });

  bool get isVoided => voided != null;

  /// The product name with its size, e.g. "Fajita Pizza (Large)".
  String get title => size == null ? item.name : '${item.name} (${size!.name})';

  double get basePrice => size?.price ?? item.price;

  double get unitTotal =>
      basePrice + modifiers.fold(0.0, (sum, m) => sum + m.price);

  double get lineTotal => unitTotal * quantity;

  Map<String, dynamic> toJson() => {
    'menu_item_id': item.id,
    if (size != null) 'size_id': size!.id,
    'quantity': quantity,
    'note': note.isEmpty ? null : note,
    'modifier_option_ids': modifiers.map((m) => m.id).toList(),
  };
}

enum OrderStatus { open, billed, paid, cancelled }

enum KitchenStatus { pending, preparing, ready, served }

/// One kitchen order ticket (KOT): the lines sent together in one batch.
class KitchenTicket {
  final int batch;
  KitchenStatus status;
  int? completedById;
  final DateTime createdAt;
  final int addedById;
  final String addedByName;

  KitchenTicket({
    required this.batch,
    this.status = KitchenStatus.pending,
    this.completedById,
    required this.createdAt,
    required this.addedById,
    required this.addedByName,
  });

  bool get isAddOn => batch > 1;

  factory KitchenTicket.fromJson(Map<String, dynamic> j) => KitchenTicket(
    batch: j['batch'],
    status: KitchenStatus.values.byName(j['status']),
    completedById: j['completed_by_id'] as int?,
    createdAt: DateTime.parse(j['created_at']),
    addedById: j['added_by_id'],
    addedByName: j['added_by_name'],
  );

  Map<String, dynamic> toJson() => {
    'batch': batch,
    'status': status.name,
    if (completedById != null) 'completed_by_id': completedById,
    'created_at': createdAt.toIso8601String(),
    'added_by_id': addedById,
    'added_by_name': addedByName,
  };
}

/// An order open on one device: others see it read-only until [until] passes or it is released.
class OrderLock {
  final String session;
  final int staffId;
  final String staffName;
  final DateTime until;

  const OrderLock({
    required this.session,
    required this.staffId,
    required this.staffName,
    required this.until,
  });

  bool isLiveAt(DateTime now) => until.isAfter(now);

  factory OrderLock.fromJson(Map<String, dynamic> j) => OrderLock(
    session: j['session'],
    staffId: j['staff_id'],
    staffName: j['staff_name'],
    until: DateTime.parse(j['until']),
  );

  Map<String, dynamic> toJson() => {
    'session': session,
    'staff_id': staffId,
    'staff_name': staffName,
    'until': until.toIso8601String(),
  };
}

/// A staff member signed in on one device. Managers and owners see the live list.
class SignedInSession {
  final String session;
  final int staffId;
  final String staffName;
  final String employeeCode;
  final String role;
  final DateTime signedInAt;
  final DateTime lastSeen;

  const SignedInSession({
    required this.session,
    required this.staffId,
    required this.staffName,
    required this.employeeCode,
    required this.role,
    required this.signedInAt,
    required this.lastSeen,
  });

  /// A device that stops reporting (closed app, no internet) drops off after this.
  static const timeout = Duration(minutes: 3);

  /// How often a signed-in device reports that it is still there.
  static const heartbeat = Duration(seconds: 60);

  bool isLiveAt(DateTime now) => now.difference(lastSeen) < timeout;

  factory SignedInSession.fromJson(Map<String, dynamic> j) => SignedInSession(
    session: j['session'],
    staffId: j['staff_id'],
    staffName: j['staff_name'],
    employeeCode: j['employee_code'],
    role: j['role'],
    signedInAt: DateTime.parse(j['signed_in_at']),
    lastSeen: DateTime.parse(j['last_seen']),
  );

  Map<String, dynamic> toJson() => {
    'session': session,
    'staff_id': staffId,
    'staff_name': staffName,
    'employee_code': employeeCode,
    'role': role,
    'signed_in_at': signedInAt.toIso8601String(),
    'last_seen': lastSeen.toIso8601String(),
  };
}

/// A connection problem the top banner tells staff about.
enum SyncIssue {
  none,

  /// The device cannot reach the server; changes stay on this phone.
  offline,

  /// An order or change has been waiting on the network for too long.
  stuck,
}

class PlacedOrder {
  final int id;
  final OrderType type;
  Hall? hall;
  DiningTable? table;
  final Staff server;
  final String customerName;
  final String customerPhone;
  final List<CartItem> items;
  final DateTime createdAt;

  OrderStatus status;
  final List<KitchenTicket> tickets = [];
  Approval? cancelled;
  OrderLock? lock;

  PaymentMethod? paymentMethod;
  double discount = 0;
  double serviceCharge = 0;
  double taxPercent = 0;
  double tax = 0;
  double total = 0;
  double amountReceived = 0;
  String paymentReference = '';
  DateTime? closedAt;

  PlacedOrder({
    required this.id,
    required this.type,
    this.hall,
    this.table,
    required this.server,
    this.customerName = '',
    this.customerPhone = '',
    required this.items,
    this.status = OrderStatus.open,
    KitchenStatus kitchenStatus = KitchenStatus.pending,
    List<KitchenTicket>? tickets,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now() {
    // Orders saved before KOT batches: number the lines and make them KOT #1.
    for (var i = 0; i < items.length; i++) {
      if (items[i].lineId == 0) items[i].lineId = i + 1;
      if (items[i].batch == 0) items[i].batch = 1;
    }
    this.tickets.addAll(tickets ??
        [
          KitchenTicket(
            batch: 1,
            status: kitchenStatus,
            createdAt: this.createdAt,
            addedById: server.id,
            addedByName: server.name,
          ),
        ]);
  }

  bool get isDineIn => type == OrderType.dineIn;

  /// A dine-in order sent while every table was full; a table is assigned later.
  bool get awaitsTable => isDineIn && table == null;
  bool get isPaid => status == OrderStatus.paid;

  bool get isActive =>
      status == OrderStatus.open || status == OrderStatus.billed;

  /// Lines that count: voided lines stay for history but leave the bill.
  Iterable<CartItem> get liveItems => items.where((c) => !c.isVoided);

  Iterable<CartItem> linesOf(int batch) => items.where((c) => c.batch == batch);

  /// Furthest-behind ticket that still has food on it; served when all are.
  KitchenStatus get kitchenStatus {
    final open = tickets.where((t) => linesOf(t.batch).any((c) => !c.isVoided));
    if (open.isEmpty) return KitchenStatus.served;
    return open.map((t) => t.status).reduce((a, b) => a.index <= b.index ? a : b);
  }

  int get itemCount => liveItems.fold(0, (sum, c) => sum + c.quantity);
  double get subtotal => liveItems.fold(0.0, (sum, c) => sum + c.lineTotal);
  double get change => amountReceived - total;

  String get label => isDineIn
      ? (awaitsTable ? 'Dine-in · Table waiting' : '${hall?.name ?? 'Hall'} · T${table?.tableNumber ?? '-'}')
      : (customerName.isEmpty ? 'Takeaway' : 'Takeaway · $customerName');

  String get title => '#$id · $label';

  String get statusLabel => switch (status) {
    OrderStatus.paid => 'Paid · ${paymentMethod?.name ?? ''}',
    OrderStatus.cancelled => 'Cancelled',
    OrderStatus.billed => 'Bill printed · Payment pending',
    OrderStatus.open => switch (kitchenStatus) {
      KitchenStatus.pending => 'Sent to kitchen',
      KitchenStatus.preparing => 'Preparing',
      KitchenStatus.ready =>
      isDineIn ? 'Ready to serve' : 'Ready · Waiting for pickup',
      KitchenStatus.served => 'Served · Payment pending',
    },
  };
}
