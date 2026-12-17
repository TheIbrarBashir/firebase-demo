import 'dart:convert';

import 'notification_payload.dart';

/// How prominently Android and iOS present a notification.
enum NotificationPriority { low, normal, high }

/// A category of notifications. On Android this is a notification channel.
///
/// Android freezes a channel's sound and priority once it has been created on a
/// device. To change them in a later release, use a new [id].
class AppNotificationChannel {
  final String id;
  final String name;
  final String description;
  final NotificationPriority priority;
  final bool playSound;

  /// File name of a bundled sound, e.g. `notification_chime.wav`; `null` uses
  /// the system default. The file must exist in both `android/.../res/raw/` and
  /// the iOS Runner target.
  final String? soundFile;

  const AppNotificationChannel({
    required this.id,
    required this.name,
    required this.description,
    this.priority = NotificationPriority.normal,
    this.playSound = true,
    this.soundFile,
  });

  static const general = AppNotificationChannel(
    id: 'general',
    name: 'General',
    description: 'General app notifications',
  );

  static const reminders = AppNotificationChannel(
    id: 'reminders',
    name: 'Reminders',
    description: 'Time-sensitive reminders',
    priority: NotificationPriority.high,
    soundFile: 'notification_chime.wav',
  );
}

/// What to show. When to show it is decided by the service method it is passed
/// to.
class AppNotification {
  /// Identifies the notification. Reusing an id replaces the earlier one.
  final int id;
  final String title;
  final String body;
  final NotificationPayload? payload;
  final AppNotificationChannel channel;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.payload,
    this.channel = AppNotificationChannel.general,
  });

  /// Derives a stable id from a feature name and a key, so features don't have
  /// to coordinate id numbers and rescheduling replaces instead of duplicating.
  ///
  /// Uses FNV-1a because [Object.hashCode] is not stable between app launches.
  static int idFor(String feature, String key) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode('$feature\u0000$key')) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }
}

/// A notification that is scheduled but not delivered yet.
class PendingNotification {
  final int id;
  final String? title;
  final String? body;
  final NotificationPayload? payload;

  const PendingNotification({
    required this.id,
    this.title,
    this.body,
    this.payload,
  });
}

/// Whether Android may delay a scheduled notification to save battery.
/// iOS schedules precisely either way.
enum SchedulePrecision { exact, inexact }
