import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

@pragma('vm:entry-point')
void onBackgroundServiceStart(ServiceInstance service) async {
  // Update location every 30 seconds
  Stream.periodic(const Duration(seconds: 30)).listen((_) async {
    await _updateLocation();
  });

  // Also update immediately on start
  await _updateLocation();
}

Future<void> _updateLocation() async {
  try {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) return;

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    // Round to ~10m grid for privacy
    final lat = (position.latitude * 10000).round() / 10000;
    final lng = (position.longitude * 10000).round() / 10000;

    final geoPoint = GeoFirePoint(GeoPoint(lat, lng));
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({
      'lat': lat,
      'lng': lng,
      'geo': {
        'geohash': geoPoint.geohash,
        'geopoint': geoPoint.geopoint,
      },
      'lastSeen': FieldValue.serverTimestamp(),
    });
  } catch (_) {}
}

class BackgroundLocationService {
  static Future<void> init() async {
    // Don't start foreground location service without location permission —
    // Android 12+ will kill the app if startForeground() isn't called in time.
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    final service = FlutterBackgroundService();

    // Setup foreground notification for Android
    const channel = AndroidNotificationChannel(
      'venn_location',
      'Venn Location',
      importance: Importance.low,
    );

    final localNotifications = FlutterLocalNotificationsPlugin();
    await localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onBackgroundServiceStart,
        autoStart: true,
        isForegroundMode: true,
        notificationChannelId: 'venn_location',
        initialNotificationTitle: 'Venn',
        initialNotificationContent: 'Finding people nearby...',
        foregroundServiceNotificationId: 888,
      ),
      iosConfiguration: IosConfiguration(
        autoStart: true,
        onForeground: onBackgroundServiceStart,
      ),
    );

    await service.startService();
  }

  static Future<void> stop() async {
    final service = FlutterBackgroundService();
    service.invoke('stop');
  }
}