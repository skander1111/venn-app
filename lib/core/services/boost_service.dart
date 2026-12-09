import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BoostService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  // ── Activate boost ─────────────────────────────────────────────────────────

  Future<void> activateBoost({
    Duration duration = const Duration(hours: 3),
  }) async {
    if (_myUid.isEmpty) return;
    final expiry = DateTime.now().add(duration);
    await _firestore.collection('users').doc(_myUid).update({
      'isBoosted': true,
      'boostExpiry': expiry.toIso8601String(),
      'boostActivatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Deactivate boost ───────────────────────────────────────────────────────

  Future<void> deactivateBoost() async {
    if (_myUid.isEmpty) return;
    await _firestore.collection('users').doc(_myUid).update({
      'isBoosted': false,
      'boostExpiry': null,
    });
  }

  // ── Stream boost status ────────────────────────────────────────────────────

  Stream<bool> streamIsBoosted() {
    if (_myUid.isEmpty) return Stream.value(false);
    return _firestore
        .collection('users')
        .doc(_myUid)
        .snapshots()
        .map((doc) {
      final data = doc.data();
      if (data == null) return false;
      final isBoosted = data['isBoosted'] as bool? ?? false;
      if (!isBoosted) return false;
      final expiry = data['boostExpiry'] as String?;
      if (expiry == null) return false;
      final isActive = DateTime.now().isBefore(DateTime.parse(expiry));
      if (!isActive) {
        _firestore.collection('users').doc(_myUid).update({
          'isBoosted': false,
          'boostExpiry': null,
        });
      }
      return isActive;
    });
  }

  // ── Check if another user is boosted ──────────────────────────────────────

  static bool isUserBoosted(Map<String, dynamic> userData) {
    final isBoosted = userData['isBoosted'] as bool? ?? false;
    if (!isBoosted) return false;
    final expiry = userData['boostExpiry'] as String?;
    if (expiry == null) return false;
    return DateTime.now().isBefore(DateTime.parse(expiry));
  }
}
