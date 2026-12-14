import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'saas_models.dart';

/// The signed-in account on this phone: a restaurant owner or the platform owner
/// (e-mail), or a linked staff device (anonymous).
abstract class AuthGateway {
  String? get uid;
  String? get email;
  bool get isAnonymous;

  /// Fires when someone signs in or out.
  Stream<void> get changes;

  /// Waits for the saved session to come back after a restart.
  Future<void> restore();

  Future<void> signUp(String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> signInAnonymously();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Checks the password again before something that cannot be undone.
  Future<void> reauthenticate(String password);

  /// Deletes the signed-in account for good.
  Future<void> deleteCurrentUser();
}

class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway(this._auth);

  final FirebaseAuth _auth;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  String? get email => _auth.currentUser?.email;

  @override
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? false;

  @override
  Stream<void> get changes => _auth.authStateChanges().map((_) {});

  @override
  Future<void> restore() async {
    if (_auth.currentUser != null) return;
    await _auth.authStateChanges().first.timeout(const Duration(seconds: 5), onTimeout: () => null);
  }

  Future<T> _run<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on FirebaseAuthException catch (e) {
      throw SaasException(authMessage(e.code));
    }
  }

  @override
  Future<void> signUp(String email, String password) => _run(() async {
        final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
        // Best effort: the account works before the address is confirmed.
        unawaited(cred.user?.sendEmailVerification().catchError((_) {}));
      });

  @override
  Future<void> signIn(String email, String password) =>
      _run(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  @override
  Future<void> signInAnonymously() => _run(() => _auth.signInAnonymously());

  @override
  Future<void> sendPasswordReset(String email) => _run(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> reauthenticate(String password) => _run(() async {
        final user = _auth.currentUser;
        final email = user?.email;
        if (user == null || email == null) throw const SaasException('Sign in with your e-mail first.');
        await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: password));
      });

  @override
  Future<void> deleteCurrentUser() => _run(() async {
        await _auth.currentUser?.delete();
      });
}

/// Plain-English text for Firebase Authentication error codes.
String authMessage(String code) => switch (code) {
      'invalid-email' => 'Enter a valid e-mail address.',
      'email-already-in-use' => 'An account with this e-mail already exists. Sign in instead.',
      'weak-password' => 'Use a password of at least 6 characters.',
      'user-not-found' || 'wrong-password' || 'invalid-credential' => 'E-mail or password is wrong.',
      'user-disabled' => 'This account has been disabled. Contact PunchIt support.',
      'too-many-requests' => 'Too many attempts. Wait a few minutes and try again.',
      'network-request-failed' => 'No internet. Check the connection and try again.',
      'requires-recent-login' => 'For safety, sign out and sign in again, then retry.',
      'operation-not-allowed' => 'This sign-in method is turned off in Firebase. Turn it on in the Firebase console.',
      _ => 'Could not sign in ($code). Try again.',
    };
