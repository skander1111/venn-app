import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FollowService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  // ── Follow ─────────────────────────────────────────────────────────────────

  Future<void> follow(String targetUid) async {
    if (_myUid.isEmpty || targetUid == _myUid) return;
    final batch = _firestore.batch();
    batch.set(
      _firestore
          .collection('following')
          .doc(_myUid)
          .collection('users')
          .doc(targetUid),
      {'followedAt': FieldValue.serverTimestamp()},
    );
    batch.set(
      _firestore
          .collection('followers')
          .doc(targetUid)
          .collection('users')
          .doc(_myUid),
      {'followedAt': FieldValue.serverTimestamp()},
    );
    batch.update(_firestore.collection('users').doc(_myUid), {
      'followingCount': FieldValue.increment(1),
    });
    batch.update(_firestore.collection('users').doc(targetUid), {
      'followersCount': FieldValue.increment(1),
    });
    await batch.commit();
  }

  // ── Unfollow ───────────────────────────────────────────────────────────────

  Future<void> unfollow(String targetUid) async {
    if (_myUid.isEmpty) return;
    final batch = _firestore.batch();
    batch.delete(
      _firestore
          .collection('following')
          .doc(_myUid)
          .collection('users')
          .doc(targetUid),
    );
    batch.delete(
      _firestore
          .collection('followers')
          .doc(targetUid)
          .collection('users')
          .doc(_myUid),
    );
    batch.update(_firestore.collection('users').doc(_myUid), {
      'followingCount': FieldValue.increment(-1),
    });
    batch.update(_firestore.collection('users').doc(targetUid), {
      'followersCount': FieldValue.increment(-1),
    });
    await batch.commit();
  }

  // ── Queries ────────────────────────────────────────────────────────────────

  Future<bool> isFollowing(String targetUid) async {
    if (_myUid.isEmpty) return false;
    final doc = await _firestore
        .collection('following')
        .doc(_myUid)
        .collection('users')
        .doc(targetUid)
        .get();
    return doc.exists;
  }

  Stream<bool> streamIsFollowing(String targetUid) {
    if (_myUid.isEmpty) return Stream.value(false);
    return _firestore
        .collection('following')
        .doc(_myUid)
        .collection('users')
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<List<String>> streamFollowerIds(String uid) {
    return _firestore
        .collection('followers')
        .doc(uid)
        .collection('users')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  Stream<List<String>> streamFollowingIds(String uid) {
    return _firestore
        .collection('following')
        .doc(uid)
        .collection('users')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  Future<bool> isFollowingMe(String uid) async {
    if (_myUid.isEmpty) return false;
    final doc = await _firestore
        .collection('followers')
        .doc(_myUid)
        .collection('users')
        .doc(uid)
        .get();
    return doc.exists;
  }

  Future<List<String>> getMyFollowerIds() async {
    if (_myUid.isEmpty) return [];
    final snap = await _firestore
        .collection('followers')
        .doc(_myUid)
        .collection('users')
        .get();
    return snap.docs.map((d) => d.id).toList();
  }

  Future<List<String>> getMyFollowingIds() async {
    if (_myUid.isEmpty) return [];
    final snap = await _firestore
        .collection('following')
        .doc(_myUid)
        .collection('users')
        .get();
    return snap.docs.map((d) => d.id).toList();
  }
}
