import 'package:firebase_demo/model/app_notification.dart';
import 'package:firebase_demo/model/notification_payload.dart';
import 'package:firebase_demo/utils/notification_schedule.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  group('AppNotification.idFor', () {
    test('is stable across app launches', () {
      // Fixed value: a change would orphan already scheduled notifications.
      expect(AppNotification.idFor('students', '42'), _expectedId);
    });

    test('separates features and keys and fits a signed 32-bit int', () {
      final ids = {
        AppNotification.idFor('a', 'bc'),
        AppNotification.idFor('ab', 'c'),
        AppNotification.idFor('a', 'bd'),
      };
      expect(ids, hasLength(3));
      expect(ids.every((id) => id >= 0 && id <= 0x7fffffff), isTrue);
    });
  });

  test('NotificationPayload rejects malformed input', () {
    for (final source in [
      null,
      '',
      'text',
      '[]',
      '{}',
      '{"route":"gone"}',
      '{"route":"home","data":{"a":1}}',
    ]) {
      expect(NotificationPayload.tryDecode(source), isNull, reason: '$source');
    }
  });

  group('NotificationSchedule', () {
    late tz.Location newYork;
    const nine = TimeOfDay(hour: 9, minute: 0);

    setUpAll(() {
      tz_data.initializeTimeZones();
      newYork = tz.getLocation('America/New_York');
    });

    test('daily is today if still ahead, otherwise tomorrow', () {
      expect(
        NotificationSchedule.nextDaily(
          nine,
          now: tz.TZDateTime(newYork, 2026, 12, 31, 8),
        ),
        tz.TZDateTime(newYork, 2026, 12, 31, 9),
      );
      expect(
        NotificationSchedule.nextDaily(
          nine,
          now: tz.TZDateTime(newYork, 2026, 12, 31, 9),
        ),
        tz.TZDateTime(newYork, 2027, 1, 1, 9),
      );
    });

    test('daily keeps wall-clock time across daylight saving', () {
      // Clocks go forward on 2026-03-08, so this gap is 23 hours.
      final now = tz.TZDateTime(newYork, 2026, 3, 7, 9);
      final next = NotificationSchedule.nextDaily(nine, now: now);
      expect(next.hour, 9);
      expect(next.difference(now), const Duration(hours: 23));
    });

    test('weekly picks the next matching weekday', () {
      // A Wednesday.
      final now = tz.TZDateTime(newYork, 2026, 7, 15, 10);
      tz.TZDateTime next(int weekday) =>
          NotificationSchedule.nextWeekly(weekday, nine, now: now);
      expect(next(DateTime.thursday).day, 16);
      expect(next(DateTime.monday).day, 20);
      expect(next(DateTime.wednesday).day, 22);
    });
  });
}

const _expectedId = 858553037;
