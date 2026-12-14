import 'package:cloud_firestore/cloud_firestore.dart';

/// Where a restaurant stands with the PunchIt platform.
enum TenantStatus { pending, active, suspended, rejected }

/// What a restaurant can use right now, after dates are taken into account.
enum TenantAccess { pending, active, expired, suspended, rejected }

/// A subscription plan. Prices are what the platform owner charges; change them here.
class Plan {
  const Plan(this.id, this.name, this.maxDevices, this.monthlyPrice, this.summary);

  final String id;
  final String name;
  final int maxDevices;

  /// Rupees per month; 0 for the trial.
  final int monthlyPrice;
  final String summary;

  static const trial = Plan('trial', 'Trial', 3, 0, '14 days free, up to 3 devices');
  static const basic = Plan('basic', 'Basic', 5, 2999, 'Up to 5 devices');
  static const pro = Plan('pro', 'Pro', 20, 5999, 'Up to 20 devices, priority support');

  static const all = [trial, basic, pro];

  static const trialLength = Duration(days: 14);

  /// How long a device link code works.
  static const linkCodeLife = Duration(minutes: 10);

  static Plan byId(String? id) => all.firstWhere((p) => p.id == id, orElse: () => trial);
}

/// Numbers a restaurant reports so the platform owner can see it is in use.
class TenantUsage {
  const TenantUsage({
    this.staff = 0,
    this.devices = 0,
    this.ordersThisMonth = 0,
    this.lastActiveAt,
  });

  final int staff;
  final int devices;
  final int ordersThisMonth;
  final DateTime? lastActiveAt;

  factory TenantUsage.fromMap(Map<String, dynamic>? m) => TenantUsage(
        staff: (m?['staff'] as num?)?.toInt() ?? 0,
        devices: (m?['devices'] as num?)?.toInt() ?? 0,
        ordersThisMonth: (m?['ordersThisMonth'] as num?)?.toInt() ?? 0,
        lastActiveAt: readTime(m?['lastActiveAt']),
      );

  Map<String, dynamic> toMap() => {
        'staff': staff,
        'devices': devices,
        'ordersThisMonth': ordersThisMonth,
        'lastActiveAt': lastActiveAt == null ? null : Timestamp.fromDate(lastActiveAt!),
      };
}

DateTime? readTime(Object? v) => switch (v) {
      Timestamp t => t.toDate(),
      DateTime d => d,
      String s => DateTime.tryParse(s),
      _ => null,
    };

/// One restaurant on the platform. Its id is the restaurant code staff type when linking a device.
class Tenant {
  const Tenant({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.ownerEmail,
    required this.ownerName,
    required this.phone,
    required this.city,
    required this.status,
    required this.plan,
    required this.createdAt,
    this.approvedAt,
    this.accessUntil,
    this.statusReason = '',
    this.usage = const TenantUsage(),
  });

  final String id;
  final String name;
  final String ownerUid;
  final String ownerEmail;
  final String ownerName;
  final String phone;
  final String city;
  final TenantStatus status;
  final Plan plan;
  final DateTime createdAt;
  final DateTime? approvedAt;

  /// The last moment staff can use the app; set by the platform owner.
  final DateTime? accessUntil;

  /// Shown to the owner when the restaurant is suspended or rejected.
  final String statusReason;

  final TenantUsage usage;

  TenantAccess accessAt(DateTime now) => switch (status) {
        TenantStatus.pending => TenantAccess.pending,
        TenantStatus.rejected => TenantAccess.rejected,
        TenantStatus.suspended => TenantAccess.suspended,
        TenantStatus.active =>
          accessUntil != null && now.isBefore(accessUntil!) ? TenantAccess.active : TenantAccess.expired,
      };

  /// Whole days left, or null without an end date.
  int? daysLeftAt(DateTime now) {
    final end = accessUntil;
    if (end == null) return null;
    final left = end.difference(now);
    return left.isNegative ? 0 : (left.inHours / 24).ceil();
  }

  factory Tenant.fromDoc(String id, Map<String, dynamic> m) => Tenant(
        id: id,
        name: m['name'] as String? ?? '',
        ownerUid: m['ownerUid'] as String? ?? '',
        ownerEmail: m['ownerEmail'] as String? ?? '',
        ownerName: m['ownerName'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        city: m['city'] as String? ?? '',
        status: TenantStatus.values.firstWhere((s) => s.name == m['status'], orElse: () => TenantStatus.pending),
        plan: Plan.byId(m['plan'] as String?),
        createdAt: readTime(m['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        approvedAt: readTime(m['approvedAt']),
        accessUntil: readTime(m['accessUntil']),
        statusReason: m['statusReason'] as String? ?? '',
        usage: TenantUsage.fromMap(m['usage'] as Map<String, dynamic>?),
      );
}

/// A phone or tablet linked to a restaurant; staff sign in on it with their PIN.
class LinkedDevice {
  const LinkedDevice({required this.uid, required this.name, required this.linkedAt});

  final String uid;
  final String name;
  final DateTime linkedAt;

  factory LinkedDevice.fromDoc(String uid, Map<String, dynamic> m) => LinkedDevice(
        uid: uid,
        name: m['name'] as String? ?? 'Device',
        linkedAt: readTime(m['linkedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// A change the platform owner or the restaurant owner made, for the restaurant's history.
class TenantEvent {
  const TenantEvent({required this.at, required this.action, required this.detail, required this.by});

  final DateTime at;
  final String action;
  final String detail;
  final String by;

  factory TenantEvent.fromMap(Map<String, dynamic> m) => TenantEvent(
        at: readTime(m['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        action: m['action'] as String? ?? '',
        detail: m['detail'] as String? ?? '',
        by: m['by'] as String? ?? '',
      );
}

/// A clear message for a rule or input problem in the SaaS screens.
class SaasException implements Exception {
  const SaasException(this.message);

  final String message;

  @override
  String toString() => message;
}
