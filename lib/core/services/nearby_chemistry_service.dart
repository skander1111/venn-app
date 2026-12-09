import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ── Invite types ──────────────────────────────────────────────────────────────

const List<Map<String, String>> kInviteTypes = [
  {'label': 'Say hi',         'emoji': '👋'},
  {'label': 'Coffee?',        'emoji': '☕'},
  {'label': 'Gym together?',  'emoji': '🏋️'},
  {'label': 'Join me?',       'emoji': '🤝'},
  {'label': 'Quick chat?',    'emoji': '💬'},
  {'label': 'Study together?','emoji': '📚'},
];

// ── Pickup line tones ─────────────────────────────────────────────────────────

enum PickupTone { funny, cheesy, romantic, confident, soft }

extension PickupToneExtension on PickupTone {
  String get label {
    switch (this) {
      case PickupTone.funny:     return '😄 Funny';
      case PickupTone.cheesy:    return '🧀 Cheesy';
      case PickupTone.romantic:  return '❤️ Romantic';
      case PickupTone.confident: return '😎 Confident';
      case PickupTone.soft:      return '🌸 Soft';
    }
  }
}

// ── Dare categories ───────────────────────────────────────────────────────────

const Map<String, List<String>> kVenueDares = {
  'gym': [
    'Loser does 10 extra reps right now',
    'Loser has to give a hype speech',
    'Loser chooses the next exercise',
    'Loser must ask for a post-workout selfie',
    'Loser has to say one genuine compliment',
  ],
  'cafe': [
    'Loser tells an embarrassing harmless story',
    'Loser picks the next conversation topic',
    'Loser has to describe their perfect day',
    'Loser shares their most unpopular opinion',
    'Loser has to compliment a stranger nearby',
  ],
  'restaurant': [
    'Loser chooses the dessert for both',
    'Loser says one genuine compliment out loud',
    'Loser must ask the waiter a funny question',
    'Loser picks the next place you both go',
    'Loser tells their most embarrassing food story',
  ],
  'club': [
    'Loser has to dance for 30 seconds',
    'Loser requests the next song',
    'Loser has to compliment someone on the dance floor',
    'Loser buys the next round',
    'Loser teaches a dance move',
  ],
  'park': [
    'Loser chooses where to walk next',
    'Loser must tell a cheesy compliment',
    'Loser has to do 10 jumping jacks',
    'Loser picks the next topic',
    'Loser shares their most adventurous story',
  ],
  'general': [
    'Loser tells their best joke',
    'Loser shares their most embarrassing moment',
    'Loser asks a random stranger for a recommendation',
    'Loser has to speak in an accent for 2 minutes',
    'Loser picks the next activity',
  ],
};

// ── Pickup lines by tone ──────────────────────────────────────────────────────

const Map<PickupTone, List<String>> kPickupLines = {
  PickupTone.funny: [
    'Are you a magician? Because whenever I look at you, everyone else disappears.',
    'Okay Venn gave me a line but your smile is doing most of the work.',
    'Do you have a map? I keep getting lost in your direction.',
    'Are you Google? Because you have everything I have been searching for.',
    'I would say God bless you but it looks like He already did.',
  ],
  PickupTone.cheesy: [
    'Are you a parking ticket? Because you have fine written all over you.',
    'Are you a bank loan? Because you have my interest.',
    'Is your name Wi-Fi? Because I am feeling a connection.',
    'Are you a camera? Because every time I look at you I smile.',
    'Do you have a sunburn or are you always this hot?',
  ],
  PickupTone.romantic: [
    'I was going to play it cool but honestly — you caught my attention the moment I walked in.',
    'There are millions of people in the world and Venn put us in the same room. That feels worth something.',
    'I do not usually do this but something told me I would regret not saying hello.',
    'You look like the kind of person who makes places better just by being there.',
    'I was minding my own business and then there was you.',
  ],
  PickupTone.confident: [
    'I saw you and thought — that is someone worth talking to.',
    'I am going to be honest. You are interesting and I wanted to say that.',
    'You seem like the most genuine person in the room. I had to find out.',
    'I do not do this often but here I am. Hi.',
    'Life is too short not to talk to people who catch your eye.',
  ],
  PickupTone.soft: [
    'You seem really warm. I just wanted to say hi.',
    'You look like you have a good energy. Can I introduce myself?',
    'I know this is a bit out of nowhere — hi, I am just someone who noticed you.',
    'There is something genuinely nice about your presence. Hi.',
    'I hope this does not feel weird but you seem like someone worth knowing.',
  ],
};

// ── Games ─────────────────────────────────────────────────────────────────────

const List<Map<String, String>> kGames = [
  {
    'name': 'Rock Paper Scissors',
    'emoji': '✊',
    'description': 'Classic. First to 3 wins.',
  },
  {
    'name': 'Two Truths One Lie',
    'emoji': '🤥',
    'description': 'Each say 3 things. Guess which one is the lie.',
  },
  {
    'name': 'Guess My Favorite',
    'emoji': '🎯',
    'description': 'Guess each other\'s favorite: song, food, place.',
  },
  {
    'name': 'Quick Fire Questions',
    'emoji': '⚡',
    'description': '10 questions, 5 seconds each. No thinking.',
  },
  {
    'name': 'Dare Challenge',
    'emoji': '🎲',
    'description': 'Rock paper scissors for a real-life dare.',
  },
];

// ── Chemistry service ─────────────────────────────────────────────────────────

class NearbyChemistryService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';
  String get _myName => _auth.currentUser?.displayName ?? 'Unknown';

  // ── Send anonymous like ────────────────────────────────────────────────────

  Future<bool> sendAnonymousLike(String targetUid) async {
    if (_myUid.isEmpty) return false;

    await _firestore
        .collection('nearby_likes')
        .doc(_myUid)
        .collection('sent')
        .doc(targetUid)
        .set({
      'targetUid': targetUid,
      'likedAt': FieldValue.serverTimestamp(),
    });

    await _firestore
        .collection('nearby_likes')
        .doc(targetUid)
        .collection('received')
        .doc(_myUid)
        .set({
      'fromUid': _myUid,
      'likedAt': FieldValue.serverTimestamp(),
      'revealed': false,
    });

    final theirLike = await _firestore
        .collection('nearby_likes')
        .doc(_myUid)
        .collection('received')
        .doc(targetUid)
        .get();

    if (theirLike.exists) {
      await _revealMutualLike(targetUid);
      return true;
    }

    return false;
  }

  Future<void> _revealMutualLike(String targetUid) async {
    final batch = _firestore.batch();

    batch.update(
      _firestore
          .collection('nearby_likes')
          .doc(_myUid)
          .collection('received')
          .doc(targetUid),
      {'revealed': true},
    );

    batch.update(
      _firestore
          .collection('nearby_likes')
          .doc(targetUid)
          .collection('received')
          .doc(_myUid),
      {'revealed': true},
    );

    await batch.commit();
    await _createChemistryChat(targetUid);
  }

  // ── Send invite ────────────────────────────────────────────────────────────

  Future<void> sendInvite({
    required String targetUid,
    required String inviteType,
    required String inviteEmoji,
  }) async {
    await _firestore
        .collection('nearby_invites')
        .doc(targetUid)
        .collection('received')
        .doc(_myUid)
        .set({
      'fromUid': _myUid,
      'fromName': _myName,
      'inviteType': inviteType,
      'inviteEmoji': inviteEmoji,
      'sentAt': FieldValue.serverTimestamp(),
      'status': 'pending',
    });
  }

  // ── Accept invite ──────────────────────────────────────────────────────────

  Future<String?> acceptInvite(String fromUid) async {
    await _firestore
        .collection('nearby_invites')
        .doc(_myUid)
        .collection('received')
        .doc(fromUid)
        .update({'status': 'accepted'});

    return await _createChemistryChat(fromUid);
  }

  // ── Create chemistry chat ──────────────────────────────────────────────────

  Future<String> _createChemistryChat(String otherUid) async {
    final existing = await _firestore
        .collection('chemistry_chats')
        .where('participants', arrayContains: _myUid)
        .get();

    for (final doc in existing.docs) {
      final participants =
          List<String>.from(doc.data()['participants'] ?? []);
      if (participants.contains(otherUid)) {
        return doc.id;
      }
    }

    final ref = await _firestore.collection('chemistry_chats').add({
      'participants': [_myUid, otherUid],
      'createdAt': FieldValue.serverTimestamp(),
      'lastMessage': '✨ You matched nearby!',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'isNearbyMatch': true,
      'unreadCount': {
        _myUid: 0,
        otherUid: 1,
      },
    });

    return ref.id;
  }

  // ── Streams ────────────────────────────────────────────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>> streamIncomingInvites() {
    return _firestore
        .collection('nearby_invites')
        .doc(_myUid)
        .collection('received')
        .where('status', isEqualTo: 'pending')
        .orderBy('sentAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamAnonymousLikes() {
    return _firestore
        .collection('nearby_likes')
        .doc(_myUid)
        .collection('received')
        .orderBy('likedAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamChemistryChats() {
    return _firestore
        .collection('chemistry_chats')
        .where('participants', arrayContains: _myUid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String getPickupLine(PickupTone tone) {
    final lines = kPickupLines[tone] ?? [];
    if (lines.isEmpty) return '';
    final copy = List<String>.from(lines)..shuffle();
    return copy.first;
  }

  String getDare(String venueType) {
    final dares = kVenueDares[venueType] ?? kVenueDares['general']!;
    final copy = List<String>.from(dares)..shuffle();
    return copy.first;
  }

  Future<bool> hasLiked(String targetUid) async {
    final doc = await _firestore
        .collection('nearby_likes')
        .doc(_myUid)
        .collection('sent')
        .doc(targetUid)
        .get();
    return doc.exists;
  }
}
