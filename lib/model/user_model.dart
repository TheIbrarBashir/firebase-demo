import 'package:firebase_auth/firebase_auth.dart';

/// App-level representation of an authenticated user.
class UserModel {
  final String uid;
  final String email;
  final String? displayName;
  final DateTime? createdAt;
  final DateTime? lastSignInAt;

  const UserModel({
    required this.uid,
    required this.email,
    this.displayName,
    this.createdAt,
    this.lastSignInAt,
  });

  factory UserModel.fromFirebaseUser(User user) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      createdAt: user.metadata.creationTime,
      lastSignInAt: user.metadata.lastSignInTime,
    );
  }
}
