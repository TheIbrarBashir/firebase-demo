import 'package:firebase_demo/model/app_notification.dart';
import 'package:firebase_demo/model/notification_payload.dart';
import 'package:firebase_demo/service/local_notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _timeZone = MethodChannel('flutter_timezone');

const _notification = AppNotification(
  id: 7,
  title: 'Title',
  body: 'Body',
  payload: NotificationPayload(
    route: NotificationRoute.students,
    data: {'id': '42'},
  ),
  channel: AppNotificationChannel.reminders,
);

Matcher _throwsCode(LocalNotificationError code) => throwsA(
  isA<LocalNotificationException>().having((e) => e.code, 'code', code),
);

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  late List<MethodCall> calls;
  late Map<String, Object? Function()> replies;
  late Object? Function() timeZoneReply;

  MethodCall lastCall(String method) =>
      calls.lastWhere((c) => c.method == method);
  int count(String method) => calls.where((c) => c.method == method).length;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = [];
    replies = {
      'initialize': () => true,
      'areNotificationsEnabled': () => true,
      'canScheduleExactNotifications': () => true,
      'checkPermissions': () => {'isEnabled': true},
      'getNotificationAppLaunchDetails': () => {
        'notificationLaunchedApp': false,
      },
      'pendingNotificationRequests': () => <Map<Object?, Object?>>[],
    };
    timeZoneReply = () => {'identifier': 'Asia/Karachi'};
    messenger.setMockMethodCallHandler(_plugin, (call) async {
      calls.add(call);
      return replies[call.method]?.call();
    });
    messenger.setMockMethodCallHandler(_timeZone, (_) async => timeZoneReply());
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  void useIOS() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    IOSFlutterLocalNotificationsPlugin.registerWith();
  }

  group('initialization', () {
    test('runs once for concurrent and repeated calls', () async {
      final service = LocalNotificationService();
      await Future.wait([service.initialize(), service.initialize()]);
      await service.showNow(_notification);
      expect(count('initialize'), 1);
    });

    test('reports failure without throwing, then retries', () async {
      final service = LocalNotificationService();
      replies['initialize'] = () => throw PlatformException(code: 'boom');
      expect(await service.initialize(), isFalse);
      await expectLater(
        service.showNow(_notification),
        _throwsCode(LocalNotificationError.initializationFailed),
      );
      replies['initialize'] = () => true;
      expect(await service.initialize(), isTrue);
    });

    test('never prompts for permission', () async {
      useIOS();
      await LocalNotificationService().initialize();
      final args = lastCall('initialize').arguments as Map;
      expect(args['requestAlertPermission'], isFalse);
      expect(args['requestSoundPermission'], isFalse);
      expect(args['requestBadgePermission'], isFalse);
      expect(count('requestPermissions'), 0);
    });

    test('rejects unsupported platforms', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final service = LocalNotificationService();
      expect(await service.initialize(), isFalse);
      await expectLater(
        service.cancelAll(),
        _throwsCode(LocalNotificationError.unsupportedPlatform),
      );
    });
  });

  group('time zone', () {
    test('uses the device zone, including legacy names', () async {
      timeZoneReply = () => {'identifier': 'Asia/Calcutta'};
      final service = LocalNotificationService();
      await service.initialize();
      expect(
        tz.TZDateTime.now(tz.local).timeZoneOffset,
        const Duration(hours: 5, minutes: 30),
      );
    });

    test('falls back to a zone with the device offset', () async {
      timeZoneReply = () => {'identifier': 'Not/AZone'};
      final service = LocalNotificationService();
      expect(await service.initialize(), isTrue);
      expect(
        tz.TZDateTime.now(tz.local).timeZoneOffset,
        DateTime.now().timeZoneOffset,
      );
    });

    test('picks up a zone change when scheduling', () async {
      final service = LocalNotificationService();
      await service.initialize();
      timeZoneReply = () => {'identifier': 'America/New_York'};
      await service.scheduleDaily(
        _notification,
        const TimeOfDay(hour: 9, minute: 0),
      );
      final args = lastCall('zonedSchedule').arguments as Map;
      expect(args['timeZoneName'], 'America/New_York');
      expect(args['scheduledDateTime'], contains('T09:00:00'));
    });
  });

  group('showing and scheduling', () {
    test('sends content, channel, sound and payload', () async {
      await LocalNotificationService().showNow(_notification);
      final args = lastCall('show').arguments as Map;
      expect(args['id'], 7);
      expect(args['title'], 'Title');
      expect(args['body'], 'Body');
      final payload = NotificationPayload.tryDecode(args['payload'] as String);
      expect(payload?.route, NotificationRoute.students);
      expect(payload?.data, {'id': '42'});
      final android = args['platformSpecifics'] as Map;
      expect(android['channelId'], 'reminders');
      expect(android['sound'], 'notification_chime');
      expect(android['importance'], Importance.high.value);
    });

    test('sends the sound file name on iOS', () async {
      useIOS();
      await LocalNotificationService().showNow(_notification);
      final args = lastCall('show').arguments as Map;
      expect(
        (args['platformSpecifics'] as Map)['sound'],
        'notification_chime.wav',
      );
    });

    test('daily and weekly repeat on the matching components', () async {
      final service = LocalNotificationService();
      const time = TimeOfDay(hour: 8, minute: 30);
      await service.scheduleDaily(_notification, time);
      expect(
        (lastCall('zonedSchedule').arguments as Map)['matchDateTimeComponents'],
        DateTimeComponents.time.index,
      );
      await service.scheduleWeekly(_notification, DateTime.friday, time);
      final args = lastCall('zonedSchedule').arguments as Map;
      expect(
        args['matchDateTimeComponents'],
        DateTimeComponents.dayOfWeekAndTime.index,
      );
      expect(
        DateTime.parse(args['scheduledDateTime'] as String).weekday,
        DateTime.friday,
      );
    });

    test('periodic sends the interval and rejects under a minute', () async {
      final service = LocalNotificationService();
      await service.schedulePeriodic(_notification, const Duration(hours: 2));
      expect(
        (lastCall('periodicallyShowWithDuration').arguments
            as Map)['repeatIntervalMilliseconds'],
        const Duration(hours: 2).inMilliseconds,
      );
      await expectLater(
        service.schedulePeriodic(_notification, const Duration(seconds: 30)),
        _throwsCode(LocalNotificationError.invalidRequest),
      );
    });

    test('rejects past dates and out-of-range weekdays', () async {
      final service = LocalNotificationService();
      await expectLater(
        service.scheduleAt(
          _notification,
          DateTime.now().subtract(const Duration(seconds: 1)),
        ),
        _throwsCode(LocalNotificationError.invalidRequest),
      );
      await expectLater(
        service.scheduleWeekly(
          _notification,
          8,
          const TimeOfDay(hour: 8, minute: 0),
        ),
        _throwsCode(LocalNotificationError.invalidRequest),
      );
      expect(count('zonedSchedule'), 0);
    });

    test('rejects everything when permission is missing', () async {
      replies['areNotificationsEnabled'] = () => false;
      final service = LocalNotificationService();
      await expectLater(
        service.showNow(_notification),
        _throwsCode(LocalNotificationError.permissionDenied),
      );
      await expectLater(
        service.schedulePeriodic(_notification, const Duration(hours: 1)),
        _throwsCode(LocalNotificationError.permissionDenied),
      );
      expect(count('show'), 0);
    });

    test('enforces the iOS pending limit but allows replacing', () async {
      useIOS();
      replies['pendingNotificationRequests'] = () => [
        for (var id = 0; id < 64; id++)
          {'id': id, 'title': '', 'body': '', 'payload': ''},
      ];
      final service = LocalNotificationService();
      final when = DateTime.now().add(const Duration(hours: 1));
      await service.scheduleAt(_notification, when);
      await expectLater(
        service.scheduleAt(
          const AppNotification(id: 100, title: 't', body: 'b'),
          when,
        ),
        _throwsCode(LocalNotificationError.pendingLimitReached),
      );
    });
  });

  group('exact alarms', () {
    final when = DateTime.now().add(const Duration(hours: 1));

    Future<SchedulePrecision> scheduleExact() => LocalNotificationService()
        .scheduleAt(_notification, when, precision: SchedulePrecision.exact);

    String mode() =>
        ((lastCall('zonedSchedule').arguments as Map)['platformSpecifics']
                as Map)['scheduleMode']
            as String;

    test('are used when allowed', () async {
      expect(await scheduleExact(), SchedulePrecision.exact);
      expect(mode(), 'exactAllowWhileIdle');
    });

    test('fall back to inexact when not allowed', () async {
      replies['canScheduleExactNotifications'] = () => false;
      expect(await scheduleExact(), SchedulePrecision.inexact);
      expect(mode(), 'inexactAllowWhileIdle');
    });

    test('fall back when revoked during the call', () async {
      replies['zonedSchedule'] = () {
        if (mode() == 'exactAllowWhileIdle') {
          throw PlatformException(code: 'exact_alarms_not_permitted');
        }
        return null;
      };
      expect(await scheduleExact(), SchedulePrecision.inexact);
      expect(count('zonedSchedule'), 2);
    });
  });

  test('cancels and lists pending notifications', () async {
    replies['pendingNotificationRequests'] = () => [
      {
        'id': 7,
        'title': 'Title',
        'body': 'Body',
        'payload': _notification.payload!.encode(),
      },
      {'id': 8, 'title': 'Other', 'body': '', 'payload': 'garbage'},
    ];
    final service = LocalNotificationService();
    final pending = await service.pending();
    expect(pending.map((p) => p.id), [7, 8]);
    expect(pending.first.payload?.route, NotificationRoute.students);
    expect(pending.last.payload, isNull);

    await service.cancel(7);
    expect((lastCall('cancel').arguments as Map)['id'], 7);
    await service.cancelAll();
    expect(count('cancelAll'), 1);
  });

  group('taps', () {
    Map<String, Object?> response(String payload) => {
      'notificationId': 7,
      'notificationResponseType': 0,
      'payload': payload,
    };

    test('a launch tap is buffered until someone listens', () async {
      replies['getNotificationAppLaunchDetails'] = () => {
        'notificationLaunchedApp': true,
        'notificationResponse': response(_notification.payload!.encode()),
      };
      final service = LocalNotificationService();
      await service.initialize();
      expect((await service.taps.first).route, NotificationRoute.students);
    });

    test('taps while running are emitted, bad payloads ignored', () async {
      final service = LocalNotificationService();
      final received = <NotificationPayload>[];
      service.taps.listen(received.add);
      await service.initialize();
      for (final payload in ['', 'garbage', _notification.payload!.encode()]) {
        await messenger.handlePlatformMessage(
          _plugin.name,
          _plugin.codec.encodeMethodCall(
            MethodCall('didReceiveNotificationResponse', response(payload)),
          ),
          (_) {},
        );
      }
      await pumpEventQueue();
      expect(received.single.data, {'id': '42'});
    });
  });
}
