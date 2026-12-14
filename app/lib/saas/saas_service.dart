import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/firestore_pos_repository.dart';
import '../data/mock_pos_repository.dart';
import 'auth_gateway.dart';
import 'saas_models.dart';

/// Who this phone is signed in as, once the account has been looked up.
sealed class SaasAccount {
  const SaasAccount();
}

/// Nobody is signed in.
class SignedOut extends SaasAccount {
  const SignedOut();
}

/// The PunchIt platform owner.
class PlatformAdmin extends SaasAccount {
  const PlatformAdmin(this.email);
  final String email;
}

/// A restaurant owner. [tenantId] is null until they create their restaurant.
class RestaurantOwner extends SaasAccount {
  const RestaurantOwner(this.email, this.tenantId);
  final String email;
  final String? tenantId;
}

/// A staff phone or tablet linked to a restaurant.
class LinkedStaffDevice extends SaasAccount {
  const LinkedStaffDevice(this.tenantId);
  final String tenantId;
}

/// An anonymous phone that is not linked, or whose link the owner removed.
class UnlinkedDevice extends SaasAccount {
  const UnlinkedDevice({this.wasRemoved = false});
  final bool wasRemoved;
}

/// Restaurants, owners, staff devices and subscriptions on Cloud Firestore.
///
/// Layout (enforced by firestore.rules):
/// - `platform_admins/{uid}`: the platform owner(s); added by hand in the Firebase console
/// - `owners/{uid}`: which restaurant an owner account owns (one each)
/// - `tenants/{code}`: the restaurant, its status, plan and access date
/// - `tenants/{code}/state/main`: the restaurant's workspace (menu, staff, orders)
/// - `tenants/{code}/devices/{uid}`: linked staff devices
/// - `tenants/{code}/link_codes/{code}`: one-time codes to link a device
/// - `tenants/{code}/events/{id}`: history of approvals, plan changes and suspensions
/// - `device_links/{uid}`: which restaurant a linked device belongs to
/// - `platform_notes/{code}`: the platform owner's private notes on a restaurant
class SaasService {
  SaasService(this._db, this.auth, {DateTime Function()? clock, Random? random})
      : _now = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  final FirebaseFirestore _db;
  final AuthGateway auth;
  final DateTime Function() _now;
  final Random _random;

  static const linkCodeLife = Plan.linkCodeLife;

  DateTime now() => _now();

  DocumentReference<Map<String, dynamic>> _tenant(String id) => _db.collection('tenants').doc(id);

  String _requireUid() {
    final uid = auth.uid;
    if (uid == null) throw const SaasException('Sign in first.');
    return uid;
  }

  Future<T> _guard<T>(Future<T> Function() op, {String? denied}) async {
    try {
      return await op();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw SaasException(denied ?? 'You do not have access to do this.');
      }
      if (e.code == 'unavailable') throw const SaasException('No internet. Check the connection and try again.');
      throw SaasException('Something went wrong (${e.code}). Try again.');
    }
  }

  // ---------------------------------------------------------------- accounts

  /// Looks up what the signed-in account is allowed to open.
  Future<SaasAccount> currentAccount() => _guard(() async {
        final uid = auth.uid;
        if (uid == null) return const SignedOut();
        if (auth.isAnonymous) {
          final link = await _db.collection('device_links').doc(uid).get();
          final tenantId = link.data()?['tenantId'] as String?;
          if (tenantId == null) return const UnlinkedDevice();
          final device = await _tenant(tenantId).collection('devices').doc(uid).get();
          if (!device.exists) {
            await link.reference.delete();
            return const UnlinkedDevice(wasRemoved: true);
          }
          return LinkedStaffDevice(tenantId);
        }
        final email = auth.email ?? '';
        final admin = await _db.collection('platform_admins').doc(uid).get();
        if (admin.exists) return PlatformAdmin(email);
        final owner = await _db.collection('owners').doc(uid).get();
        return RestaurantOwner(email, owner.data()?['tenantId'] as String?);
      });

  Future<void> signUpOwner(String email, String password) => auth.signUp(email, password);

  Future<void> signIn(String email, String password) => auth.signIn(email, password);

  Future<void> sendPasswordReset(String email) => auth.sendPasswordReset(email);

  Future<void> signOut() => auth.signOut();

  // ------------------------------------------------------------- restaurants

  static const _codeLetters = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  String _newCode() => List.generate(6, (_) => _codeLetters[_random.nextInt(_codeLetters.length)]).join();

  /// Creates the owner's restaurant, waiting for platform approval. Returns its restaurant code.
  Future<String> createRestaurant({
    required String restaurantName,
    required String ownerName,
    required String phone,
    required String city,
    required String ownerPin,
  }) async {
    final uid = _requireUid();
    if (auth.isAnonymous) throw const SaasException('Sign in with your e-mail first.');
    if (restaurantName.trim().length < 2) throw const SaasException('Enter the restaurant name.');
    if (ownerName.trim().isEmpty) throw const SaasException('Enter your name.');
    if (!RegExp(r'^\+?[0-9 -]{7,15}$').hasMatch(phone.trim())) {
      throw const SaasException('Enter a valid phone number.');
    }
    if (city.trim().isEmpty) throw const SaasException('Enter the city.');
    if (!RegExp(r'^\d{4}$').hasMatch(ownerPin)) throw const SaasException('PIN must be 4 digits.');

    final existing = await _guard(() => _db.collection('owners').doc(uid).get());
    if (existing.exists) throw const SaasException('This account already has a restaurant.');

    final workspace = MockPosRepository.newRestaurantJson(
      restaurantName: restaurantName,
      ownerName: ownerName,
      ownerPin: ownerPin,
    );
    // A taken code makes the write an update, which the rules refuse; try another code.
    for (var attempt = 0; attempt < 4; attempt++) {
      final code = _newCode();
      final tenant = _tenant(code);
      final batch = _db.batch()
        ..set(tenant, {
          'name': restaurantName.trim(),
          'ownerUid': uid,
          'ownerEmail': auth.email ?? '',
          'ownerName': ownerName.trim(),
          'phone': phone.trim(),
          'city': city.trim(),
          'status': TenantStatus.pending.name,
          'plan': Plan.trial.id,
          'createdAt': FieldValue.serverTimestamp(),
          'usage': const TenantUsage(staff: 1).toMap(),
        })
        ..set(_db.collection('owners').doc(uid), {
          'tenantId': code,
          'createdAt': FieldValue.serverTimestamp(),
        })
        ..set(tenant.collection('state').doc('main'), {
          'json': workspace,
          'updated_at': FieldValue.serverTimestamp(),
        })
        ..set(tenant.collection('events').doc(), {
          'at': FieldValue.serverTimestamp(),
          'action': 'Signed up',
          'detail': 'Waiting for approval',
          'by': auth.email ?? '',
        });
      try {
        await batch.commit();
        return code;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied' || attempt == 3) {
          throw SaasException(e.code == 'permission-denied'
              ? 'Could not create the restaurant. Try again.'
              : 'Could not create the restaurant (${e.code}). Try again.');
        }
      }
    }
    throw const SaasException('Could not create the restaurant. Try again.');
  }

  Stream<Tenant?> watchTenant(String id) => _tenant(id)
      .snapshots()
      .map((s) => s.data() == null ? null : Tenant.fromDoc(s.id, s.data()!));

  Future<Tenant?> getTenant(String id) => _guard(() async {
        final s = await _tenant(id).get();
        return s.data() == null ? null : Tenant.fromDoc(s.id, s.data()!);
      });

  /// Owner edits the restaurant's contact details.
  Future<void> updateRestaurantDetails(String id, {required String name, required String phone, required String city}) =>
      _guard(() => _tenant(id).update({'name': name.trim(), 'phone': phone.trim(), 'city': city.trim()}));

  /// The restaurant's workspace, opened for this owner or linked device.
  FirestorePosRepository openWorkspace(String tenantId) =>
      FirestorePosRepository(_db, path: 'tenants/$tenantId/state/main', cacheFirst: true, sampleOrders: false);

  /// Shows the platform owner that the restaurant is in use.
  Future<void> reportUsage(String tenantId, TenantUsage usage) =>
      _guard(() => _tenant(tenantId).update({'usage': usage.toMap()}));

  // ----------------------------------------------------------------- devices

  Stream<List<LinkedDevice>> watchDevices(String tenantId) => _tenant(tenantId)
      .collection('devices')
      .orderBy('linkedAt')
      .snapshots()
      .map((q) => [for (final d in q.docs) LinkedDevice.fromDoc(d.id, d.data())]);

  /// A one-time code, valid for [linkCodeLife], that links one phone or tablet.
  Future<String> createLinkCode(String tenantId) => _guard(() async {
        final tenant = await getTenant(tenantId);
        if (tenant == null) throw const SaasException('Restaurant not found.');
        if (tenant.accessAt(_now()) != TenantAccess.active) {
          throw const SaasException('Devices can be linked once the restaurant is active.');
        }
        final devices = await _tenant(tenantId).collection('devices').get();
        if (devices.size >= tenant.plan.maxDevices) {
          throw SaasException('The ${tenant.plan.name} plan allows ${tenant.plan.maxDevices} devices. '
              'Remove a device or upgrade the plan.');
        }
        final code = List.generate(6, (_) => _random.nextInt(10)).join();
        await _tenant(tenantId).collection('link_codes').doc(code).set({
          'createdAt': FieldValue.serverTimestamp(),
          'expiresAt': Timestamp.fromDate(_now().add(linkCodeLife)),
        });
        return code;
      });

  /// Links this phone to a restaurant with the restaurant code and a link code from the owner.
  Future<void> linkThisDevice({
    required String restaurantCode,
    required String linkCode,
    required String deviceName,
  }) async {
    final tenantId = restaurantCode.trim().toUpperCase();
    final code = linkCode.trim();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(tenantId)) throw const SaasException('Restaurant code has 6 letters and numbers.');
    if (!RegExp(r'^\d{6}$').hasMatch(code)) throw const SaasException('Link code has 6 digits.');
    if (deviceName.trim().isEmpty) throw const SaasException('Give this device a name, e.g. Counter tablet.');
    if (auth.uid == null || !auth.isAnonymous) {
      if (auth.uid != null) await auth.signOut();
      await auth.signInAnonymously();
    }
    final uid = _requireUid();
    final tenant = _tenant(tenantId);
    final batch = _db.batch()
      ..set(tenant.collection('devices').doc(uid), {
        'name': deviceName.trim(),
        'linkedAt': FieldValue.serverTimestamp(),
        'linkCode': code,
      })
      ..delete(tenant.collection('link_codes').doc(code))
      ..set(_db.collection('device_links').doc(uid), {'tenantId': tenantId});
    await _guard(batch.commit,
        denied: 'Restaurant code or link code is wrong, or the link code has expired. Ask the owner for a new code.');
  }

  /// Owner removes a device; it is signed out of the restaurant at its next start.
  Future<void> removeDevice(String tenantId, String deviceUid) =>
      _guard(() => _tenant(tenantId).collection('devices').doc(deviceUid).delete());

  /// This device leaves its restaurant and signs out.
  Future<void> unlinkThisDevice(String tenantId) async {
    final uid = _requireUid();
    await _guard(() async {
      await _tenant(tenantId).collection('devices').doc(uid).delete();
      await _db.collection('device_links').doc(uid).delete();
    });
    await auth.signOut();
  }

  /// Deletes the owner's restaurant (menu, staff, orders, devices, history) and their account.
  /// Linked devices are sent back to the welcome screen at their next start.
  /// The password is checked first, so a wrong one deletes nothing.
  Future<void> deleteRestaurantAndAccount({required String password}) async {
    final uid = _requireUid();
    if (auth.isAnonymous) throw const SaasException('Only an owner account can be deleted.');
    await auth.reauthenticate(password);
    await _guard(() async {
      final owner = await _db.collection('owners').doc(uid).get();
      final tenantId = owner.data()?['tenantId'] as String?;
      if (tenantId != null) {
        final tenant = _tenant(tenantId);
        // Children first: the rules check ownership on the restaurant document.
        for (final name in ['devices', 'link_codes', 'events', 'state']) {
          final docs = await tenant.collection(name).get();
          for (final d in docs.docs) {
            await d.reference.delete();
          }
        }
        await tenant.delete();
      }
      if (owner.exists) await owner.reference.delete();
    }, denied: 'Could not delete the restaurant. Try again.');
    await auth.deleteCurrentUser();
  }

  // ---------------------------------------------------------------- platform

  Stream<List<Tenant>> watchAllTenants() => _db
      .collection('tenants')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((q) => [for (final d in q.docs) Tenant.fromDoc(d.id, d.data())]);

  Stream<List<TenantEvent>> watchEvents(String tenantId) => _tenant(tenantId)
      .collection('events')
      .orderBy('at', descending: true)
      .limit(50)
      .snapshots()
      .map((q) => [for (final d in q.docs) TenantEvent.fromMap(d.data())]);

  Future<void> _adminUpdate(String tenantId, Map<String, Object?> fields, String action, String detail) =>
      _guard(() async {
        final tenant = _tenant(tenantId);
        final batch = _db.batch()
          ..update(tenant, fields)
          ..set(tenant.collection('events').doc(), {
            'at': FieldValue.serverTimestamp(),
            'action': action,
            'detail': detail,
            'by': auth.email ?? 'PunchIt',
          });
        await batch.commit();
      });

  /// Approves a new restaurant with a free trial.
  Future<void> approve(String tenantId) => _adminUpdate(tenantId, {
        'status': TenantStatus.active.name,
        'plan': Plan.trial.id,
        'approvedAt': FieldValue.serverTimestamp(),
        'accessUntil': Timestamp.fromDate(_now().add(Plan.trialLength)),
        'statusReason': '',
      }, 'Approved', '${Plan.trialLength.inDays}-day trial started');

  Future<void> reject(String tenantId, String reason) => _adminUpdate(tenantId, {
        'status': TenantStatus.rejected.name,
        'statusReason': reason.trim(),
      }, 'Rejected', reason.trim());

  /// Blocks the restaurant at once; its staff devices lose access.
  Future<void> suspend(String tenantId, String reason) => _adminUpdate(tenantId, {
        'status': TenantStatus.suspended.name,
        'statusReason': reason.trim(),
      }, 'Suspended', reason.trim());

  Future<void> reactivate(String tenantId) => _adminUpdate(tenantId, {
        'status': TenantStatus.active.name,
        'statusReason': '',
      }, 'Reactivated', '');

  /// Adds [days] of access from today or from the current end date, whichever is later.
  Future<void> extendAccess(Tenant tenant, int days) {
    final now = _now();
    final from = tenant.accessUntil != null && tenant.accessUntil!.isAfter(now) ? tenant.accessUntil! : now;
    final until = from.add(Duration(days: days));
    return _adminUpdate(tenant.id, {
      'accessUntil': Timestamp.fromDate(until),
    }, 'Access extended', '+$days days, until ${until.toIso8601String().substring(0, 10)}');
  }

  Future<void> setPlan(String tenantId, Plan plan) =>
      _adminUpdate(tenantId, {'plan': plan.id}, 'Plan changed', plan.name);

  /// Private notes about a restaurant; only the platform owner can read them.
  Stream<String> watchNotes(String tenantId) =>
      _db.collection('platform_notes').doc(tenantId).snapshots().map((s) => s.data()?['notes'] as String? ?? '');

  Future<void> setNotes(String tenantId, String notes) =>
      _guard(() => _db.collection('platform_notes').doc(tenantId).set({'notes': notes.trim()}));
}
