import 'dart:developer';

import 'package:firebase_auth/firebase_auth.dart';

/// Thin wrapper around [FirebaseAuth] so the controller never talks to
/// Firebase directly (and can be tested with a fake service).
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<User> signUp({
    required String name,
    required String email,
    required String password,
  }) async {

    final UserCredential credential = await _auth
        .createUserWithEmailAndPassword(email: email, password: password);
    log("Sign up : ${credential.toString()}");
    final user = credential.user!;
    await user.updateDisplayName(name);
    await user.reload();
    return _auth.currentUser!;
  }

  Future<User> signIn({required String email, required String password}) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credential.user!;
  }

  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<void> signOut() => _auth.signOut();
}
