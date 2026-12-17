import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controller/notification_controller.dart';
import '../../model/app_notification.dart';
import '../../model/notification_payload.dart';
import '../widgets/snackbar.dart';

/// Temporary screen for exercising local notifications by hand.
///
/// Only reachable in debug builds. To remove it, delete this file and its button
/// in `HomeView`.
class NotificationDebugView extends StatefulWidget {
  const NotificationDebugView({super.key});

  @override
  State<NotificationDebugView> createState() => _NotificationDebugViewState();
}

class _NotificationDebugViewState extends State<NotificationDebugView> {
  late final AppLifecycleListener _lifecycle;
  late final NotificationController _controller;

  NotificationRoute _route = NotificationRoute.addStudent;
  bool _exact = false;

  @override
  void initState() {
    super.initState();
    _controller = context.read<NotificationController>();
    // Permissions may have changed while the user was in system settings.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() => _run(_controller.refresh);

  SchedulePrecision get _precision =>
      _exact ? SchedulePrecision.exact : SchedulePrecision.inexact;

  AppNotification _sample(
    String key, {
    AppNotificationChannel channel = AppNotificationChannel.general,
  }) => AppNotification(
    id: AppNotification.idFor('debug', key),
    title: 'Debug: $key',
    body: 'Tap to open ${_route.name}',
    payload: NotificationPayload(route: _route, data: {'source': key}),
    channel: channel,
  );

  Future<void> _run(
    Future<String?> Function() action, {
    String Function()? success,
  }) async {
    final error = await action();
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
    } else if (success != null) {
      showAppSnackBar(context, success());
    }
  }

  Future<void> _schedule(Future<String?> Function() action) => _run(
    action,
    success: () => 'Scheduled (${_controller.lastPrecision?.name})',
  );

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<NotificationController>();
    // Recurring samples start soon enough to watch them arrive.
    DateTime soon() => DateTime.now().add(const Duration(minutes: 2));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification debug'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              title: const Text('Notifications allowed'),
              subtitle: Text('${controller.hasPermission}'),
              trailing: TextButton(
                onPressed: () => _run(controller.requestPermission),
                child: const Text('Request'),
              ),
            ),
            ListTile(
              title: const Text('Exact alarms allowed'),
              subtitle: Text('${controller.canScheduleExact}'),
              trailing: TextButton(
                onPressed: () => _run(controller.requestExactPermission),
                child: const Text('Request'),
              ),
            ),
            ListTile(
              title: const Text('Time zone'),
              subtitle: Text(controller.timeZoneName),
              trailing: TextButton(
                onPressed: () => _run(controller.openSettings),
                child: const Text('Settings'),
              ),
            ),
            ListTile(
              title: const Text('Tap opens'),
              trailing: DropdownButton<NotificationRoute>(
                value: _route,
                items: [
                  for (final route in NotificationRoute.values)
                    DropdownMenuItem(value: route, child: Text(route.name)),
                ],
                onChanged: (route) => setState(() => _route = route!),
              ),
            ),
            SwitchListTile(
              title: const Text('Ask for exact timing'),
              value: _exact,
              onChanged: (value) => setState(() => _exact = value),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () =>
                      _run(() => controller.showNow(_sample('immediate'))),
                  child: const Text('Show now'),
                ),
                FilledButton(
                  onPressed: () => _run(
                    () => controller.showNow(
                      _sample(
                        'custom sound',
                        channel: AppNotificationChannel.reminders,
                      ),
                    ),
                  ),
                  child: const Text('Custom sound'),
                ),
                FilledButton(
                  onPressed: () => _schedule(
                    () => controller.scheduleAt(
                      _sample('scheduled'),
                      DateTime.now().add(const Duration(seconds: 15)),
                      precision: _precision,
                    ),
                  ),
                  child: const Text('In 15 seconds'),
                ),
                FilledButton(
                  onPressed: () => _schedule(
                    () => controller.scheduleDaily(
                      _sample('daily'),
                      TimeOfDay.fromDateTime(soon()),
                      precision: _precision,
                    ),
                  ),
                  child: const Text('Daily'),
                ),
                FilledButton(
                  onPressed: () {
                    final first = soon();
                    _schedule(
                      () => controller.scheduleWeekly(
                        _sample('weekly'),
                        first.weekday,
                        TimeOfDay.fromDateTime(first),
                        precision: _precision,
                      ),
                    );
                  },
                  child: const Text('Weekly'),
                ),
                FilledButton(
                  onPressed: () => _schedule(
                    () => controller.schedulePeriodic(
                      _sample('periodic'),
                      const Duration(minutes: 1),
                      precision: _precision,
                    ),
                  ),
                  child: const Text('Every minute'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    controller.cancelAll,
                    success: () => 'All cancelled',
                  ),
                  child: const Text('Cancel all'),
                ),
              ],
            ),
            const Divider(height: 32),
            Text(
              'Pending (${controller.pending.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final item in controller.pending)
              ListTile(
                title: Text(item.title ?? '-'),
                subtitle: Text(
                  'id ${item.id} · opens ${item.payload?.route.name ?? '-'}',
                ),
                trailing: IconButton(
                  tooltip: 'Cancel',
                  icon: const Icon(Icons.close),
                  onPressed: () => _run(() => controller.cancel(item.id)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
