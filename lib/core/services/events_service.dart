import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'notification_service.dart';

// ── Event model ────────────────────────────────────────────────────────────────

class VennEvent {
  final String id;
  final String title;
  final String city;
  final String country;
  final String venueName;
  final DateTime startDate;
  final String category;
  final String imageUrl;
  final String sourceUrl;
  final String source;
  final int interestedCount;
  final int goingCount;
  final String? vennGroupId;
  final double? lat;
  final double? lng;

  const VennEvent({
    required this.id,
    required this.title,
    required this.city,
    required this.country,
    required this.venueName,
    required this.startDate,
    required this.category,
    required this.imageUrl,
    required this.sourceUrl,
    required this.source,
    this.interestedCount = 0,
    this.goingCount = 0,
    this.vennGroupId,
    this.lat,
    this.lng,
  });

  factory VennEvent.fromTicketmaster(Map<String, dynamic> json) {
    final venues = json['_embedded']?['venues'] as List? ?? [];
    final venue =
        venues.isNotEmpty ? venues[0] as Map<String, dynamic> : <String, dynamic>{};

    final city = venue['city']?['name'] ?? 'Unknown';
    final country = venue['country']?['name'] ?? 'Unknown';
    final venueName = venue['name'] ?? 'Unknown venue';
    final lat = double.tryParse(venue['location']?['latitude']?.toString() ?? '');
    final lng = double.tryParse(venue['location']?['longitude']?.toString() ?? '');

    final images = json['images'] as List? ?? [];
    String imageUrl = '';
    if (images.isNotEmpty) {
      final sorted = List<Map<String, dynamic>>.from(images)
        ..sort((a, b) {
          final aW = (a['width'] as num?)?.toInt() ?? 0;
          final bW = (b['width'] as num?)?.toInt() ?? 0;
          return bW.compareTo(aW);
        });
      imageUrl = sorted.first['url']?.toString() ?? '';
    }

    final dates = json['dates'] as Map<String, dynamic>?;
    final startStr =
        dates?['start']?['localDate'] as String? ?? DateTime.now().toIso8601String();
    DateTime startDate;
    try {
      startDate = DateTime.parse(startStr);
    } catch (_) {
      startDate = DateTime.now();
    }

    final classifications = json['classifications'] as List? ?? [];
    String category = 'Event';
    if (classifications.isNotEmpty) {
      category = (classifications[0] as Map<String, dynamic>)['segment']?['name'] ?? 'Event';
    }

    return VennEvent(
      id: 'tm_${json['id']}',
      title: json['name']?.toString() ?? 'Event',
      city: city,
      country: country,
      venueName: venueName,
      startDate: startDate,
      category: category,
      imageUrl: imageUrl,
      sourceUrl: json['url']?.toString() ?? '',
      source: 'Ticketmaster',
      lat: lat,
      lng: lng,
    );
  }

  factory VennEvent.fromPredictHQ(Map<String, dynamic> json) {
    final geo = json['geo'] as Map<String, dynamic>?;
    final coords = geo?['geometry']?['coordinates'] as List?;
    final lat = coords != null && coords.length >= 2 ? (coords[1] as num?)?.toDouble() : null;
    final lng = coords != null && coords.length >= 2 ? (coords[0] as num?)?.toDouble() : null;

    String venueName = 'Venue TBD';
    final entities = json['entities'] as List? ?? [];
    for (final entity in entities) {
      final e = entity as Map<String, dynamic>;
      if (e['type'] == 'venue') {
        venueName = e['name']?.toString() ?? venueName;
        break;
      }
    }

    DateTime startDate;
    try {
      startDate = DateTime.parse(json['start']?.toString() ?? '');
    } catch (_) {
      startDate = DateTime.now();
    }

    final labels = (json['labels'] as List? ?? []).map((e) => e.toString()).toList();
    String category = 'Event';
    if (labels.contains('music') || labels.contains('concerts')) {
      category = 'Music';
    } else if (labels.contains('sports')) {
      category = 'Sports';
    } else if (labels.contains('arts') || labels.contains('theatre')) {
      category = 'Arts & Theatre';
    } else if (labels.contains('festival')) {
      category = 'Festival';
    }

    final country = json['country']?.toString() ?? '';
    final locationList = json['location'] as List?;
    final city = (locationList != null && locationList.isNotEmpty)
        ? locationList.first.toString()
        : country;

    return VennEvent(
      id: 'phq_${json['id']}',
      title: json['title']?.toString() ?? 'Event',
      city: city,
      country: country,
      venueName: venueName,
      startDate: startDate,
      category: category,
      imageUrl: '',
      sourceUrl: '',
      source: 'PredictHQ',
      lat: lat,
      lng: lng,
    );
  }

  factory VennEvent.fromFirestore(Map<String, dynamic> data) {
    return VennEvent(
      id: data['id'] ?? '',
      title: data['title'] ?? '',
      city: data['city'] ?? '',
      country: data['country'] ?? '',
      venueName: data['venueName'] ?? '',
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      category: data['category'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      sourceUrl: data['sourceUrl'] ?? '',
      source: data['source'] ?? '',
      interestedCount: (data['interestedCount'] as num?)?.toInt() ?? 0,
      goingCount: (data['goingCount'] as num?)?.toInt() ?? 0,
      vennGroupId: data['vennGroupId'] as String?,
      lat: (data['lat'] as num?)?.toDouble(),
      lng: (data['lng'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'title': title,
        'city': city,
        'country': country,
        'venueName': venueName,
        'startDate': Timestamp.fromDate(startDate),
        'category': category,
        'imageUrl': imageUrl,
        'sourceUrl': sourceUrl,
        'source': source,
        'interestedCount': interestedCount,
        'goingCount': goingCount,
        if (vennGroupId != null) 'vennGroupId': vennGroupId,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      };

  String get emoji {
    switch (category.toLowerCase()) {
      case 'music':
        return '🎵';
      case 'sports':
        return '⚽';
      case 'arts & theatre':
      case 'arts':
        return '🎭';
      case 'film':
        return '🎬';
      case 'festival':
        return '🎪';
      default:
        return '🎉';
    }
  }

  String get dateLabel {
    final now = DateTime.now();
    final diff = startDate.difference(now);
    if (diff.inDays == 0) return 'Today';
    if (diff.inDays == 1) return 'Tomorrow';
    if (diff.inDays < 7) return 'In ${diff.inDays} days';
    return '${startDate.day}/${startDate.month}/${startDate.year}';
  }
}

// ── Interest status ────────────────────────────────────────────────────────────

enum EventInterest { none, interested, going, notInterested }

// ── Events service ─────────────────────────────────────────────────────────────

class EventsService {
  // Ticketmaster Consumer Key used as apikey for Discovery API
  static const _tmApiKey = '6EV4Gz1G7n10z2Bh3anNL4Jn4W0KxOWA';
  // PredictHQ Bearer token
  static const _phqToken = 'ccBI3kMqA41jjYfX9HfLqc36IlWPB92hOn4QFX2i';
  static const _tmBaseUrl = 'https://app.ticketmaster.com/discovery/v2';
  static const _phqBaseUrl = 'https://api.predicthq.com/v1';

  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  // ── Search by city (both APIs merged) ─────────────────────────────────────

  Future<List<VennEvent>> searchByCity({
    required String city,
    String? keyword,
    int page = 0,
  }) async {
    final results = await Future.wait([
      _tmByCity(city: city, keyword: keyword, page: page),
      _phqByCity(city: city, keyword: keyword),
    ]);

    final combined = [...results[0], ...results[1]];
    combined.sort((a, b) => a.startDate.compareTo(b.startDate));
    await _saveEvents(combined);
    return combined;
  }

  Future<List<VennEvent>> _tmByCity({
    required String city,
    String? keyword,
    int page = 0,
  }) async {
    try {
      final params = {
        'apikey': _tmApiKey,
        'city': city,
        'size': '15',
        'page': page.toString(),
        'sort': 'date,asc',
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      };
      final uri =
          Uri.parse('$_tmBaseUrl/events.json').replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final embedded = data['_embedded'] as Map<String, dynamic>?;
      if (embedded == null) return [];
      return (embedded['events'] as List? ?? [])
          .map((e) => VennEvent.fromTicketmaster(e as Map<String, dynamic>))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[TM city] error: $e');
      return [];
    }
  }

  Future<List<VennEvent>> _phqByCity({
    required String city,
    String? keyword,
  }) async {
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      final params = {
        'q': keyword?.isNotEmpty == true ? keyword! : city,
        'place.name': city,
        'active.gte': today,
        'sort': 'start',
        'limit': '10',
      };
      final uri =
          Uri.parse('$_phqBaseUrl/events/').replace(queryParameters: params);
      final response = await http.get(uri, headers: {
        'Authorization': 'Bearer $_phqToken',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['results'] as List? ?? [])
          .map((e) => VennEvent.fromPredictHQ(e as Map<String, dynamic>))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[PHQ city] error: $e');
      return [];
    }
  }

  // ── Search nearby (both APIs merged) ──────────────────────────────────────

  Future<List<VennEvent>> searchNearby({
    required double lat,
    required double lng,
    int radiusKm = 50,
    String? keyword,
  }) async {
    final results = await Future.wait([
      _tmNearby(lat: lat, lng: lng, radiusKm: radiusKm, keyword: keyword),
      _phqNearby(lat: lat, lng: lng, radiusKm: radiusKm, keyword: keyword),
    ]);

    final combined = [...results[0], ...results[1]];
    combined.sort((a, b) => a.startDate.compareTo(b.startDate));
    await _saveEvents(combined);
    return combined;
  }

  Future<List<VennEvent>> _tmNearby({
    required double lat,
    required double lng,
    int radiusKm = 50,
    String? keyword,
  }) async {
    try {
      final params = {
        'apikey': _tmApiKey,
        'latlong': '$lat,$lng',
        'radius': radiusKm.toString(),
        'unit': 'km',
        'size': '15',
        'sort': 'date,asc',
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      };
      final uri =
          Uri.parse('$_tmBaseUrl/events.json').replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final embedded = data['_embedded'] as Map<String, dynamic>?;
      if (embedded == null) return [];
      return (embedded['events'] as List? ?? [])
          .map((e) => VennEvent.fromTicketmaster(e as Map<String, dynamic>))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[TM nearby] error: $e');
      return [];
    }
  }

  Future<List<VennEvent>> _phqNearby({
    required double lat,
    required double lng,
    int radiusKm = 50,
    String? keyword,
  }) async {
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      final params = {
        'within': '${radiusKm}km@$lat,$lng',
        'active.gte': today,
        'sort': 'start',
        'limit': '10',
        if (keyword != null && keyword.isNotEmpty) 'q': keyword,
      };
      final uri =
          Uri.parse('$_phqBaseUrl/events/').replace(queryParameters: params);
      final response = await http.get(uri, headers: {
        'Authorization': 'Bearer $_phqToken',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['results'] as List? ?? [])
          .map((e) => VennEvent.fromPredictHQ(e as Map<String, dynamic>))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[PHQ nearby] error: $e');
      return [];
    }
  }

  // ── Global keyword search (Ticketmaster) ──────────────────────────────────

  Future<List<VennEvent>> searchGlobal({
    required String keyword,
    int page = 0,
  }) async {
    try {
      final params = {
        'apikey': _tmApiKey,
        'keyword': keyword,
        'size': '20',
        'page': page.toString(),
        'sort': 'date,asc',
      };
      final uri =
          Uri.parse('$_tmBaseUrl/events.json').replace(queryParameters: params);
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final embedded = data['_embedded'] as Map<String, dynamic>?;
      if (embedded == null) return [];
      return (embedded['events'] as List? ?? [])
          .map((e) => VennEvent.fromTicketmaster(e as Map<String, dynamic>))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[TM global] error: $e');
      return [];
    }
  }

  // ── Firestore cache ────────────────────────────────────────────────────────

  Future<void> _saveEvents(List<VennEvent> events) async {
    if (events.isEmpty) return;
    try {
      final batch = _firestore.batch();
      for (final event in events) {
        batch.set(
          _firestore.collection('events').doc(event.id),
          event.toFirestore(),
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    } catch (e) {
      debugPrint('[Events] cache write error: $e');
    }
  }

  Future<List<VennEvent>> getCachedEvents({String? city}) async {
    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection('events')
          .where('startDate', isGreaterThan: Timestamp.now())
          .orderBy('startDate')
          .limit(20);
      if (city != null) query = query.where('city', isEqualTo: city);
      final snap = await query.get();
      return snap.docs.map((d) => VennEvent.fromFirestore(d.data())).toList();
    } catch (e) {
      debugPrint('[Events] cache read error: $e');
      return [];
    }
  }

  // ── Interest ───────────────────────────────────────────────────────────────

  Future<void> markInterest({
    required String eventId,
    required EventInterest interest,
  }) async {
    if (_myUid.isEmpty) return;
    final ref = _firestore
        .collection('events')
        .doc(eventId)
        .collection('interested')
        .doc(_myUid);

    if (interest == EventInterest.none) {
      await ref.delete();
      await _unsubscribeTopic(eventId);
    } else {
      final status = switch (interest) {
        EventInterest.going => 'going',
        EventInterest.notInterested => 'not_interested',
        _ => 'interested',
      };
      await ref.set({
        'uid': _myUid,
        'status': status,
        'markedAt': FieldValue.serverTimestamp(),
      });
      if (interest == EventInterest.interested || interest == EventInterest.going) {
        await _subscribeTopic(eventId);
      } else {
        await _unsubscribeTopic(eventId);
      }
    }

    final counts = await _updateCounts(eventId);

    if (interest != EventInterest.notInterested && interest != EventInterest.none) {
      await _checkAutoGroup(eventId);
      await _checkThreshold(eventId, counts.$2);
      _notifyFriendsInterested(eventId); // fire and forget
    }
  }

  // Returns (interestedCount, goingCount)
  Future<(int, int)> _updateCounts(String eventId) async {
    final snap = await _firestore
        .collection('events')
        .doc(eventId)
        .collection('interested')
        .get();
    int interested = 0;
    int going = 0;
    for (final doc in snap.docs) {
      final s = doc.data()['status'];
      if (s == 'going') {
        going++;
      } else if (s == 'interested') {
        interested++;
      }
      // 'not_interested' intentionally excluded from counts
    }
    await _firestore.collection('events').doc(eventId).update({
      'interestedCount': interested,
      'goingCount': going,
    });
    return (interested, going);
  }

  String _topicName(String eventId) =>
      'event_${eventId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}';

  Future<void> _subscribeTopic(String eventId) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic(_topicName(eventId));
    } catch (e) {
      debugPrint('[Events] topic subscribe error: $e');
    }
  }

  Future<void> _unsubscribeTopic(String eventId) async {
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(_topicName(eventId));
    } catch (e) {
      debugPrint('[Events] topic unsubscribe error: $e');
    }
  }

  // Notify user if any followed friends are also interested in this event
  Future<void> _notifyFriendsInterested(String eventId) async {
    try {
      final interestedSnap = await _firestore
          .collection('events')
          .doc(eventId)
          .collection('interested')
          .get();

      final followingSnap = await _firestore
          .collection('following')
          .doc(_myUid)
          .collection('users')
          .get();
      final followingIds = followingSnap.docs.map((d) => d.id).toSet();

      final friendDocs = interestedSnap.docs.where((d) {
        final status = d.data()['status'] as String?;
        return d.id != _myUid &&
            followingIds.contains(d.id) &&
            (status == 'interested' || status == 'going');
      }).toList();

      if (friendDocs.isEmpty) return;

      final eventDoc = await _firestore.collection('events').doc(eventId).get();
      final eventTitle = eventDoc.data()?['title'] as String? ?? 'an event';

      final friendDoc = await _firestore
          .collection('users')
          .doc(friendDocs.first.id)
          .get();
      final friendName = friendDoc.data()?['name'] as String? ?? 'Someone you follow';

      final count = friendDocs.length;
      final body = count == 1
          ? '$friendName is also interested in "$eventTitle"!'
          : '$friendName and ${count - 1} other${count > 2 ? 's' : ''} you follow are interested in "$eventTitle"!';

      await NotificationService.showLocalEventAlert(
        title: '👥 Friends at the same event',
        body: body,
        eventId: eventId,
      );
    } catch (e) {
      debugPrint('[Events] friend notify error: $e');
    }
  }

  // Notify user when going count hits a milestone
  Future<void> _checkThreshold(String eventId, int goingCount) async {
    const thresholds = [5, 10, 20, 50];
    if (!thresholds.contains(goingCount)) return;

    final myInterest = await getMyInterest(eventId);
    if (myInterest == EventInterest.none ||
        myInterest == EventInterest.notInterested) return;

    try {
      final eventDoc = await _firestore.collection('events').doc(eventId).get();
      final title = eventDoc.data()?['title'] as String? ?? 'an event';
      await NotificationService.showLocalEventAlert(
        title: '🔥 $goingCount people are going!',
        body: '$goingCount people confirmed going to "$title" — don\'t miss out!',
        eventId: eventId,
      );
    } catch (e) {
      debugPrint('[Events] threshold notify error: $e');
    }
  }

  Future<void> _checkAutoGroup(String eventId) async {
    final eventDoc =
        await _firestore.collection('events').doc(eventId).get();
    if (!eventDoc.exists) return;
    final data = eventDoc.data()!;
    if (data['vennGroupId'] != null) return;

    final interested = (data['interestedCount'] as num?)?.toInt() ?? 0;
    final going = (data['goingCount'] as num?)?.toInt() ?? 0;
    if (interested + going < 3) return;

    final event = VennEvent.fromFirestore(data);
    final groupRef = await _firestore.collection('groups').add({
      'name': event.title,
      'description': '${event.venueName} · ${event.dateLabel}',
      'activityType': event.category,
      'activityEmoji': event.emoji,
      'groupType': 'open',
      'minRating': 0.0,
      'approvalRequired': false,
      'creatorId': 'system',
      'creatorName': 'Venn',
      'memberIds': [],
      'memberNames': {},
      'messageCount': 0,
      'isLive': false,
      'liveCount': 0,
      'isEventGroup': true,
      'eventId': eventId,
      'eventImageUrl': event.imageUrl,
      'eventSourceUrl': event.sourceUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
          event.startDate.add(const Duration(hours: 6))),
      'lastMessage': 'Event group created — say hi',
      'lastMessageAt': FieldValue.serverTimestamp(),
    });

    await _firestore
        .collection('events')
        .doc(eventId)
        .update({'vennGroupId': groupRef.id});

    final interestedSnap = await _firestore
        .collection('events')
        .doc(eventId)
        .collection('interested')
        .get();
    final memberIds =
        interestedSnap.docs.map((d) => d.data()['uid'].toString()).toList();
    await groupRef.update({'memberIds': memberIds});
  }

  Future<EventInterest> getMyInterest(String eventId) async {
    if (_myUid.isEmpty) return EventInterest.none;
    final doc = await _firestore
        .collection('events')
        .doc(eventId)
        .collection('interested')
        .doc(_myUid)
        .get();
    if (!doc.exists) return EventInterest.none;
    return switch (doc.data()?['status']) {
      'going' => EventInterest.going,
      'not_interested' => EventInterest.notInterested,
      _ => EventInterest.interested,
    };
  }

  Stream<EventInterest> streamMyInterest(String eventId) {
    if (_myUid.isEmpty) return Stream.value(EventInterest.none);
    return _firestore
        .collection('events')
        .doc(eventId)
        .collection('interested')
        .doc(_myUid)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return EventInterest.none;
      return switch (doc.data()?['status']) {
        'going' => EventInterest.going,
        'not_interested' => EventInterest.notInterested,
        _ => EventInterest.interested,
      };
    });
  }

  Stream<List<Map<String, dynamic>>> streamInterestedUsers(String eventId) {
    return _firestore
        .collection('events')
        .doc(eventId)
        .collection('interested')
        .limit(20)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.data()).toList());
  }

  Stream<Map<String, dynamic>?> streamEvent(String eventId) {
    return _firestore
        .collection('events')
        .doc(eventId)
        .snapshots()
        .map((doc) => doc.data());
  }
}
