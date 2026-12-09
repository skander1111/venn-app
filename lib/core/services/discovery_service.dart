import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'ble_proximity_service.dart';
import 'background_location_service.dart';

enum DiscoveryMode { gps, ble, both }

class DiscoveryService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _bleService = BleProximityService();

  // ── Save mode to Firestore ─────────────────────────────────────────────────

  Future<void> setDiscoveryMode(DiscoveryMode mode) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    // Save to Firestore first
    await _firestore.collection('users').doc(uid).update({
      'discoveryMode': mode.name,
    });

    // Then start/stop the right services
    await _applyMode(mode);
  }

  Future<void> _applyMode(DiscoveryMode mode) async {
    // Always stop all nearby activity before switching modes
    await _bleService.stopAll();

    switch (mode) {
      case DiscoveryMode.gps:
        await BackgroundLocationService.init();
        break;

      case DiscoveryMode.ble:
        await BackgroundLocationService.stop();
        await _bleService.startAdvertising();
        await _bleService.startScan(onUpdate: (_) {});
        break;

      case DiscoveryMode.both:
        await BackgroundLocationService.init();
        await _bleService.startAdvertising();
        await _bleService.startScan(onUpdate: (_) {});
        break;
    }
  }

  // ── Read mode from Firestore ───────────────────────────────────────────────

  Future<DiscoveryMode> getDiscoveryMode() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return DiscoveryMode.both;

    final doc = await _firestore.collection('users').doc(uid).get();
    return _parseMode(doc.data()?['discoveryMode'] as String?);
  }

  Stream<DiscoveryMode> streamDiscoveryMode() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(DiscoveryMode.both);

    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((doc) => _parseMode(doc.data()?['discoveryMode'] as String?));
  }

  DiscoveryMode _parseMode(String? value) {
    switch (value) {
      case 'gps':
        return DiscoveryMode.gps;
      case 'ble':
        return DiscoveryMode.ble;
      default:
        return DiscoveryMode.both;
    }
  }

  // ── Init on app start ──────────────────────────────────────────────────────

  /// Call this when user logs in to start the correct services
  Future<void> initFromSavedMode() async {
    final mode = await getDiscoveryMode();
    await _applyMode(mode);
  }
}