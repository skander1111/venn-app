import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

enum StoryJoinable {
  openToReplies,
  openToJoin,
  justSharing,
}

const Map<StoryJoinable, Map<String, String>> kJoinableOptions = {
  StoryJoinable.openToReplies: {
    'label': 'Open to replies',
    'emoji': '💬',
    'description': 'Anyone can reply to this story',
  },
  StoryJoinable.openToJoin: {
    'label': 'Open to join',
    'emoji': '🙌',
    'description': 'Come find me at this place',
  },
  StoryJoinable.justSharing: {
    'label': 'Just sharing',
    'emoji': '📸',
    'description': 'No replies needed',
  },
};

const List<Map<String, String>> kVisibilityOptions = [
  {'value': 'public',    'label': 'Everyone',  'emoji': '🌍'},
  {'value': 'followers', 'label': 'Followers', 'emoji': '👥'},
  {'value': 'matches',   'label': 'Matches',   'emoji': '❤️'},
  {'value': 'friends',   'label': 'Friends',   'emoji': '🤝'},
];

const List<Map<String, String>> kStoryIntents = [
  {'label': 'Hanging out',    'emoji': '😎'},
  {'label': 'Training',       'emoji': '💪'},
  {'label': 'Studying',       'emoji': '📚'},
  {'label': 'Networking',     'emoji': '🤝'},
  {'label': 'Dating',         'emoji': '❤️'},
  {'label': 'Group invite',   'emoji': '👥'},
  {'label': 'Just vibing',    'emoji': '✨'},
  {'label': 'Need a partner', 'emoji': '🙌'},
  {'label': 'Open to chat',   'emoji': '💬'},
];

class StoryService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _storage = FirebaseStorage.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';
  String get _myName =>
      _auth.currentUser?.displayName ?? 'Unknown';

  // ── Create story group ─────────────────────────────────────────────────────

  Future<String> createStoryGroup() async {
    final ref = await _firestore.collection('story_groups').add({
      'authorId': _myUid,
      'authorName': _myName,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 24)),
      ),
    });
    return ref.id;
  }

  // ── Add text item ──────────────────────────────────────────────────────────

  Future<void> addTextItem({
    required String groupId,
    required String text,
    required String bgColor,
    required int orderIndex,
    String? intent,
    StoryJoinable joinable = StoryJoinable.openToReplies,
    String visibility = 'public',
  }) async {
    final batch = _firestore.batch();

    final itemRef = _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('items')
        .doc();

    batch.set(itemRef, {
      'type': 'text',
      'text': text,
      'bgColor': bgColor,
      'orderIndex': orderIndex,
      if (intent != null) 'intent': intent,
      'joinable': joinable.name,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.update(
      _firestore.collection('story_groups').doc(groupId),
      {'visibility': visibility},
    );

    await batch.commit();
  }

  // ── Upload image + add item ────────────────────────────────────────────────

  Future<void> addImageItem({
    required String groupId,
    required File file,
    required int orderIndex,
    String? intent,
    StoryJoinable joinable = StoryJoinable.openToReplies,
    void Function(double progress)? onProgress,
  }) async {
    final fileName =
        '${_myUid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = _storage
        .ref()
        .child('story_media')
        .child(_myUid)
        .child(fileName);

    final uploadTask = ref.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    // Report progress
    uploadTask.snapshotEvents.listen((snap) {
      if (snap.totalBytes > 0) {
        onProgress?.call(snap.bytesTransferred / snap.totalBytes);
      }
    });

    await uploadTask;
    final url = await ref.getDownloadURL();

    await _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('items')
        .add({
      'type': 'image',
      'mediaUrl': url,
      'orderIndex': orderIndex,
      if (intent != null) 'intent': intent,
      'joinable': joinable.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Upload video + add item ────────────────────────────────────────────────

  Future<void> addVideoItem({
    required String groupId,
    required File file,
    required int orderIndex,
    String? intent,
    StoryJoinable joinable = StoryJoinable.openToReplies,
    void Function(double progress)? onProgress,
  }) async {
    final fileName =
        '${_myUid}_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final ref = _storage
        .ref()
        .child('story_media')
        .child(_myUid)
        .child(fileName);

    final uploadTask = ref.putFile(
      file,
      SettableMetadata(contentType: 'video/mp4'),
    );

    uploadTask.snapshotEvents.listen((snap) {
      if (snap.totalBytes > 0) {
        onProgress?.call(snap.bytesTransferred / snap.totalBytes);
      }
    });

    await uploadTask;
    final url = await ref.getDownloadURL();

    await _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('items')
        .add({
      'type': 'video',
      'mediaUrl': url,
      'orderIndex': orderIndex,
      if (intent != null) 'intent': intent,
      'joinable': joinable.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Stream live story groups ───────────────────────────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>> streamStoryGroups() {
    return _firestore
        .collection('story_groups')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .orderBy('expiresAt', descending: true)
        .limit(15)
        .snapshots();
  }

  // ── Stream items inside a group ────────────────────────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>> streamItems(
      String groupId) {
    return _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('items')
        .orderBy('orderIndex')
        .snapshots();
  }

  // ── Stream replies ─────────────────────────────────────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>> streamReplies(
      String groupId) {
    return _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('replies')
        .orderBy('createdAt')
        .snapshots();
  }

  Future<void> sendReply({
    required String groupId,
    required String text,
  }) async {
    await _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('replies')
        .add({
      'authorId': _myUid,
      'authorName': _myName,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Get story items once (not a stream) ───────────────────────────────────

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> getStoryItems(
      String groupId) async {
    final snap = await _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('items')
        .orderBy('orderIndex')
        .get();
    return snap.docs;
  }

  // ── Reply to a story group ─────────────────────────────────────────────────

  Future<void> replyToStoryGroup({
    required String groupId,
    required String replyText,
  }) async {
    await _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('replies')
        .add({
      'authorId': _myUid,
      'authorName': _myName,
      'text': replyText,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Delete expired stories ─────────────────────────────────────────────────

  Future<void> deleteExpired() async {
    final expired = await _firestore
        .collection('story_groups')
        .where('expiresAt', isLessThan: Timestamp.now())
        .get();

    for (final doc in expired.docs) {
      await doc.reference.delete();
    }
  }

  // ── Track story view (for analytics) ──────────────────────────────────────

  Future<void> trackStoryView(String groupId) async {
    if (_myUid.isEmpty) return;
    await _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('views')
        .doc(_myUid)
        .set({
      'viewerId': _myUid,
      'viewerName': _myName,
      'viewedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ── Stream who viewed a story (premium analytics) ──────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>> streamStoryViews(
      String groupId) {
    return _firestore
        .collection('story_groups')
        .doc(groupId)
        .collection('views')
        .orderBy('viewedAt', descending: true)
        .snapshots();
  }
}