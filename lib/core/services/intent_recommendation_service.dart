import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rxdart/rxdart.dart';
import 'group_service.dart';
import 'intent_subscription_service.dart';

/// One ranked recommendation.
class IntentRecommendation {
  final String groupId;
  final String name;
  final String intent;
  final String categoryId;
  final String city;
  final int memberCount;
  final double score;

  const IntentRecommendation({
    required this.groupId,
    required this.name,
    required this.intent,
    required this.categoryId,
    required this.city,
    required this.memberCount,
    required this.score,
  });
}

/// Recommends intent-based groups the user has not joined, ranked by:
///   1. **Affinity** — categories the user already joined or subscribed to
///   2. **Recency** — newer groups score higher
///   3. **Liveness** — more members ≈ more activity
///
/// Lightweight: no ML, no embeddings — just transparent counts. Easy to debug
/// and to tune.
class IntentRecommendationService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _subService = IntentSubscriptionService();
  final _groupService = GroupService();

  String get _myUid => _auth.currentUser?.uid ?? '';

  /// Combines three streams:
  ///  - user's current groups   → category affinity
  ///  - user's subscriptions    → category affinity (boosted for explicit picks)
  ///  - public active groups    → candidate pool
  ///
  /// Emits top [limit] recommendations re-ranked whenever any stream updates.
  Stream<List<IntentRecommendation>> stream({int limit = 8}) {
    if (_myUid.isEmpty) return Stream.value(const []);

    // Source 1: my groups (memberIds contains me)
    final myGroupsStream = _groupService.streamMyGroups();

    // Source 2: my subscriptions
    final subsStream = _subService.streamMine();

    // Source 3: candidate pool — public, not expired
    final candidatesStream = _firestore
        .collection('groups')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .where('groupType', whereIn: ['open', 'womenOnly', 'menOnly'])
        .orderBy('expiresAt', descending: false)
        .limit(80)
        .snapshots();

    return Rx.combineLatest3<
        QuerySnapshot<Map<String, dynamic>>,
        List<IntentSubscription>,
        QuerySnapshot<Map<String, dynamic>>,
        List<IntentRecommendation>>(
      myGroupsStream,
      subsStream,
      candidatesStream,
      (mine, subs, candidates) {
        // Category affinity: count from joined groups, boost from subscriptions
        final affinity = <String, double>{};
        final myGroupIds = <String>{};
        for (final d in mine.docs) {
          myGroupIds.add(d.id);
          final cat = (d.data()['categoryId'] as String?) ?? '';
          if (cat.isNotEmpty) {
            affinity[cat] = (affinity[cat] ?? 0) + 1.0;
          }
        }
        for (final s in subs) {
          // Subscriptions are explicit signals — count for 1.5×
          affinity[s.categoryId] = (affinity[s.categoryId] ?? 0) + 1.5;
        }

        if (affinity.isEmpty) {
          // No signal — fall back to "newest in city" so a fresh user
          // still sees something useful.
          return candidates.docs
              .where((d) {
                if (myGroupIds.contains(d.id)) return false;
                final data = d.data();
                if ((data['categoryId'] as String?) == null) return false;
                return (data['creatorId'] as String?) != _myUid;
              })
              .take(limit)
              .map((d) => _toRec(d, score: 0.5))
              .toList();
        }

        // Score each candidate
        final scored = <IntentRecommendation>[];
        final now = DateTime.now();

        for (final d in candidates.docs) {
          if (myGroupIds.contains(d.id)) continue;
          final data = d.data();
          if ((data['creatorId'] as String?) == _myUid) continue;
          final cat = (data['categoryId'] as String?) ?? '';
          if (cat.isEmpty) continue;

          final aff = affinity[cat] ?? 0;
          if (aff == 0) continue; // no affinity → skip

          // Recency boost — newer groups score higher (decays over 48h)
          double recencyBoost = 0;
          final created = (data['createdAt'] as Timestamp?)?.toDate();
          if (created != null) {
            final hoursOld = now.difference(created).inHours;
            recencyBoost = (1.0 - (hoursOld / 48.0)).clamp(0.0, 1.0);
          }

          // Liveness boost — capped so 100 members aren't infinitely better
          final members = (data['memberIds'] as List?)?.length ?? 1;
          final livenessBoost = (members / 5.0).clamp(0.0, 1.0);

          final score = aff + recencyBoost + 0.5 * livenessBoost;

          scored.add(_toRec(d, score: score));
        }

        scored.sort((a, b) => b.score.compareTo(a.score));
        return scored.take(limit).toList();
      },
    );
  }

  IntentRecommendation _toRec(
    QueryDocumentSnapshot<Map<String, dynamic>> d, {
    required double score,
  }) {
    final data = d.data();
    return IntentRecommendation(
      groupId: d.id,
      name: (data['name'] ?? 'Group').toString(),
      intent: (data['intent'] as String?) ?? '',
      categoryId: (data['categoryId'] as String?) ?? '',
      city: (data['city'] as String?) ?? '',
      memberCount: (data['memberIds'] as List?)?.length ?? 0,
      score: score,
    );
  }
}
