import 'dart:developer';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_demo/firebase_options.dart';
import 'package:firebase_demo/view/notifications_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'my_app.dart';
import 'service/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final notificationService = LocalNotificationService();
  await notificationService.initialize();
  await NotificationService.init();
  FirebaseMessaging.onMessage.listen((event) {
    NotificationService.showNotification(
      title: event.notification?.title,
      body: event.notification?.body,
    );
  });
  FirebaseMessaging.onBackgroundMessage((message) {
    return NotificationService.showNotification(
      title: message.notification?.title,
      body: message.notification?.body,
    );
  });

  runApp(MyApp(notificationService: notificationService));
}
