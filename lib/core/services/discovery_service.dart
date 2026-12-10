import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../config/screenshot_mode.dart';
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
    if (kScreenshotMode) return;
    // Venn v2 finds people and plans by location only. Bluetooth proximity
    // powered the old "Nearby Chemistry" dating feature, which is gone, so
    // we never start it (no Bluetooth permission prompts, less battery).
    // Saved 'ble'/'both' modes from older versions are treated as GPS.
    try {
      await _bleService.stopAll();
    } catch (e) {
      debugPrint('[Discovery] stopping BLE failed (ignored): $e');
    }
    try {
      await BackgroundLocationService.init();
    } catch (e) {
      debugPrint('[Discovery] background location failed (ignored): $e');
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