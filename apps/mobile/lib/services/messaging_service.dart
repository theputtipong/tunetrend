import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'deep_link.dart';

const generalTopic = 'general';

const _channel = AndroidNotificationChannel(
  'general_channel',
  'General',
  description: 'ประกาศทั่วไปจาก TuneTrend',
  importance: Importance.high,
);

final _localNotifications = FlutterLocalNotificationsPlugin();

// Runs in a background isolate, so it must stay a top-level function.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('🔔 [Messaging] background message: ${message.messageId}');
}

class MessagingService {
  MessagingService._();

  static Future<void> initialize() async {
    // Tap handling first: a failing permission/topic call must not lose a
    // cold-start notification tap.
    FirebaseMessaging.onMessageOpenedApp.listen(_openFromMessage);

    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _openFromPayload(response.payload),
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    if (launch != null && launch.didNotificationLaunchApp) {
      _openFromPayload(launch.notificationResponse?.payload);
    }
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) _openFromMessage(initial);

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    try {
      await FirebaseMessaging.instance.requestPermission();
      await FirebaseMessaging.instance.subscribeToTopic(generalTopic);
    } catch (e) {
      debugPrint('🔔 [Messaging] permission/topic setup failed: $e');
    }
  }

  static void _openFromMessage(RemoteMessage message) {
    final target = parseNotificationData(message.data);
    if (target != null) DeepLinkOpener.instance.open(target);
  }

  static void _openFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return;
      final target = parseNotificationData(decoded);
      if (target != null) DeepLinkOpener.instance.open(target);
    } catch (_) {
      // Malformed payload: ignore.
    }
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return Future.value();

    return _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      payload: jsonEncode(message.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}
