import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SwipeService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  static const int freeLimit = 10;
  static const int premiumLimit = 30;

  String get _uid => _auth.currentUser!.uid;
  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  // ── Daily swipe count ─────────────────────────────────────────────────────

  Future<int> _getDailyCount() async {
    final doc = await _firestore.collection('swipeLimits').doc(_uid).get();
    if (!doc.exists) return 0;
    final data = doc.data()!;
    if (data['dateKey'] != _todayKey) return 0; // new day
    return (data['count'] as num?)?.toInt() ?? 0;
  }

  Future<bool> _isPremium() async {
    final doc = await _firestore.collection('users').doc(_uid).get();
    return doc.data()?['isPremium'] == true;
  }

  /// Returns how many swipes remain today. -1 means unlimited (shouldn't happen).
  Future<int> getRemainingSwipes() async {
    final count = await _getDailyCount();
    final premium = await _isPremium();
    final limit = premium ? premiumLimit : freeLimit;
    return (limit - count).clamp(0, limit);
  }

  /// Returns true if the user can still swipe today.
  Future<bool> canSwipe() async {
    final remaining = await getRemainingSwipes();
    return remaining > 0;
  }

  /// Increments the daily swipe counter.
  Future<void> recordSwipe() async {
    final docRef = _firestore.collection('swipeLimits').doc(_uid);
    final doc = await docRef.get();
    if (!doc.exists || doc.data()?['dateKey'] != _todayKey) {
      await docRef.set({'dateKey': _todayKey, 'count': 1});
    } else {
      await docRef.update({'count': FieldValue.increment(1)});
    }
  }

  // ── Permanent pass (left swipe) ───────────────────────────────────────────

  /// Permanently records that the current user passed on [targetUid].
  Future<void> recordPass(String targetUid) async {
    await _firestore
        .collection('passes')
        .doc(_uid)
        .collection('given')
        .doc(targetUid)
        .set({'passedAt': FieldValue.serverTimestamp()});
  }

  /// Streams the set of UIDs the current user has passed on.
  Stream<Set<String>> streamPassedIds() {
    return _firestore
        .collection('passes')
        .doc(_uid)
        .collection('given')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  /// One-time fetch of passed IDs (for initial load).
  Future<Set<String>> getPassedIds() async {
    final snap = await _firestore
        .collection('passes')
        .doc(_uid)
        .collection('given')
        .get();
    return snap.docs.map((d) => d.id).toSet();
  }
}
