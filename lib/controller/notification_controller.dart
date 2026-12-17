import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;

import '../model/app_notification.dart';
import '../service/local_notification_service.dart';

/// Exposes notification permission state, the pending list and actions to views.
///
/// Like `AuthController`, every action returns `null` on success or an error
/// message on failure.
class NotificationController extends ChangeNotifier {
  final LocalNotificationService _service;

  NotificationController(this._service);

  bool _hasPermission = false;
  bool _canScheduleExact = false;
  List<PendingNotification> _pending = const [];
  SchedulePrecision? _lastPrecision;

  bool get hasPermission => _hasPermission;

  bool get canScheduleExact => _canScheduleExact;

  List<PendingNotification> get pending => _pending;

  /// Precision actually used by the last schedule; differs from the requested
  /// one when Android fell back to inexact.
  SchedulePrecision? get lastPrecision => _lastPrecision;

  String get timeZoneName => _service.timeZoneName;

  Future<String?> refresh() => _run(() async {});

  Future<String?> requestPermission() => _run(_service.requestPermission);

  Future<String?> requestExactPermission() =>
      _run(_service.requestExactPermission);

  Future<String?> openSettings() => _run(_service.openSettings);

  Future<String?> showNow(AppNotification notification) =>
      _run(() => _service.showNow(notification));

  Future<String?> scheduleAt(
    AppNotification notification,
    DateTime when, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _schedule(
    () => _service.scheduleAt(notification, when, precision: precision),
  );

  Future<String?> scheduleDaily(
    AppNotification notification,
    TimeOfDay time, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _schedule(
    () => _service.scheduleDaily(notification, time, precision: precision),
  );

  Future<String?> scheduleWeekly(
    AppNotification notification,
    int weekday,
    TimeOfDay time, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _schedule(
    () => _service.scheduleWeekly(
      notification,
      weekday,
      time,
      precision: precision,
    ),
  );

  Future<String?> schedulePeriodic(
    AppNotification notification,
    Duration interval, {
    SchedulePrecision precision = SchedulePrecision.inexact,
  }) => _schedule(
    () =>
        _service.schedulePeriodic(notification, interval, precision: precision),
  );

  Future<String?> cancel(int id) => _run(() => _service.cancel(id));

  Future<String?> cancelAll() => _run(_service.cancelAll);

  Future<String?> _schedule(Future<SchedulePrecision> Function() action) =>
      _run(() async => _lastPrecision = await action());

  /// Runs [action], then reloads the state it may have changed.
  Future<String?> _run(Future<void> Function() action) async {
    try {
      await action();
      _hasPermission = await _service.hasPermission();
      _canScheduleExact = await _service.canScheduleExact();
      _pending = await _service.pending();
      notifyListeners();
      return null;
    } on LocalNotificationException catch (e) {
      return e.message;
    }
  }
}
