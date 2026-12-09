import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BlockService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  // ── Block ──────────────────────────────────────────────────────────────────

  Future<void> blockUser(String targetUid, String targetName) async {
    if (_myUid.isEmpty) return;

    await _firestore
        .collection('blocks')
        .doc(_myUid)
        .collection('blocked')
        .doc(targetUid)
        .set({
      'blockedAt': FieldValue.serverTimestamp(),
      'name': targetName,
    });
  }

  Future<void> unblockUser(String targetUid) async {
    if (_myUid.isEmpty) return;

    await _firestore
        .collection('blocks')
        .doc(_myUid)
        .collection('blocked')
        .doc(targetUid)
        .delete();
  }

  Future<bool> isBlocked(String targetUid) async {
    if (_myUid.isEmpty) return false;

    final doc = await _firestore
        .collection('blocks')
        .doc(_myUid)
        .collection('blocked')
        .doc(targetUid)
        .get();

    return doc.exists;
  }

  Stream<List<String>> streamBlockedIds() {
    if (_myUid.isEmpty) return Stream.value([]);

    return _firestore
        .collection('blocks')
        .doc(_myUid)
        .collection('blocked')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  // ── Report ─────────────────────────────────────────────────────────────────

  Future<void> reportUser({
    required String targetUid,
    required String targetName,
    required String reason,
  }) async {
    if (_myUid.isEmpty) return;

    await _firestore.collection('reports').add({
      'reporterId': _myUid,
      'targetId': targetUid,
      'targetName': targetName,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}