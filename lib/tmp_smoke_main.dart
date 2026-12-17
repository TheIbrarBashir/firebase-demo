import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';
import 'controller/auth_controller.dart';
import 'controller/notification_controller.dart';
import 'model/app_notification.dart';
import 'model/auth_status.dart';
import 'model/notification_payload.dart';
import 'service/local_notification_service.dart';
import 'view/debug/notification_debug_view.dart';
import 'view/notification_navigator.dart';

class FakeAuth extends ChangeNotifier implements AuthController {
  @override
  AuthStatus status = AuthStatus.unknown;
  void smokeSignIn() { status = AuthStatus.authenticated; notifyListeners(); }
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
final key = GlobalKey<NavigatorState>();
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final service = LocalNotificationService();
  print('SMOKE init=${await service.initialize()} zone=${service.timeZoneName}');
  final auth = FakeAuth();
  NotificationNavigator(taps: service.taps, auth: auth, navigatorKey: key);
  runApp(ChangeNotifierProvider(create: (_) => NotificationController(service),
    child: MaterialApp(navigatorKey: key, home: const NotificationDebugView())));
  Future.delayed(const Duration(seconds: 2), auth.smokeSignIn);
  if (Platform.isIOS) {
    print('SMOKE permission before=${await service.hasPermission()}');
    print('SMOKE provisional=${await FlutterLocalNotificationsPlugin().resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()!.requestPermissions(provisional: true, alert: true, sound: true)}');
    print('SMOKE permission after=${await service.hasPermission()}');
    AppNotification n(String k) => AppNotification(id: AppNotification.idFor('t', k), title: k, body: 'b', channel: AppNotificationChannel.reminders, payload: const NotificationPayload(route: NotificationRoute.addStudent));
    Future<void> t(String k, Future<Object?> Function() f) async { try { print('SMOKE $k -> ${await f()}'); } catch (e) { print('SMOKE $k !! $e'); } }
    final soon = DateTime.now().add(const Duration(minutes: 1));
    await t('now', () async { await service.showNow(n('now')); return 'ok'; });
    await t('at', () => service.scheduleAt(n('at'), DateTime.now().add(const Duration(seconds: 10))));
    await t('daily', () => service.scheduleDaily(n('daily'), TimeOfDay.fromDateTime(soon)));
    await t('weekly', () => service.scheduleWeekly(n('weekly'), soon.weekday, TimeOfDay.fromDateTime(soon)));
    await t('periodic', () => service.schedulePeriodic(n('periodic'), const Duration(minutes: 1)));
    await t('pending', () async => (await service.pending()).map((p) => p.title).toList());
    await t('cancel daily', () async { await service.cancel(n('daily').id); return (await service.pending()).map((p) => p.title).toList(); });
    await Future.delayed(const Duration(seconds: 90));
    final active = await FlutterLocalNotificationsPlugin().getActiveNotifications();
    print('SMOKE delivered=${active.map((a) => a.title).toList()}');
    await t('cancelAll', () async { await service.cancelAll(); return (await service.pending()).length; });
    print('SMOKE done');
  }
}
