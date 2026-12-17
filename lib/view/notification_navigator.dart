import 'dart:async';

import 'package:flutter/material.dart';

import '../controller/auth_controller.dart';
import '../model/auth_status.dart';
import '../model/notification_payload.dart';
import 'students/add_student_view.dart';
import 'students/students_list_view.dart';

/// Opens the screen a tapped notification points to.
///
/// Every target is behind sign-in, so a tap is held until the user is
/// authenticated. This also covers cold starts, where the tap arrives before
/// Firebase has restored the session.
class NotificationNavigator {
  final AuthController _auth;
  final GlobalKey<NavigatorState> _navigatorKey;
  late final StreamSubscription<NotificationPayload> _subscription;

  NotificationPayload? _pending;

  NotificationNavigator({
    required Stream<NotificationPayload> taps,
    required this._auth,
    required this._navigatorKey,
  }) {
    _auth.addListener(_openPending);
    _subscription = taps.listen((payload) {
      _pending = payload;
      _openPending();
    });
  }

  void _openPending() {
    final payload = _pending;
    if (payload == null || _auth.status != AuthStatus.authenticated) return;

    final navigator = _navigatorKey.currentState;
    if (navigator == null) {
      // The first frame hasn't been built yet.
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPending());
      return;
    }
    _pending = null;
    _open(navigator, payload);
  }

  void _open(NavigatorState navigator, NotificationPayload payload) {
    final Widget screen;
    switch (payload.route) {
      case NotificationRoute.home:
        navigator.popUntil((route) => route.isFirst);
        return;
      case NotificationRoute.students:
        screen = const StudentsListView();
      case NotificationRoute.addStudent:
        screen = const AddStudentView();
    }

    // Don't stack a second copy when the screen is already on top.
    final name = 'notification/${payload.route.name}';
    String? currentName;
    navigator.popUntil((route) {
      currentName = route.settings.name;
      return true;
    });
    if (currentName == name) return;

    navigator.push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: name, arguments: payload.data),
        builder: (_) => screen,
      ),
    );
  }

  void dispose() {
    _subscription.cancel();
    _auth.removeListener(_openPending);
  }
}
