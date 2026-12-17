import 'dart:convert';

/// Screens a notification tap can open. The route-to-screen mapping lives in
/// `NotificationNavigator`.
///
/// Names are persisted inside scheduled notifications, so renaming a value
/// breaks taps on notifications that are already scheduled.
enum NotificationRoute { home, students, addStudent }

/// Data attached to a notification and handed back when the user taps it.
class NotificationPayload {
  final NotificationRoute route;
  final Map<String, String> data;

  const NotificationPayload({required this.route, this.data = const {}});

  String encode() => jsonEncode({'route': route.name, 'data': data});

  /// Returns `null` for anything that isn't a valid payload, e.g. one written
  /// by an older version of the app.
  static NotificationPayload? tryDecode(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      return NotificationPayload(
        route: NotificationRoute.values.byName(json['route'] as String),
        data: Map<String, String>.from(json['data'] as Map? ?? const {}),
      );
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    } on TypeError {
      return null;
    }
  }
}
