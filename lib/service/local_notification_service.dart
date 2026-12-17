import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../model/app_notification.dart';
import '../model/notification_payload.dart';
import '../utils/notification_schedule.dart';

enum LocalNotificationError {
  unsupportedPlatform,
  initializationFailed,
  permissionDenied,
  invalidRequest,
  pendingLimitReached,
  platformFailure,
}

class LocalNotificationException implements Exception {
  final LocalNotificationError code;
  final String message;

  const LocalNotificationException(this.code, this.message);

  @override
  String toString() => 'LocalNotificationException(${code.name}): $message';
}

/// The only class that talks to the notification plugins.
///
/// Create one instance and share it through Provider. Methods throw
/// [LocalNotificationException] on failure, except [initialize], which must
/// never stop the app from starting.
class LocalNotificationService {
  /// iOS silently drops anything beyond 64 pending notifications.
  static const _iosPendingLimit = 64;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // Single-subscription on purpose: it buffers a tap that launched the app until
  // the UI starts listening.
  final _taps = StreamController<NotificationPayload>();

  Future<bool>? _initialization;

  static bool get isSupported => !kIsWeb && (_isAndroid || _isIOS);

  static bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;
  static bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  /// Payloads of tapped notifications, including the one that launched the app.
  /// Supports a single listener.
  Stream<NotificationPayload> get taps => _taps.stream;

  /// Name of the time zone schedules are calculated in.
  String get timeZoneName => tz.local.name;

  // ---------------------------------------------------------------------------
  // Initialization

  /// Sets up the plugin without prompting for permission. Safe to call more than
  /// once: concurrent and repeated calls share one run, and a failed run is
  /// retried on the next call.
  Future<bool> initialize() => _initialization ??= _initialize();

  Future<bool> _initialize() async {
    if (!isSupported) return false;
    try {
      tz_data.initializeTimeZones();
      await _updateTimeZone();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _onResponse,
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch != null &&
          launch.didNotificationLaunchApp &&
          response != null) {
        _onResponse(response);
      }
      return true;
    } catch (e, s) {
      _log('Initialization failed', e, s);
      _initialization = null;
      return false;
    }
  }

  void _onResponse(NotificationResponse response) {
    final payload = NotificationPayload.tryDecode(response.payload);
    if (payload == null) {
      _log('Tapped notification ${response.id} has no usable payload');
      return;
    }
    _taps.add(payload);
  }

  Future<void> _updateTimeZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e, s) {
      // Unknown zone name: any zone with the current offset is right until the
      // next daylight saving change, unlike the UTC default.
      final offset = DateTime.now().timeZoneOffset;
      final fallback = tz.timeZoneDatabase.locations.values
          .where((l) => l.currentTimeZone.offset == offset)
          .firstOrNull;
      if (fallback != null) tz.setLocalLocation(fallback);
      _log('Time zone lookup failed, using ${tz.local.name}', e, s);
    }
  }

  // ---------------------------------------------------------------------------
  // Permissions

  /// Whether the user currently allows notifications. Never prompts.
  Future<bool> hasPermission() => _run('hasPermission', _hasPermission);

  Future<bool> _hasPermission() async {
    if (_isAndroid) return await _android?.areNotificationsEnabled() ?? false;
    return (await _ios?.checkPermissions())?.isEnabled ?? false;
  }

  /// Prompts if the system still allows it. Once the user has denied the prompt
  /// it resolves to `false` without UI; offer [openSettings] instead.
  Future<bool> requestPermission() => _run('requestPermission', () async {
    if (_isAndroid) {
      return await _android?.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(alert: true, sound: true) ?? false;
  });

  /// Always `true` on iOS and before Android 12.
  Future<bool> canScheduleExact() =>
      _run('canScheduleExact', _canScheduleExact);

  Future<bool> _canScheduleExact() async {
    if (!_isAndroid) return true;
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  /// Opens the "Alarms & reminders" system screen when not granted yet.
  Future<bool> requestExactPermission() =>
      _run('requestExactPermission', () async {
        if (await _canScheduleExact()) return true;
        return await _android?.requestExactAlarmsPermission() ?? false;
      });

  Future<void> openSettings() => _run('openSettings', () async {
    if (_isAndroid) {
      await _android?.openAppNotificationSettings();
    } else {
      await _ios?.openAppNotificationSettings();
    }
  });

  // ---------------------------------------------------------------------------
  // Showing and scheduling

  Future<void> showNow(AppNotification notification) =>
      _run('showNow', () async {
        await _requirePermission();
        await _plugin.show(
          id: notification.id,
          title: notification.title,
          body: notification.body,
          notificationDetails: _details(notification.channel),
          payload: notification.payload?.encode(),
        );
      });

  /// Shows [notification] once at [when], which must be in the future.
  ///
  /// The returned precision is [SchedulePrecision.inexact] when exact was asked
  /// for but the user hasn't granted exact alarms.
  Future<SchedulePrecision> scheduleAt(
    AppNotification notification,
    DateTime when, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _run('scheduleAt', () async {
    if (!when.isAfter(DateTime.now())) {
      throw const LocalNotificationException(
        LocalNotificationError.invalidRequest,
        'The scheduled time must be in the future.',
      );
    }
    return _zonedSchedule(
      notification,
      () => tz.TZDateTime.from(when, tz.local),
      precision,
    );
  });

  /// Repeats every day at [time], local time.
  Future<SchedulePrecision> scheduleDaily(
    AppNotification notification,
    TimeOfDay time, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _run(
    'scheduleDaily',
    () => _zonedSchedule(
      notification,
      () => NotificationSchedule.nextDaily(
        time,
        now: tz.TZDateTime.now(tz.local),
      ),
      precision,
      repeat: DateTimeComponents.time,
    ),
  );

  /// Repeats every week on [weekday] ([DateTime.monday] to [DateTime.sunday]) at
  /// [time], local time.
  Future<SchedulePrecision> scheduleWeekly(
    AppNotification notification,
    int weekday,
    TimeOfDay time, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _run(
    'scheduleWeekly',
    () => _zonedSchedule(
      notification,
      () => NotificationSchedule.nextWeekly(
        weekday,
        time,
        now: tz.TZDateTime.now(tz.local),
      ),
      precision,
      repeat: DateTimeComponents.dayOfWeekAndTime,
    ),
  );

  /// Repeats every [interval], starting one interval from now. The minimum is
  /// one minute.
  Future<SchedulePrecision> schedulePeriodic(
    AppNotification notification,
    Duration interval, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _run('schedulePeriodic', () async {
    await _prepareToSchedule(notification.id);
    return _withPrecision(
      precision,
      (mode) => _plugin.periodicallyShowWithDuration(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        repeatDurationInterval: interval,
        notificationDetails: _details(notification.channel),
        androidScheduleMode: mode,
        payload: notification.payload?.encode(),
      ),
    );
  });

  // ---------------------------------------------------------------------------
  // Managing

  /// Cancels the schedule and removes the notification if it is showing.
  Future<void> cancel(int id) => _run('cancel', () => _plugin.cancel(id: id));

  Future<void> cancelAll() => _run('cancelAll', _plugin.cancelAll);

  Future<List<PendingNotification>> pending() => _run('pending', () async {
    final requests = await _plugin.pendingNotificationRequests();
    return [
      for (final r in requests)
        PendingNotification(
          id: r.id,
          title: r.title,
          body: r.body,
          payload: NotificationPayload.tryDecode(r.payload),
        ),
    ];
  });

  void dispose() => _taps.close();

  // ---------------------------------------------------------------------------
  // Helpers

  Future<SchedulePrecision> _zonedSchedule(
    AppNotification notification,
    tz.TZDateTime Function() firstDate,
    SchedulePrecision precision, {
    DateTimeComponents? repeat,
  }) async {
    await _prepareToSchedule(notification.id);
    // The user may have travelled since the app started.
    await _updateTimeZone();
    final scheduledDate = firstDate();
    return _withPrecision(
      precision,
      (mode) => _plugin.zonedSchedule(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        scheduledDate: scheduledDate,
        notificationDetails: _details(notification.channel),
        androidScheduleMode: mode,
        payload: notification.payload?.encode(),
        matchDateTimeComponents: repeat,
      ),
    );
  }

  Future<void> _requirePermission() async {
    if (await _hasPermission()) return;
    throw const LocalNotificationException(
      LocalNotificationError.permissionDenied,
      'Notifications are turned off for this app.',
    );
  }

  Future<void> _prepareToSchedule(int id) async {
    await _requirePermission();
    if (!_isIOS) return;
    final pending = await _plugin.pendingNotificationRequests();
    if (pending.length >= _iosPendingLimit &&
        pending.every((p) => p.id != id)) {
      throw const LocalNotificationException(
        LocalNotificationError.pendingLimitReached,
        'iOS allows at most $_iosPendingLimit scheduled notifications.',
      );
    }
  }

  Future<SchedulePrecision> _withPrecision(
    SchedulePrecision requested,
    Future<void> Function(AndroidScheduleMode mode) schedule,
  ) async {
    if (!_isAndroid) {
      // The mode is ignored on iOS, which always schedules precisely.
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
      return SchedulePrecision.exact;
    }
    if (requested == SchedulePrecision.exact) {
      if (await _canScheduleExact()) {
        try {
          await schedule(AndroidScheduleMode.exactAllowWhileIdle);
          return SchedulePrecision.exact;
        } on PlatformException catch (e) {
          // Revoked between the check and the call.
          if (e.code != 'exact_alarms_not_permitted') rethrow;
        }
      }
      _log('Exact alarms not permitted, scheduling inexactly');
    }
    await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    return SchedulePrecision.inexact;
  }

  NotificationDetails _details(AppNotificationChannel channel) {
    final soundFile = channel.soundFile;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: switch (channel.priority) {
          NotificationPriority.low => Importance.low,
          NotificationPriority.normal => Importance.defaultImportance,
          NotificationPriority.high => Importance.high,
        },
        priority: switch (channel.priority) {
          NotificationPriority.low => Priority.low,
          NotificationPriority.normal => Priority.defaultPriority,
          NotificationPriority.high => Priority.high,
        },
        playSound: channel.playSound,
        sound: soundFile == null
            ? null
            // Android resource names have no extension.
            : RawResourceAndroidNotificationSound(soundFile.split('.').first),
      ),
      iOS: DarwinNotificationDetails(
        presentSound: channel.playSound,
        sound: channel.playSound ? soundFile : null,
        interruptionLevel: channel.priority == NotificationPriority.low
            ? InterruptionLevel.passive
            : InterruptionLevel.active,
      ),
    );
  }

  Future<T> _run<T>(String operation, Future<T> Function() action) async {
    if (!isSupported) {
      throw const LocalNotificationException(
        LocalNotificationError.unsupportedPlatform,
        'Local notifications are only available on Android and iOS.',
      );
    }
    if (!await initialize()) {
      throw const LocalNotificationException(
        LocalNotificationError.initializationFailed,
        'Notifications could not be initialized.',
      );
    }
    try {
      return await action();
    } on LocalNotificationException catch (e) {
      _log('$operation rejected', e);
      rethrow;
    } on ArgumentError catch (e, s) {
      _log('$operation got an invalid argument', e, s);
      throw LocalNotificationException(
        LocalNotificationError.invalidRequest,
        'Invalid ${e.name ?? 'argument'}: ${e.message}',
      );
    } catch (e, s) {
      _log('$operation failed', e, s);
      throw const LocalNotificationException(
        LocalNotificationError.platformFailure,
        'The notification request failed. Please try again.',
      );
    }
  }

  void _log(String message, [Object? error, StackTrace? stackTrace]) => log(
    message,
    name: 'LocalNotificationService',
    error: error,
    stackTrace: stackTrace,
  );
}
