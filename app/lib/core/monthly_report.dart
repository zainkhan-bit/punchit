import '../models/models.dart';

/// One month of sales, voids and cancellations, in device local time.
class MonthlyReport {
  final int year;
  final int month;

  /// Paid orders closed in the month.
  final List<PlacedOrder> paid;
  final List<({PlacedOrder order, CartItem line})> voided;
  final List<PlacedOrder> cancelled;

  MonthlyReport._(this.year, this.month, this.paid, this.voided, this.cancelled);

  factory MonthlyReport.build(List<PlacedOrder> orders, {required int year, required int month}) {
    bool inMonth(DateTime? t) {
      final local = t?.toLocal();
      return local != null && local.year == year && local.month == month;
    }

    return MonthlyReport._(
      year,
      month,
      [for (final o in orders) if (o.isPaid && inMonth(o.closedAt)) o],
      [
        for (final o in orders)
          for (final line in o.items)
            if (inMonth(line.voided?.at)) (order: o, line: line),
      ],
      [for (final o in orders) if (inMonth(o.cancelled?.at)) o],
    );
  }

  bool get isEmpty => paid.isEmpty && voided.isEmpty && cancelled.isEmpty;

  double get sales => paid.fold(0.0, (sum, o) => sum + o.total);

  double get averageBill => paid.isEmpty ? 0 : sales / paid.length;

  double get taxCollected => paid.fold(0.0, (sum, o) => sum + o.tax);

  int get voidedQuantity => voided.fold(0, (sum, v) => sum + v.line.quantity);

  double get voidedAmount => voided.fold(0.0, (sum, v) => sum + v.line.lineTotal);

  /// Day of the month → sales that day; days without sales are left out.
  Map<int, double> get salesByDay {
    final map = <int, double>{};
    for (final o in paid) {
      final day = o.closedAt!.toLocal().day;
      map[day] = (map[day] ?? 0) + o.total;
    }
    return Map.fromEntries(map.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  }

  /// Payment method → orders and total, highest total first.
  List<({String name, int orders, double total})> get byMethod =>
      _group(paid, (o) => o.paymentMethod?.name ?? 'Unspecified');

  /// Server → orders and total, highest total first.
  List<({String name, int orders, double total})> get byServer =>
      _group(paid, (o) => o.server.name);

  /// Items sold (voided lines excluded), by amount, at most [limit].
  List<({String name, int quantity, double amount})> topItems({int limit = 10}) {
    final qty = <String, int>{};
    final amount = <String, double>{};
    for (final o in paid) {
      for (final line in o.liveItems) {
        // Sizes count separately: a Large pizza sells differently from a Small one.
        final name = line.title;
        qty[name] = (qty[name] ?? 0) + line.quantity;
        amount[name] = (amount[name] ?? 0) + line.lineTotal;
      }
    }
    final rows = [
      for (final name in qty.keys) (name: name, quantity: qty[name]!, amount: amount[name]!),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    return rows.take(limit).toList();
  }

  static List<({String name, int orders, double total})> _group(
      List<PlacedOrder> orders, String Function(PlacedOrder) key) {
    final count = <String, int>{};
    final total = <String, double>{};
    for (final o in orders) {
      final k = key(o);
      count[k] = (count[k] ?? 0) + 1;
      total[k] = (total[k] ?? 0) + o.total;
    }
    return [
      for (final k in count.keys) (name: k, orders: count[k]!, total: total[k]!),
    ]..sort((a, b) => b.total.compareTo(a.total));
  }
}
