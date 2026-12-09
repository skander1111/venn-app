import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../theme/venn_colors.dart';
// Must be top-level function
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await NotificationService.showLocalNotification(message);
}

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;
  static final _localNotifications = FlutterLocalNotificationsPlugin();

  static const _channelId = 'venn_channel';
  static const _channelName = 'Venn Notifications';
  static const _eventsChannelId = 'venn_events';
  static const _eventsChannelName = 'Event Alerts';

  // Call once at app startup
  static Future<void> init(BuildContext context) async {
    // 1. Request permission
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 2. Setup local notifications
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        _handleNotificationTap(details.payload, context);
      },
    );

    // 3. Create Android notification channel
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      importance: Importance.high,
      enableVibration: true,
      playSound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // 3b. Create nearby activity channel
    const AndroidNotificationChannel nearbyChannel = AndroidNotificationChannel(
      'venn_nearby',
      'Nearby Activity',
      description: 'New plans near you and messages from your plans',
      importance: Importance.high,
      playSound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(nearbyChannel);

    // 3c. Create events channel
    const AndroidNotificationChannel eventsChannel = AndroidNotificationChannel(
      _eventsChannelId,
      _eventsChannelName,
      description: 'Alerts about events you\'re interested in',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(eventsChannel);

    // 4. Handle background messages
    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    // 5. Handle foreground messages
    FirebaseMessaging.onMessage.listen((message) {
      if (message.data['type'] == 'event') {
        _showEventRemoteNotification(message);
      } else {
        showLocalNotification(message);
      }
    });

    // 6 & 7. Deep-link handling is done in main.dart via navigatorKey.
    // Do NOT call getInitialMessage() or onMessageOpenedApp here —
    // main.dart's _setupDeepLinks() handles both and must consume
    // getInitialMessage() exactly once.

    // 8. Save FCM token to Firestore
    await saveFcmToken();

    // 9. Listen for token refresh
    _messaging.onTokenRefresh.listen((_) => saveFcmToken());
  }

  // Save token so Cloud Function can send to this device
  static Future<void> saveFcmToken() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final token = await _messaging.getToken();
    if (token == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .set({'fcmToken': token}, SetOptions(merge: true));
  }

  // Show notification locally
  static Future<void> showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      importance: Importance.high,
      priority: Priority.high,
      color: VennColors.orange,
      enableVibration: true,
      styleInformation: BigTextStyleInformation(
        notification.body ?? '',
      ),
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      details,
      payload: message.data['chatId'],
    );
  }

  // Show a local event alert triggered from within the app (no RemoteMessage)
  static Future<void> showLocalEventAlert({
    required String title,
    required String body,
    String? eventId,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      _eventsChannelId,
      _eventsChannelName,
      importance: Importance.high,
      priority: Priority.high,
      color: VennColors.green,
      enableVibration: true,
      styleInformation: BigTextStyleInformation(body),
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    await _localNotifications.show(
      (title.hashCode ^ body.hashCode).abs(),
      title,
      body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: 'event:${eventId ?? ''}',
    );
  }

  // Show a push-delivered event notification (FCM)
  static Future<void> _showEventRemoteNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    final androidDetails = AndroidNotificationDetails(
      _eventsChannelId,
      _eventsChannelName,
      importance: Importance.high,
      priority: Priority.high,
      color: VennColors.green,
      enableVibration: true,
      styleInformation: BigTextStyleInformation(notification.body ?? ''),
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: 'event:${message.data['eventId'] ?? ''}',
    );
  }

  static void _handleNotificationTap(
    String? chatId,
    BuildContext context,
  ) {
    if (chatId == null || chatId.isEmpty) return;
    // Navigation handled in main.dart via navigatorKey
  }
}