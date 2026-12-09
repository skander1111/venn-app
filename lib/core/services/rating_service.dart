import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const List<String> kPositiveTags = [
  'Good vibe',
  'Respectful',
  'Replies fast',
  'Real profile',
  'Trusted',
  'Great storyteller',
  'Fun in groups',
  'Honest',
];

const List<String> kNegativeTags = [
  'Dry replies',
  'Rude',
  'Misleading profile',
  'Ghosts',
  'Disrespectful',
  'Spam',
];

enum RatingEligibilityReason {
  eligible,
  notEnoughMessages,
  noRealInteraction,
  alreadyRated,
  cannotRateSelf,
}

class RatingEligibility {
  final bool canRate;
  final RatingEligibilityReason reason;
  final int messageCount;
  final bool hasMatch;
  final bool hasStoryReply;
  final bool hasGroupInteraction;

  const RatingEligibility({
    required this.canRate,
    required this.reason,
    this.messageCount = 0,
    this.hasMatch = false,
    this.hasStoryReply = false,
    this.hasGroupInteraction = false,
  });

  String get explanation {
    switch (reason) {
      case RatingEligibilityReason.eligible:
        return 'You can rate this person';
      case RatingEligibilityReason.alreadyRated:
        return 'You already rated this person';
      case RatingEligibilityReason.cannotRateSelf:
        return 'You cannot rate yourself';
      case RatingEligibilityReason.notEnoughMessages:
        return 'Keep chatting — you need at least '
            '${hasMatch || hasStoryReply || hasGroupInteraction ? 5 : 10} messages to rate';
      case RatingEligibilityReason.noRealInteraction:
        return 'You need a real interaction first — '
            'chat with them or join the same plan';
    }
  }

  double get progress {
    if (canRate) return 1.0;
    if (hasMatch || hasStoryReply || hasGroupInteraction) {
      return (messageCount / 5).clamp(0.0, 1.0);
    }
    return (messageCount / 10).clamp(0.0, 1.0);
  }
}

class RatingService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  // ── Check eligibility ──────────────────────────────────────────────────────

  Future<RatingEligibility> checkEligibility(String targetUid) async {
    if (_myUid.isEmpty || targetUid == _myUid) {
      return const RatingEligibility(
        canRate: false,
        reason: RatingEligibilityReason.cannotRateSelf,
      );
    }

    final alreadyRated = await hasRated(targetUid);
    if (alreadyRated) {
      return const RatingEligibility(
        canRate: false,
        reason: RatingEligibilityReason.alreadyRated,
      );
    }

    final hasMatch = await _hasMatch(targetUid);
    final hasStoryReply = await _hasStoryReplyInteraction(targetUid);
    final hasGroupInteraction = await _hasGroupInteraction(targetUid);
    final messageCount = await _getMessageCount(targetUid);

    final hasAnyInteraction = hasMatch || hasStoryReply || hasGroupInteraction;
    final requiredMessages = hasAnyInteraction ? 5 : 10;

    if (!hasAnyInteraction && messageCount < 10) {
      return RatingEligibility(
        canRate: false,
        reason: messageCount == 0
            ? RatingEligibilityReason.noRealInteraction
            : RatingEligibilityReason.notEnoughMessages,
        messageCount: messageCount,
        hasMatch: hasMatch,
        hasStoryReply: hasStoryReply,
        hasGroupInteraction: hasGroupInteraction,
      );
    }

    if (messageCount < requiredMessages) {
      return RatingEligibility(
        canRate: false,
        reason: RatingEligibilityReason.notEnoughMessages,
        messageCount: messageCount,
        hasMatch: hasMatch,
        hasStoryReply: hasStoryReply,
        hasGroupInteraction: hasGroupInteraction,
      );
    }

    return RatingEligibility(
      canRate: true,
      reason: RatingEligibilityReason.eligible,
      messageCount: messageCount,
      hasMatch: hasMatch,
      hasStoryReply: hasStoryReply,
      hasGroupInteraction: hasGroupInteraction,
    );
  }

  // ── Check if matched ───────────────────────────────────────────────────────

  Future<bool> _hasMatch(String targetUid) async {
    final snap = await _firestore
        .collection('matches')
        .where('participants', arrayContains: _myUid)
        .get();

    return snap.docs.any((doc) {
      final participants =
          List<String>.from(doc.data()['participants'] ?? []);
      return participants.contains(targetUid);
    });
  }

  // ── Check story reply interaction ──────────────────────────────────────────

  Future<bool> _hasStoryReplyInteraction(String targetUid) async {
    final storyGroups = await _firestore
        .collection('story_groups')
        .where('authorId', isEqualTo: targetUid)
        .get();

    for (final group in storyGroups.docs) {
      final replySnap = await group.reference
          .collection('replies')
          .where('authorId', isEqualTo: _myUid)
          .limit(1)
          .get();
      if (replySnap.docs.isNotEmpty) return true;
    }

    final myStoryGroups = await _firestore
        .collection('story_groups')
        .where('authorId', isEqualTo: _myUid)
        .get();

    for (final group in myStoryGroups.docs) {
      final replySnap = await group.reference
          .collection('replies')
          .where('authorId', isEqualTo: targetUid)
          .limit(1)
          .get();
      if (replySnap.docs.isNotEmpty) return true;
    }

    return false;
  }

  // ── Check group interaction ────────────────────────────────────────────────

  Future<bool> _hasGroupInteraction(String targetUid) async {
    final myGroups = await _firestore
        .collection('groups')
        .where('memberIds', arrayContains: _myUid)
        .get();

    for (final group in myGroups.docs) {
      final memberIds =
          List<String>.from(group.data()['memberIds'] ?? []);
      if (!memberIds.contains(targetUid)) continue;

      final myMessages = await group.reference
          .collection('messages')
          .where('senderId', isEqualTo: _myUid)
          .limit(1)
          .get();

      final theirMessages = await group.reference
          .collection('messages')
          .where('senderId', isEqualTo: targetUid)
          .limit(1)
          .get();

      if (myMessages.docs.isNotEmpty && theirMessages.docs.isNotEmpty) {
        return true;
      }
    }

    return false;
  }

  // ── Get message count in shared chat ──────────────────────────────────────

  Future<int> _getMessageCount(String targetUid) async {
    final chats = await _firestore
        .collection('chats')
        .where('participants', arrayContains: _myUid)
        .get();

    for (final chat in chats.docs) {
      final participants =
          List<String>.from(chat.data()['participants'] ?? []);
      if (!participants.contains(targetUid)) continue;

      final messagesSnap = await chat.reference.collection('messages').get();
      return messagesSnap.docs.length;
    }

    return 0;
  }

  // ── Submit rating ──────────────────────────────────────────────────────────

  Future<void> submitRating({
    required String targetUid,
    required int stars,
    required List<String> tags,
    required String context,
  }) async {
    if (_myUid.isEmpty || targetUid == _myUid) return;
    if (stars < 1 || stars > 5) return;

    final eligibility = await checkEligibility(targetUid);
    if (!eligibility.canRate) {
      throw Exception(eligibility.explanation);
    }

    final ratingRef = _firestore
        .collection('ratings')
        .doc(targetUid)
        .collection('received')
        .doc(_myUid);

    await ratingRef.set({
      'raterId': _myUid,
      'stars': stars,
      'tags': tags,
      'context': context,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await _recalculate(targetUid);
  }

  // ── Recalculate reputation ─────────────────────────────────────────────────

  Future<void> _recalculate(String targetUid) async {
    final snap = await _firestore
        .collection('ratings')
        .doc(targetUid)
        .collection('received')
        .get();

    if (snap.docs.isEmpty) return;

    double total = 0;
    final tagCounts = <String, int>{};

    // Context buckets
    final contextScores = <String, List<double>>{
      'chat': [],
      'match': [],
      'group': [],
      'story': [],
      'profile': [],
    };

    for (final doc in snap.docs) {
      final data = doc.data();
      final stars = (data['stars'] as num?)?.toDouble() ?? 0;
      final context = (data['context'] ?? 'profile').toString();
      final tags = List<String>.from(data['tags'] ?? []);

      total += stars;

      for (final tag in tags) {
        tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
      }

      // Auto-add "Fun in groups" tag for high-rated group interactions
      if (context == 'group' && stars >= 4) {
        tagCounts['Fun in groups'] =
            (tagCounts['Fun in groups'] ?? 0) + 1;
      }

      // Add to context bucket
      if (contextScores.containsKey(context)) {
        contextScores[context]!.add(stars);
      }
    }

    final avg = total / snap.docs.length;

    // Per-context averages
    final contextAverages = <String, double>{};
    for (final entry in contextScores.entries) {
      if (entry.value.isNotEmpty) {
        final ctxAvg =
            entry.value.reduce((a, b) => a + b) / entry.value.length;
        contextAverages[entry.key] =
            double.parse(ctxAvg.toStringAsFixed(1));
      }
    }

    // Best tag per context (first tag from first matching rating)
    final contextTopTags = <String, String>{};
    for (final doc in snap.docs) {
      final data = doc.data();
      final context = (data['context'] ?? 'profile').toString();
      final tags = List<String>.from(data['tags'] ?? []);
      if (tags.isNotEmpty && !contextTopTags.containsKey(context)) {
        contextTopTags[context] = tags.first;
      }
    }

    await _firestore.collection('users').doc(targetUid).update({
      'reputationScore': double.parse(avg.toStringAsFixed(1)),
      'reputationCount': snap.docs.length,
      'reputationTags': tagCounts,
      'reputationByContext': contextAverages,
      'reputationTopTagsByContext': contextTopTags,
    });
  }

  // ── Check if already rated ────────────────────────────────────────────────

  Future<bool> hasRated(String targetUid) async {
    if (_myUid.isEmpty) return false;

    final doc = await _firestore
        .collection('ratings')
        .doc(targetUid)
        .collection('received')
        .doc(_myUid)
        .get();

    return doc.exists;
  }

  // ── Stream reputation ─────────────────────────────────────────────────────

  Stream<Map<String, dynamic>> streamReputation(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data() ?? {};
      return {
        'score': (data['reputationScore'] as num?)?.toDouble() ?? 0.0,
        'count': (data['reputationCount'] as num?)?.toInt() ?? 0,
        'tags': Map<String, int>.from(
          (data['reputationTags'] as Map<String, dynamic>?)
                  ?.map((k, v) => MapEntry(k, (v as num).toInt())) ??
              {},
        ),
      };
    });
  }
}
