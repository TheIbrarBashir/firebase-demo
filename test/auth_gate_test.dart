import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_demo/controller/auth_controller.dart';
import 'package:firebase_demo/service/auth_service.dart';
import 'package:firebase_demo/view/auth_gate.dart';
import 'package:firebase_demo/view/home/home_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('restores a signed-in session directly to Home', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthController()..startListening(),
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pump();

    expect(find.byType(HomeView), findsOneWidget);
  });
}

class _RestoredSession implements AuthService {
  @override
  Stream<User?> authStateChanges() => Stream.value(_UnverifiedUser());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnverifiedUser implements User {
  @override
  String get uid => 'test-user';

  @override
  String get email => 'user@example.com';

  @override
  String? get displayName => null;

  @override
  bool get emailVerified => false;

  @override
  UserMetadata get metadata => UserMetadata(null, null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
