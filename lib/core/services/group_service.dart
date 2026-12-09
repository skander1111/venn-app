import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'intent_taxonomy.dart';

// ── Activity types ─────────────────────────────────────────────────────────────
const List<Map<String, String>> kActivityTypes = [
  {'label': 'Gym',        'emoji': '🏋️'},
  {'label': 'Night out',  'emoji': '🌙'},
  {'label': 'Coffee',     'emoji': '☕'},
  {'label': 'Study',      'emoji': '📚'},
  {'label': 'Dinner',     'emoji': '🍽️'},
  {'label': 'Sports',     'emoji': '⚽'},
  {'label': 'Gaming',     'emoji': '🎮'},
  {'label': 'Networking', 'emoji': '🤝'},
  {'label': 'Party',      'emoji': '🎉'},
  {'label': 'Outdoors',   'emoji': '🌳'},
  {'label': 'Travel',     'emoji': '✈️'},
  {'label': 'Shopping',   'emoji': '🛍️'},
];

// ── Group types ────────────────────────────────────────────────────────────────
enum GroupType { open, womenOnly, menOnly, private }

extension GroupTypeExtension on GroupType {
  String get label {
    switch (this) {
      case GroupType.open:      return 'Open';
      case GroupType.womenOnly: return 'Women only';
      case GroupType.menOnly:   return 'Men only';
      case GroupType.private:   return 'Private';
    }
  }

  String get emoji {
    switch (this) {
      case GroupType.open:      return '🌍';
      case GroupType.womenOnly: return '👩';
      case GroupType.menOnly:   return '👨';
      case GroupType.private:   return '🔒';
    }
  }

  String get name {
    switch (this) {
      case GroupType.open:      return 'open';
      case GroupType.womenOnly: return 'womenOnly';
      case GroupType.menOnly:   return 'menOnly';
      case GroupType.private:   return 'private';
    }
  }

  static GroupType fromString(String value) {
    switch (value) {
      case 'womenOnly': return GroupType.womenOnly;
      case 'menOnly':   return GroupType.menOnly;
      case 'private':   return GroupType.private;
      default:          return GroupType.open;
    }
  }
}

// ── Min rating options ─────────────────────────────────────────────────────────
const List<double> kMinRatingOptions = [0, 3.5, 4.0, 4.5];

class GroupService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';
  String get _myName =>
      _auth.currentUser?.displayName ?? 'Unknown';

  // ── Check if user can access groups ───────────────────────────────────────

  Future<bool> canAccessGroups() async {
    if (_myUid.isEmpty) return false;

    final doc = await _firestore
        .collection('users')
        .doc(_myUid)
        .get();

    final data = doc.data();
    if (data == null) return true;

    final score =
        (data['reputationScore'] as num?)?.toDouble() ??
            0.0;
    final count =
        (data['reputationCount'] as num?)?.toInt() ?? 0;

    // Only locked if score < 3.0 AND has 5+ ratings
    // New users with no ratings are never locked
    if (count >= 5 && score < 3.0) return false;
    return true;
  }

  // ── Check if user can join specific group ──────────────────────────────────

  Future<GroupJoinResult> canJoinGroup({
    required String groupId,
    required Map<String, dynamic> groupData,
  }) async {
    if (_myUid.isEmpty) {
      return GroupJoinResult.notLoggedIn;
    }

    // Already a member
    final memberIds =
        List<String>.from(groupData['memberIds'] ?? []);
    if (memberIds.contains(_myUid)) {
      return GroupJoinResult.alreadyMember;
    }

    // Check gender type
    final groupType = GroupTypeExtension.fromString(
        groupData['groupType'] ?? 'open');
    final myGender = await _getMyGender();

    if (groupType == GroupType.womenOnly &&
        myGender != 'female') {
      return GroupJoinResult.genderRestricted;
    }
    if (groupType == GroupType.menOnly &&
        myGender != 'male') {
      return GroupJoinResult.genderRestricted;
    }

    // Check min rating
    final minRating =
        (groupData['minRating'] as num?)?.toDouble() ??
            0.0;
    if (minRating > 0) {
      final myScore = await _getMyScore();
      if (myScore < minRating) {
        return GroupJoinResult.ratingTooLow;
      }
    }

    // Check approval required
    if (groupData['approvalRequired'] == true) {
      return GroupJoinResult.requiresApproval;
    }

    return GroupJoinResult.canJoin;
  }

  Future<String?> _getMyGender() async {
    final doc = await _firestore
        .collection('users')
        .doc(_myUid)
        .get();
    return doc.data()?['gender'] as String?;
  }

  Future<double> _getMyScore() async {
    final doc = await _firestore
        .collection('users')
        .doc(_myUid)
        .get();
    return (doc.data()?['reputationScore'] as num?)
            ?.toDouble() ??
        0.0;
  }

  // ── Create group ───────────────────────────────────────────────────────────

  /// Creates an intent-based group.
  ///
  /// [categoryId] is one of `kIntentCategories[*].id`. The optional
  /// [eventStartAt] turns the group into a one-off event with a start time
  /// (Meetup-style). [city] should be passed in by the UI from the user's
  /// resolved city; if null, we still write `cityNormalized: null` so old
  /// flows don't crash.
  Future<String> createGroup({
    required String name,
    required String description,
    required String activityType,
    required String activityEmoji,
    required GroupType groupType,
    required double minRating,
    required bool approvalRequired,
    required int expiryHours,
    String? linkedPlaceId,
    String? linkedStoryId,
    // ── Intent fields (v1 of the pivot) ──
    String? categoryId,
    String? intent,
    GroupScope scope = GroupScope.cityOnly,
    String? city,
    DateTime? eventStartAt,
    double? lat,
    double? lng,
  }) async {
    final ref = await _firestore.collection('groups').add({
      'name': name,
      'description': description,
      'activityType': activityType,
      'activityEmoji': activityEmoji,
      'groupType': groupType.name,
      'minRating': minRating,
      'approvalRequired': approvalRequired,
      'creatorId': _myUid,
      'creatorName': _myName,
      'memberIds': [_myUid],
      'memberNames': {_myUid: _myName},
      'messageCount': 0,
      'isLive': false,
      'liveCount': 0,
      if (linkedPlaceId != null) 'linkedPlaceId': linkedPlaceId,
      if (linkedStoryId != null) 'linkedStoryId': linkedStoryId,

      // Intent-based fields
      if (categoryId != null) 'categoryId': categoryId,
      if (intent != null) 'intent': intent,
      'scope': scope.id,
      if (city != null) 'city': city,
      if (city != null) 'cityNormalized': _normalizeCity(city),
      if (eventStartAt != null)
        'eventStartAt': Timestamp.fromDate(eventStartAt),
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,

      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(Duration(hours: expiryHours)),
      ),
      'lastMessage': '',
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Lower-case + trimmed; used for case-insensitive city filters.
  static String _normalizeCity(String city) =>
      city.trim().toLowerCase();

  // ── Join group ─────────────────────────────────────────────────────────────

  Future<bool> joinGroup(String groupId) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .update({
      'memberIds': FieldValue.arrayUnion([_myUid]),
      'memberNames.$_myUid': _myName,
    });
    return true;
  }

  // ── Request to join ────────────────────────────────────────────────────────

  Future<void> requestToJoin(String groupId) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('joinRequests')
        .doc(_myUid)
        .set({
      'uid': _myUid,
      'name': _myName,
      'requestedAt': FieldValue.serverTimestamp(),
      'status': 'pending',
    });
  }

  // ── Approve join request ───────────────────────────────────────────────────

  Future<void> approveRequest(
      String groupId, String uid) async {
    final batch = _firestore.batch();

    batch.update(
      _firestore.collection('groups').doc(groupId),
      {
        'memberIds': FieldValue.arrayUnion([uid]),
      },
    );

    batch.update(
      _firestore
          .collection('groups')
          .doc(groupId)
          .collection('joinRequests')
          .doc(uid),
      {'status': 'approved'},
    );

    await batch.commit();
  }

  // ── Send message ───────────────────────────────────────────────────────────

  Future<void> sendMessage({
    required String groupId,
    required String text,
  }) async {
    final batch = _firestore.batch();

    final msgRef = _firestore
        .collection('groups')
        .doc(groupId)
        .collection('messages')
        .doc();

    batch.set(msgRef, {
      'senderId': _myUid,
      'senderName': _myName,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.update(
      _firestore.collection('groups').doc(groupId),
      {
        'lastMessage': text,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'messageCount': FieldValue.increment(1),
      },
    );

    batch.set(
      _firestore
          .collection('groups')
          .doc(groupId)
          .collection('contributions')
          .doc(_myUid),
      {
        'uid': _myUid,
        'name': _myName,
        'messageCount': FieldValue.increment(1),
        'lastActiveAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  // ── Set live status ────────────────────────────────────────────────────────

  Future<void> setLive(
      String groupId, bool isLive) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .update({
      'isLive': isLive,
      'liveStartedAt': isLive
          ? FieldValue.serverTimestamp()
          : null,
    });
  }

  // ── Streams ────────────────────────────────────────────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>>
      streamMyGroups() {
    return _firestore
        .collection('groups')
        .where('memberIds', arrayContains: _myUid)
        .where('expiresAt',
            isGreaterThan: Timestamp.now())
        .orderBy('expiresAt', descending: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
      streamPublicGroups({String? activityFilter}) {
    Query<Map<String, dynamic>> query = _firestore
        .collection('groups')
        .where('expiresAt',
            isGreaterThan: Timestamp.now())
        .where('groupType',
            whereIn: ['open', 'womenOnly', 'menOnly'])
        .orderBy('expiresAt', descending: false)
        .limit(30);

    return query.snapshots();
  }

  /// Intent-based filtered stream. Combines category + city + scope filters.
  ///
  /// Firestore can't do arbitrary AND with too many `where` clauses on
  /// different fields without a composite index, so we do *Firestore-side*
  /// filtering for the cheap clauses (category, expiry, group type) and
  /// *client-side* filtering for city + free-text search to keep this
  /// flexible without an index per filter combination.
  Stream<List<DocumentSnapshot<Map<String, dynamic>>>>
      streamGroupsByIntent({
    String? categoryId,
    String? cityNormalized,
    bool cityOnly = false,
    String? searchText,
    int limit = 50,
  }) {
    Query<Map<String, dynamic>> query = _firestore
        .collection('groups')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .where('groupType', whereIn: ['open', 'womenOnly', 'menOnly']);

    if (categoryId != null) {
      query = query.where('categoryId', isEqualTo: categoryId);
    }

    query = query.orderBy('expiresAt', descending: false).limit(limit);

    return query.snapshots().map((snap) {
      final docs = snap.docs.toList();

      // City filter — client-side so we don't need a composite index for
      // every (categoryId × cityNormalized) pair.
      if (cityOnly && cityNormalized != null && cityNormalized.isNotEmpty) {
        docs.removeWhere((d) {
          final c = d.data()['cityNormalized'] as String?;
          return c == null || c != cityNormalized;
        });
      }

      // Free-text search across name + intent + description
      if (searchText != null && searchText.trim().isNotEmpty) {
        final q = searchText.trim().toLowerCase();
        docs.removeWhere((d) {
          final data = d.data();
          final name = (data['name'] as String? ?? '').toLowerCase();
          final intent = (data['intent'] as String? ?? '').toLowerCase();
          final desc = (data['description'] as String? ?? '').toLowerCase();
          return !name.contains(q) &&
              !intent.contains(q) &&
              !desc.contains(q);
        });
      }

      return docs;
    });
  }

  /// Compute meters-from-me for a group doc, or null if either the group
  /// or [from] lacks coordinates. Use in the UI to label distance / sort.
  static double? distanceFor({
    required Map<String, dynamic> group,
    required Position? from,
  }) {
    if (from == null) return null;
    final lat = (group['lat'] as num?)?.toDouble();
    final lng = (group['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return Geolocator.distanceBetween(
      from.latitude,
      from.longitude,
      lat,
      lng,
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
      streamMessages(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
      streamJoinRequests(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('joinRequests')
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
      streamContributions(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('contributions')
        .orderBy('messageCount', descending: true)
        .snapshots();
  }

  // ── Leave group ────────────────────────────────────────────────────────────

  Future<void> leaveGroup(String groupId) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .update({
      'memberIds': FieldValue.arrayRemove([_myUid]),
    });
  }

  // ── Get contributors for rating ────────────────────────────────────────────

  Future<List<Map<String, dynamic>>>
      getActiveContributors(String groupId) async {
    final snap = await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('contributions')
        .orderBy('messageCount', descending: true)
        .get();

    return snap.docs
        .map((d) => d.data())
        .where((d) =>
            d['uid'] != _myUid &&
            ((d['messageCount'] as num?)?.toInt() ?? 0) >=
                2)
        .toList();
  }

  // ── Convert story to group ─────────────────────────────────────────────────

  Future<String> createGroupFromStory({
    required String storyGroupId,
    required String storyAuthorName,
    required String activityType,
    required String activityEmoji,
  }) async {
    return await createGroup(
      name: '$storyAuthorName\'s group',
      description: 'Started from a story',
      activityType: activityType,
      activityEmoji: activityEmoji,
      groupType: GroupType.open,
      minRating: 0,
      approvalRequired: false,
      expiryHours: 6,
      linkedStoryId: storyGroupId,
    );
  }

  // ── Legacy expiry label helper ─────────────────────────────────────────────

  String expiryLabel(Timestamp? expiresAt) {
    if (expiresAt == null) return '';
    final diff = expiresAt.toDate().difference(DateTime.now());
    if (diff.isNegative) return 'Expired';
    if (diff.inHours > 0) return '${diff.inHours}h left';
    return '${diff.inMinutes}m left';
  }
}

// ── Join result enum ───────────────────────────────────────────────────────────

enum GroupJoinResult {
  canJoin,
  alreadyMember,
  genderRestricted,
  ratingTooLow,
  requiresApproval,
  notLoggedIn,
}

extension GroupJoinResultExtension on GroupJoinResult {
  String get message {
    switch (this) {
      case GroupJoinResult.canJoin:
        return '';
      case GroupJoinResult.alreadyMember:
        return 'You are already in this group';
      case GroupJoinResult.genderRestricted:
        return 'This group is not open to you';
      case GroupJoinResult.ratingTooLow:
        return 'Your rating is too low for this group';
      case GroupJoinResult.requiresApproval:
        return 'This group requires approval to join';
      case GroupJoinResult.notLoggedIn:
        return 'You need to be logged in';
    }
  }
}
