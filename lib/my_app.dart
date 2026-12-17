import 'package:firebase_demo/view/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'controller/auth_controller.dart';
import 'controller/notification_controller.dart';
import 'service/auth_service.dart';
import 'service/local_notification_service.dart';
import 'view/auth_gate.dart';
import 'view/notification_navigator.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.notificationService});

  final LocalNotificationService notificationService;

  static final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthController()..startListening(),
        ),
        Provider.value(value: notificationService),
        ChangeNotifierProvider(
          create: (_) => NotificationController(notificationService),
        ),
        Provider(
          // Nothing reads this; it has to start listening for taps right away.
          lazy: false,
          create: (context) => NotificationNavigator(
            taps: notificationService.taps,
            auth: context.read<AuthController>(),
            navigatorKey: _navigatorKey,
          ),
          dispose: (_, navigator) => navigator.dispose(),
        ),
      ],

      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'Firebase Auth Demo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        ),
        home: NotificationsScreen(),
        //const AuthGate(),
      ),
    );
  }
}
