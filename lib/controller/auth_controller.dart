import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/auth_status.dart';
import '../model/user_model.dart';
import '../service/auth_service.dart';
import '../utils/auth_error_mapper.dart';

/// Holds all authentication state and exposes actions to the views.
///
/// Views call methods on this controller; they never touch Firebase directly.
/// Every action returns `null` on success or an error message on failure.
class AuthController extends ChangeNotifier {
  final AuthService _authService = AuthService();
  StreamSubscription<User?>? _authSubscription;

  void startListening() {
    _authSubscription ??= _authService.authStateChanges().listen(_setUser);
  }

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  bool _isLoading = false;

  AuthController();

  AuthStatus get status => _status;

  UserModel? get user => _user;

  bool get isLoading => _isLoading;

  void _setUser(User? firebaseUser) {
    if (firebaseUser == null) {
      _user = null;
      _status = AuthStatus.unauthenticated;
    } else {
      _user = UserModel.fromFirebaseUser(firebaseUser);
      _status = AuthStatus.authenticated;
    }
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Runs [action] with a loading flag and converts errors to messages.
  Future<String?> _runAuthAction(Future<void> Function() action) async {
    _setLoading(true);
    try {
      await action();
      return null;
    } catch (e) {
      return mapAuthError(e);
    } finally {
      _setLoading(false);
    }
  }

  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    return _runAuthAction(() async {
      final user = await _authService.signUp(
        name: name.trim(),
        email: email.trim(),
        password: password,
      );
      _setUser(user);
    });
  }

  Future<String?> signIn({required String email, required String password}) {
    return _runAuthAction(() async {
      final user = await _authService.signIn(
        email: email.trim(),
        password: password,
      );
      _setUser(user);
    });
  }

  Future<String?> sendPasswordReset(String email) {
    return _runAuthAction(
      () => _authService.sendPasswordResetEmail(email.trim()),
    );
  }

  Future<void> signOut() async {
    await _authService.signOut();
    // authStateChanges will also fire, but update immediately for snappy UI.
    _setUser(null);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
