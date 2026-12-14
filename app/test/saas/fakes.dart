import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:punchit_app/saas/auth_gateway.dart';
import 'package:punchit_app/saas/saas_models.dart';
import 'package:punchit_app/saas/saas_service.dart';

/// E-mail accounts and anonymous devices in memory, like Firebase Authentication.
class FakeAuth implements AuthGateway {
  FakeAuth([Map<String, ({String uid, String password})>? accounts]) : accounts = accounts ?? {};

  /// Shared by every phone on one [FakeCloud], like one Firebase project.
  final Map<String, ({String uid, String password})> accounts;
  final _changes = StreamController<void>.broadcast();
  String? _uid;
  String? _email;
  bool _anonymous = false;
  static int _next = 1;

  @override
  String? get uid => _uid;

  @override
  String? get email => _email;

  @override
  bool get isAnonymous => _anonymous;

  @override
  Stream<void> get changes async* {
    yield null;
    yield* _changes.stream;
  }

  @override
  Future<void> restore() async {}

  void _set(String? uid, String? email, bool anonymous) {
    _uid = uid;
    _email = email;
    _anonymous = anonymous;
    _changes.add(null);
  }

  @override
  Future<void> signUp(String email, String password) async {
    final key = email.trim().toLowerCase();
    if (accounts.containsKey(key)) throw SaasException(authMessage('email-already-in-use'));
    if (password.length < 6) throw SaasException(authMessage('weak-password'));
    final uid = 'user-${_next++}';
    accounts[key] = (uid: uid, password: password);
    _set(uid, key, false);
  }

  @override
  Future<void> signIn(String email, String password) async {
    final a = accounts[email.trim().toLowerCase()];
    if (a == null || a.password != password) throw SaasException(authMessage('invalid-credential'));
    _set(a.uid, email.trim().toLowerCase(), false);
  }

  @override
  Future<void> signInAnonymously() async => _set('device-${_next++}', null, true);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async => _set(null, null, false);

  @override
  Future<void> reauthenticate(String password) async {
    final a = accounts[_email];
    if (a == null || a.password != password) throw SaasException(authMessage('wrong-password'));
  }

  @override
  Future<void> deleteCurrentUser() async {
    accounts.remove(_email);
    _set(null, null, false);
  }
}

/// One fake Firebase project, and a "phone" on it with its own sign-in and clock.
class FakeCloud {
  final db = FakeFirebaseFirestore();
  final accounts = <String, ({String uid, String password})>{};
  DateTime now = DateTime(2026, 12, 14, 12);

  SaasService phone([FakeAuth? auth]) => SaasService(db, auth ?? FakeAuth(accounts), clock: () => now);

  /// Makes [uid] a platform owner, as done by hand in the Firebase console.
  Future<void> addPlatformAdmin(String uid) => db.collection('platform_admins').doc(uid).set({'role': 'owner'});
}

Future<String> registerRestaurant(SaasService owner,
    {String email = 'ali@grill.pk', String name = 'Ali Grill', String pin = '4321'}) async {
  await owner.signUpOwner(email, 'secret1');
  return owner.createRestaurant(
    restaurantName: name,
    ownerName: 'Ali Raza',
    phone: '0300 1234567',
    city: 'Islamabad',
    ownerPin: pin,
  );
}
