import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';
import 'package:geolocator/geolocator.dart';
import '../config/screenshot_mode.dart';

class LocationService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  // ── Permissions ────────────────────────────────────────────────────────────

  Future<bool> requestPermission() async {
    if (kScreenshotMode) return true;
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }

    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  // ── Get current position ───────────────────────────────────────────────────

  Future<Position?> getCurrentPosition() async {
    if (kScreenshotMode) {
      // Dortmund city centre, for the automated screenshot run.
      return Position(
        latitude: 51.5136,
        longitude: 7.4653,
        timestamp: DateTime.now(),
        accuracy: 10,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
    }
    final hasPermission = await requestPermission();
    if (!hasPermission) return null;

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (_) {
      return null;
    }
  }

  // ── Reverse geocoding ──────────────────────────────────────────────────────

  /// Best-effort: resolve the user's current GPS to a city name.
  /// Returns null if GPS or geocoding fails (don't block the UI on this).
  Future<String?> getCityForCurrentPosition() async {
    final pos = await getCurrentPosition();
    if (pos == null) return null;
    return getCityFor(pos.latitude, pos.longitude);
  }

  /// Reverse-geocode an arbitrary lat/lng to a city name. Tries `locality`
  /// first, then `subAdministrativeArea`, then `administrativeArea` so we
  /// always return *something* if the platform can resolve a region.
  Future<String?> getCityFor(double lat, double lng) async {
    try {
      final placemarks = await geo.placemarkFromCoordinates(lat, lng);
      if (placemarks.isEmpty) return null;
      final p = placemarks.first;
      final candidates = [
        p.locality,
        p.subAdministrativeArea,
        p.administrativeArea,
      ];
      for (final c in candidates) {
        if (c != null && c.trim().isNotEmpty) return c.trim();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Update Firestore with location + geo hash ──────────────────────────────

  Future<void> updateMyLocation() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final position = await getCurrentPosition();
    if (position == null) return;

    // Randomize within ~80m for privacy
    final random = math.Random();
    final offsetLat = (random.nextDouble() - 0.5) * 0.00045;
    final offsetLng = (random.nextDouble() - 0.5) * 0.00045;

    final lat = position.latitude + offsetLat;
    final lng = position.longitude + offsetLng;

    // Create GeoFirePoint — this generates the geohash
    final geoPoint = GeoFirePoint(GeoPoint(lat, lng));

    await _firestore.collection('users').doc(uid).update({
      'lat': lat,
      'lng': lng,
      // geo field required for geoflutterfire_plus queries
      'geo': {
        'geohash': geoPoint.geohash,
        'geopoint': geoPoint.geopoint,
      },
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  // ── Stream nearby users within radius ─────────────────────────────────────

  /// Returns a stream of users within [radiusKm] kilometers.
  /// Pass [centerLat]/[centerLng] to skip an extra GPS call.
  /// Falls back to all visible users if current position unavailable.
  Stream<List<DocumentSnapshot<Map<String, dynamic>>>> streamNearbyUsers({
    double radiusKm = 5.0,
    double? centerLat,
    double? centerLng,
  }) async* {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    double lat;
    double lng;

    if (centerLat != null && centerLng != null) {
      lat = centerLat;
      lng = centerLng;
    } else {
      final position = await getCurrentPosition();
      // No GPS available — return all visible users
      if (position == null) {
        yield* FirebaseFirestore.instance
            .collection('users')
            .where('isVisible', isEqualTo: true)
            .snapshots()
            .map((snap) => snap.docs
                .where((doc) => doc.id != uid)
                .toList()
                .cast<DocumentSnapshot<Map<String, dynamic>>>());
        return;
      }
      lat = position.latitude;
      lng = position.longitude;
    }

    // GPS available — query by radius
    final center = GeoFirePoint(
      GeoPoint(lat, lng),
    );

    yield* GeoCollectionReference<Map<String, dynamic>>(
      FirebaseFirestore.instance.collection('users'),
    ).subscribeWithin(
      center: center,
      radiusInKm: radiusKm,
      field: 'geo',
      geopointFrom: (data) =>
          (data['geo']?['geopoint'] as GeoPoint?) ??
          const GeoPoint(0, 0),
    ).map((docs) => docs
        .where((doc) => doc.id != uid)
        .take(50)
        .toList()
        .cast<DocumentSnapshot<Map<String, dynamic>>>());
  }
}