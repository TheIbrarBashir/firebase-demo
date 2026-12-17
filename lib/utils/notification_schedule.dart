import 'package:flutter/material.dart' show TimeOfDay;
import 'package:timezone/timezone.dart' as tz;

/// Computes the first occurrence of recurring notifications.
///
/// Days are added through the calendar, not as 24-hour durations, so the
/// wall-clock time survives daylight saving changes.
class NotificationSchedule {
  NotificationSchedule._();

  static tz.TZDateTime nextDaily(TimeOfDay time, {required tz.TZDateTime now}) {
    final today = _at(now, 0, time);
    return today.isAfter(now) ? today : _at(now, 1, time);
  }

  /// [weekday] uses [DateTime.monday] through [DateTime.sunday].
  static tz.TZDateTime nextWeekly(
    int weekday,
    TimeOfDay time, {
    required tz.TZDateTime now,
  }) {
    RangeError.checkValueInInterval(
      weekday,
      DateTime.monday,
      DateTime.sunday,
      'weekday',
    );
    final daysAhead = (weekday - now.weekday) % 7;
    final candidate = _at(now, daysAhead, time);
    return candidate.isAfter(now) ? candidate : _at(now, daysAhead + 7, time);
  }

  static tz.TZDateTime _at(tz.TZDateTime now, int daysAhead, TimeOfDay time) =>
      tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + daysAhead,
        time.hour,
        time.minute,
      );
}
