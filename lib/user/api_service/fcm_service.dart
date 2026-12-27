import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'fcm_api_service.dart';
import 'notification_service.dart';

class FCMService {
  static Function()? onNotificationReceived;

  static final _listeners = <StreamSubscription<RemoteMessage>>[];

  /// Safe to call again (dashboard opened again, permission just given): the
  /// device token is sent again, but each message still shows once.
  static Future<void> initialize() async {
    try {
      listen(
        foreground: FirebaseMessaging.onMessage,
        opened: FirebaseMessaging.onMessageOpenedApp,
      );

      // Asked after login, not at the first launch.
      await FirebaseMessaging.instance.requestPermission();

      // Android 13+ runtime permission for the banner while the app is open
      await NotificationService.flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await FcmApiServices.saveFcmToken(token);
      }
    } catch (e) {
      debugPrint("FCM setup failed: ${e.runtimeType}");
    }
  }

  /// Starts listening once; further calls do nothing until [stop].
  static void listen({
    required Stream<RemoteMessage> foreground,
    required Stream<RemoteMessage> opened,
  }) {
    if (_listeners.isNotEmpty) return;
    _listeners.addAll([
      // The app is open: the system shows nothing, so we do.
      foreground.listen((message) {
        NotificationService.showNotification(
          id: notificationId(message),
          title: message.notification?.title ?? message.data['title'] ?? "Gym Notification",
          body: message.notification?.body ?? message.data['body'] ?? message.data['message'] ?? "",
        );
        onNotificationReceived?.call();
      }),
      opened.listen((_) => onNotificationReceived?.call()),
    ]);
  }

  /// Logout: this phone no longer shows the signed-out member's messages.
  static Future<void> stop() async {
    final old = List.of(_listeners);
    _listeners.clear();
    for (final l in old) {
      await l.cancel();
    }
  }

  /// The login ended without a logout, so the server couldn't be told: drop the
  /// device token itself. The next login gets a new one.
  static Future<void> stopAndForgetDevice() async {
    await stop();
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {
      // Offline or no Firebase: the next login on this phone takes the token over.
    }
  }

  /// The same notification always gets the same id, so a repeat replaces it.
  static int notificationId(RemoteMessage message) {
    final sent = message.data['notificationId']?.toString() ?? '';
    final key = sent.isNotEmpty ? sent : message.messageId ?? '${message.sentTime}${message.data}';
    var hash = 0;
    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }
}
