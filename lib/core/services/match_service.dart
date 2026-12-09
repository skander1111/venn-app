import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/chat_service.dart';

class MatchService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<bool> likeUser({
    required String otherUserId,
    required String otherUserName,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception('No logged-in user found.');

    final myUid = currentUser.uid;

    // Get my profile name
    final myDoc = await _firestore.collection('users').doc(myUid).get();
    final myName = myDoc.data()?['name'] ?? currentUser.email ?? 'Someone';

    // Save my like
    await _firestore
        .collection('likes')
        .doc(myUid)
        .collection('given')
        .doc(otherUserId)
        .set({'likedAt': FieldValue.serverTimestamp()});

    // Check if they liked me back
    final theirLike = await _firestore
        .collection('likes')
        .doc(otherUserId)
        .collection('given')
        .doc(myUid)
        .get();

    if (theirLike.exists) {
      // It's a match
      final matchId = ([myUid, otherUserId]..sort()).join('_');

      await _firestore.collection('matches').doc(matchId).set({
        'participants': [myUid, otherUserId],
        'participantNames': {
          myUid: myName,
          otherUserId: otherUserName,
        },
        'matchedAt': FieldValue.serverTimestamp(),
        'seen': [],
      }, SetOptions(merge: true));

      // Auto-create chat thread
      final chatService = ChatService();
      final chatId = chatService.getChatId(myUid, otherUserId);
      await _firestore.collection('chats').doc(chatId).set({
        'participants': [myUid, otherUserId],
        'participantNames': {
          myUid: myName,
          otherUserId: otherUserName,
        },
        'lastMessage': '🎉 You matched!',
        'lastMessageAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'readBy': [],
      }, SetOptions(merge: true));

      return true; // it's a match
    }

    return false; // liked but no match yet
  }

  Future<bool> hasLiked(String otherUserId) async {
    final myUid = _auth.currentUser?.uid;
    if (myUid == null) return false;
    final doc = await _firestore
        .collection('likes')
        .doc(myUid)
        .collection('given')
        .doc(otherUserId)
        .get();
    return doc.exists;
  }

  Future<void> markMatchSeen(String matchId) async {
    final myUid = _auth.currentUser?.uid;
    if (myUid == null) return;
    await _firestore.collection('matches').doc(matchId).update({
      'seen': FieldValue.arrayUnion([myUid]),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamMyMatches() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception('No logged-in user found.');

    return _firestore
        .collection('matches')
        .where('participants', arrayContains: currentUser.uid)
        .orderBy('matchedAt', descending: true)
        .limit(20)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamNearbyUsers() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception('No logged-in user found.');

    return _firestore
        .collection('users')
        .where('isVisible', isEqualTo: true)
        .snapshots();
  }
}