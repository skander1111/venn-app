import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String getChatId(String uid1, String uid2) {
    final ids = [uid1, uid2]..sort();
    return ids.join('_');
  }

  Future<String> createOrOpenChat({
    required String otherUserId,
    required String otherUserName,
    required String firstMessage,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception('No logged-in user found.');

    final myUid = currentUser.uid;
    final chatId = getChatId(myUid, otherUserId);

    await _firestore.collection('chats').doc(chatId).set({
      'participants': [myUid, otherUserId],
      'participantNames': {
        myUid: currentUser.displayName ?? currentUser.email ?? 'You',
        otherUserId: otherUserName,
      },
      'lastMessage': firstMessage.isNotEmpty ? firstMessage : '🎉 You matched!',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'readBy': [myUid],
    }, SetOptions(merge: true));

    if (firstMessage.trim().isNotEmpty) {
      await _firestore
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .add({
        'senderId': myUid,
        'text': firstMessage.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
    }

    return chatId;
  }

  Future<void> sendMessage({
    required String chatId,
    required String text,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception('No logged-in user found.');

    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .add({
      'senderId': currentUser.uid,
      'text': cleanText,
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
    });

    await _firestore.collection('chats').doc(chatId).set({
      'lastMessage': cleanText,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'readBy': [currentUser.uid],
    }, SetOptions(merge: true));
  }

  Future<void> markAsRead(String chatId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _firestore.collection('chats').doc(chatId).update({
      'readBy': FieldValue.arrayUnion([uid]),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamMyChats() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception('No logged-in user found.');

    return _firestore
        .collection('chats')
        .where('participants', arrayContains: currentUser.uid)
        .orderBy('lastMessageAt', descending: true)
        .limit(20)
        .snapshots();
  }
}