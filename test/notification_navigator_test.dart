import 'dart:async';

import 'package:firebase_demo/controller/auth_controller.dart';
import 'package:firebase_demo/model/auth_status.dart';
import 'package:firebase_demo/model/notification_payload.dart';
import 'package:firebase_demo/view/notification_navigator.dart';
import 'package:firebase_demo/view/students/add_student_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeAuth auth;
  late StreamController<NotificationPayload> taps;
  late GlobalKey<NavigatorState> navigatorKey;
  late NotificationNavigator navigator;

  const addStudent = NotificationPayload(route: NotificationRoute.addStudent);

  setUp(() {
    auth = _FakeAuth();
    taps = StreamController();
    navigatorKey = GlobalKey();
    navigator = NotificationNavigator(
      taps: taps.stream,
      auth: auth,
      navigatorKey: navigatorKey,
    );
  });

  tearDown(() {
    navigator.dispose();
    taps.close();
  });

  Widget app() =>
      MaterialApp(navigatorKey: navigatorKey, home: const Text('root'));

  testWidgets('holds a tap until the user is signed in', (tester) async {
    taps.add(addStudent);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(AddStudentView), findsNothing);

    auth.setStatus(AuthStatus.unauthenticated);
    await tester.pumpAndSettle();
    expect(find.byType(AddStudentView), findsNothing);

    auth.setStatus(AuthStatus.authenticated);
    await tester.pumpAndSettle();
    expect(find.byType(AddStudentView), findsOneWidget);
  });

  testWidgets('opens a tap that arrives before the first frame', (
    tester,
  ) async {
    auth.setStatus(AuthStatus.authenticated);
    taps.add(addStudent);
    await tester.idle();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(AddStudentView), findsOneWidget);
  });

  testWidgets('does not stack duplicates and home returns to the root', (
    tester,
  ) async {
    auth.setStatus(AuthStatus.authenticated);
    await tester.pumpWidget(app());
    taps
      ..add(addStudent)
      ..add(addStudent);
    await tester.pumpAndSettle();
    expect(find.byType(AddStudentView, skipOffstage: false), findsOneWidget);

    taps.add(const NotificationPayload(route: NotificationRoute.home));
    await tester.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
    expect(navigatorKey.currentState!.canPop(), isFalse);
  });
}

class _FakeAuth extends ChangeNotifier implements AuthController {
  AuthStatus _status = AuthStatus.unknown;

  @override
  AuthStatus get status => _status;

  void setStatus(AuthStatus value) {
    _status = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
