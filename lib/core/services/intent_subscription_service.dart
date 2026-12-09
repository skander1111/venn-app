import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// One subscription = "notify me when a group of category X opens in city Y".
///
/// City is optional — leave it null/empty to subscribe across all cities.
/// We store one doc per (category × city) pair so users can have
/// fine-grained interests:
///   - Tech in Dortmund
///   - Tech anywhere
///   - Football in Berlin
///
/// Doc ID is `${categoryId}__${cityNormalized | "_any"}` so we can both
/// look up a specific subscription and stream them all.
class IntentSubscription {
  final String categoryId;
  final String? city;
  final String cityNormalized;

  const IntentSubscription({
    required this.categoryId,
    this.city,
    required this.cityNormalized,
  });

  String get docId =>
      '${categoryId}__${cityNormalized.isEmpty ? "_any" : cityNormalized}';

  Map<String, dynamic> toMap() => {
        'categoryId': categoryId,
        if (city != null) 'city': city,
        'cityNormalized': cityNormalized,
        'createdAt': FieldValue.serverTimestamp(),
      };

  factory IntentSubscription.fromMap(Map<String, dynamic> m) {
    return IntentSubscription(
      categoryId: m['categoryId'] as String,
      city: m['city'] as String?,
      cityNormalized: (m['cityNormalized'] as String?) ?? '',
    );
  }
}

class IntentSubscriptionService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  CollectionReference<Map<String, dynamic>> _coll() => _firestore
      .collection('users')
      .doc(_myUid)
      .collection('intentSubscriptions');

  Future<void> subscribe({
    required String categoryId,
    String? city,
  }) async {
    if (_myUid.isEmpty) return;
    final cityNormalized = (city ?? '').trim().toLowerCase();
    final sub = IntentSubscription(
      categoryId: categoryId,
      city: city == null || city.trim().isEmpty ? null : city.trim(),
      cityNormalized: cityNormalized,
    );
    await _coll().doc(sub.docId).set(sub.toMap());
  }

  Future<void> unsubscribe({
    required String categoryId,
    String? city,
  }) async {
    if (_myUid.isEmpty) return;
    final cityNormalized = (city ?? '').trim().toLowerCase();
    final sub = IntentSubscription(
      categoryId: categoryId,
      city: city,
      cityNormalized: cityNormalized,
    );
    await _coll().doc(sub.docId).delete();
  }

  Future<bool> isSubscribed({
    required String categoryId,
    String? city,
  }) async {
    if (_myUid.isEmpty) return false;
    final cityNormalized = (city ?? '').trim().toLowerCase();
    final sub = IntentSubscription(
      categoryId: categoryId,
      city: city,
      cityNormalized: cityNormalized,
    );
    final doc = await _coll().doc(sub.docId).get();
    return doc.exists;
  }

  Stream<List<IntentSubscription>> streamMine() {
    if (_myUid.isEmpty) return const Stream.empty();
    return _coll().snapshots().map((snap) =>
        snap.docs.map((d) => IntentSubscription.fromMap(d.data())).toList());
  }
}
