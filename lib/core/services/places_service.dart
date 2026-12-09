import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';
import 'package:http/http.dart' as http;

// ── PlaceMood enum ────────────────────────────────────────────────────────────

enum PlaceMood {
  quiet,
  calm,
  social,
  busy,
  training,
  study,
  flirt,
  networking,
  vibing,
}

extension PlaceMoodExtension on PlaceMood {
  String get label {
    switch (this) {
      case PlaceMood.quiet:      return 'Quiet';
      case PlaceMood.calm:       return '🌙 Calm';
      case PlaceMood.social:     return '👥 Social';
      case PlaceMood.busy:       return '🔥 Buzzing';
      case PlaceMood.training:   return '💪 Training';
      case PlaceMood.study:      return '📚 Study mode';
      case PlaceMood.flirt:      return '❤️ Flirt energy';
      case PlaceMood.networking: return '🤝 Networking';
      case PlaceMood.vibing:     return '✨ Good vibes';
    }
  }

  Color get color {
    switch (this) {
      case PlaceMood.quiet:      return const Color(0xFF6B8FA8);
      case PlaceMood.calm:       return const Color(0xFF4CC9F0);
      case PlaceMood.social:     return const Color(0xFF06D6A0);
      case PlaceMood.busy:       return const Color(0xFFFF6B35);
      case PlaceMood.training:   return const Color(0xFFFF4757);
      case PlaceMood.study:      return const Color(0xFF4361EE);
      case PlaceMood.flirt:      return const Color(0xFFE8426A);
      case PlaceMood.networking: return const Color(0xFFD4A853);
      case PlaceMood.vibing:     return const Color(0xFF06D6A0);
    }
  }

  String get emoji {
    switch (this) {
      case PlaceMood.quiet:      return '😴';
      case PlaceMood.calm:       return '🌙';
      case PlaceMood.social:     return '👥';
      case PlaceMood.busy:       return '🔥';
      case PlaceMood.training:   return '💪';
      case PlaceMood.study:      return '📚';
      case PlaceMood.flirt:      return '❤️';
      case PlaceMood.networking: return '🤝';
      case PlaceMood.vibing:     return '✨';
    }
  }

  String get description {
    switch (this) {
      case PlaceMood.quiet:      return 'Nothing happening here yet';
      case PlaceMood.calm:       return 'Low key activity right now';
      case PlaceMood.social:     return 'People are connecting here';
      case PlaceMood.busy:       return 'Very active right now';
      case PlaceMood.training:   return 'People are working out';
      case PlaceMood.study:      return 'Study session in progress';
      case PlaceMood.flirt:      return 'Romantic energy here';
      case PlaceMood.networking: return 'People are connecting professionally';
      case PlaceMood.vibing:     return 'Good energy right now';
    }
  }
}

// ── PlaceEnergy enum ───────────────────────────────────────────────────────────

enum PlaceEnergy {
  dead,
  calm,
  active,
  busy,
  wild,
}

extension PlaceEnergyExtension on PlaceEnergy {
  String get label {
    switch (this) {
      case PlaceEnergy.dead:   return 'Quiet';
      case PlaceEnergy.calm:   return '🌙 Calm';
      case PlaceEnergy.active: return '⚡ Active';
      case PlaceEnergy.busy:   return '🔥 Busy';
      case PlaceEnergy.wild:   return '🌋 Wild';
    }
  }

  Color get color {
    switch (this) {
      case PlaceEnergy.dead:   return const Color(0xFF2A3F55);
      case PlaceEnergy.calm:   return const Color(0xFF4CC9F0);
      case PlaceEnergy.active: return const Color(0xFFFF8C42);
      case PlaceEnergy.busy:   return const Color(0xFFFF6B35);
      case PlaceEnergy.wild:   return const Color(0xFFFF3366);
    }
  }

  Color get glowColor {
    switch (this) {
      case PlaceEnergy.dead:   return Colors.transparent;
      case PlaceEnergy.calm:   return const Color(0x154CC9F0);
      case PlaceEnergy.active: return const Color(0x25FF8C42);
      case PlaceEnergy.busy:   return const Color(0x35FF6B35);
      case PlaceEnergy.wild:   return const Color(0x45FF3366);
    }
  }

  double get glowRadius {
    switch (this) {
      case PlaceEnergy.dead:   return 0;
      case PlaceEnergy.calm:   return 8;
      case PlaceEnergy.active: return 16;
      case PlaceEnergy.busy:   return 24;
      case PlaceEnergy.wild:   return 32;
    }
  }

  bool get isLive => this == PlaceEnergy.wild;
}

// ── PlaceActivity model ────────────────────────────────────────────────────────

class PlaceActivity {
  final int storyCount;
  final int openConversations;
  final String? dominantIntent;
  final Map<String, int> intentCounts;

  const PlaceActivity({
    required this.storyCount,
    required this.openConversations,
    this.dominantIntent,
    required this.intentCounts,
  });

  PlaceEnergy get energy {
    final score = storyCount +
        (openConversations * 2) +
        (isActive ? 1 : 0);

    if (score == 0) return PlaceEnergy.dead;
    if (score <= 2) return PlaceEnergy.calm;
    if (score <= 5) return PlaceEnergy.active;
    if (score <= 9) return PlaceEnergy.busy;
    return PlaceEnergy.wild;
  }

  PlaceMood get mood {
    if (storyCount == 0) return PlaceMood.quiet;
    if (dominantIntent != null) {
      switch (dominantIntent) {
        case 'Training':     return PlaceMood.training;
        case 'Studying':     return PlaceMood.study;
        case 'Dating':       return PlaceMood.flirt;
        case 'Networking':   return PlaceMood.networking;
        case 'Group invite': return PlaceMood.social;
        case 'Hanging out':  return PlaceMood.social;
        case 'Just vibing':  return PlaceMood.vibing;
      }
    }
    if (storyCount >= 5) return PlaceMood.busy;
    if (storyCount >= 2) return PlaceMood.social;
    return PlaceMood.calm;
  }

  String get vibeLabel => mood.label;
  Color get vibeColor  => mood.color;
  bool  get isActive   => storyCount > 0;
}

class VennPlace {
  final String id;
  final String name;
  final String category;
  final String address;
  final double lat;
  final double lng;
  final int storyCount;

  const VennPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.lat,
    required this.lng,
    this.storyCount = 0,
  });

  factory VennPlace.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return VennPlace(
      id: doc.id,
      name: (data['name'] ?? 'Unknown').toString(),
      category: (data['category'] ?? 'place').toString(),
      address: (data['address'] ?? '').toString(),
      lat: (data['lat'] as num?)?.toDouble() ?? 0,
      lng: (data['lng'] as num?)?.toDouble() ?? 0,
      storyCount: (data['storyCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap(String geohash, GeoPoint geopoint) => {
    'name': name,
    'category': category,
    'address': address,
    'lat': lat,
    'lng': lng,
    'geo': {
      'geohash': geohash,
      'geopoint': geopoint,
    },
    'storyCount': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };
}

class PlacesService {
  final _firestore = FirebaseFirestore.instance;

  // ── Search places via Nominatim (free, no API key) ─────────────────────────

  Future<List<VennPlace>> searchPlaces(String query) async {
    if (query.trim().isEmpty) return [];

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
        '?q=${Uri.encodeComponent(query)}'
        '&format=json'
        '&limit=8'
        '&addressdetails=1',
      );

      final response = await http.get(
        uri,
        headers: {
          // Nominatim requires a user-agent
          'User-Agent': 'VennApp/1.0',
          'Accept-Language': 'en',
        },
      );

      if (response.statusCode != 200) return [];

      final List<dynamic> results = jsonDecode(response.body);

      return results.map((r) {
        final type = (r['type'] ?? '').toString();
        final osmClass = (r['class'] ?? '').toString();
        final category = _mapCategory(osmClass, type);

        final address = r['display_name']?.toString() ?? '';
        final shortAddress = address.split(',').take(2).join(',').trim();

        return VennPlace(
          id: '',
          name: r['name']?.toString().isNotEmpty == true
              ? r['name'].toString()
              : shortAddress,
          category: category,
          address: shortAddress,
          lat: double.tryParse(r['lat']?.toString() ?? '0') ?? 0,
          lng: double.tryParse(r['lon']?.toString() ?? '0') ?? 0,
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  String _mapCategory(String osmClass, String type) {
    if (osmClass == 'amenity') {
      switch (type) {
        case 'cafe':
        case 'coffee_shop':
          return 'cafe';
        case 'restaurant':
        case 'fast_food':
        case 'food_court':
          return 'restaurant';
        case 'bar':
        case 'pub':
        case 'nightclub':
          return 'club';
        case 'gym':
        case 'fitness_centre':
          return 'gym';
        case 'university':
        case 'college':
        case 'school':
          return 'campus';
        case 'library':
          return 'library';
        case 'cinema':
        case 'theatre':
          return 'entertainment';
      }
    }
    if (osmClass == 'leisure') {
      switch (type) {
        case 'park':
        case 'garden':
          return 'park';
        case 'fitness_centre':
        case 'sports_centre':
          return 'gym';
        case 'stadium':
          return 'stadium';
      }
    }
    if (osmClass == 'shop') {
      switch (type) {
        case 'mall':
        case 'supermarket':
          return 'mall';
      }
    }
    return 'place';
  }

  // ── Save a place to Firestore ──────────────────────────────────────────────

  Future<String> savePlace(VennPlace place) async {
    final existing = await _findExisting(place.lat, place.lng, place.name);
    if (existing != null) return existing;

    final geoPoint = GeoFirePoint(GeoPoint(place.lat, place.lng));
    final ref = await _firestore.collection('places').add(
      place.toMap(geoPoint.geohash, geoPoint.geopoint),
    );
    return ref.id;
  }

  Future<String?> _findExisting(double lat, double lng, String name) async {
    final snap = await _firestore
        .collection('places')
        .where('name', isEqualTo: name)
        .limit(1)
        .get();

    if (snap.docs.isNotEmpty) return snap.docs.first.id;
    return null;
  }

  // ── Stream nearby places ───────────────────────────────────────────────────

  Stream<List<VennPlace>> streamNearbyPlaces({
    required double lat,
    required double lng,
    double radiusKm = 2.0,
  }) {
    final center = GeoFirePoint(GeoPoint(lat, lng));

    return GeoCollectionReference<Map<String, dynamic>>(
      _firestore.collection('places'),
    ).subscribeWithin(
      center: center,
      radiusInKm: radiusKm,
      field: 'geo',
      geopointFrom: (data) =>
          (data['geo']?['geopoint'] as GeoPoint?) ??
          const GeoPoint(0, 0),
    ).map((docs) => docs
        .map((doc) => VennPlace.fromFirestore(
            doc))
        .toList());
  }

  // ── Get a single place ─────────────────────────────────────────────────────

  Future<VennPlace?> getPlace(String placeId) async {
    final doc = await _firestore.collection('places').doc(placeId).get();
    if (!doc.exists) return null;
    return VennPlace.fromFirestore(doc);
  }

  // ── Stream all places (for map) ────────────────────────────────────────────

  Stream<List<VennPlace>> streamAllPlaces() {
    return _firestore
        .collection('places')
        .orderBy('storyCount', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => VennPlace.fromFirestore(doc)).toList());
  }

  // ── Get place activity once ────────────────────────────────────────────────

  Future<PlaceActivity> getPlaceActivity(String placeId) async {
    final snap = await _firestore
        .collection('places')
        .doc(placeId)
        .collection('stories')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .get();

    int openConversations = 0;
    final Map<String, int> intentCounts = {};

    for (final doc in snap.docs) {
      final data = doc.data();
      final joinable = data['joinable'] as String?;
      final intent = data['intent'] as String?;

      if (joinable == 'openToReplies' || joinable == 'openToJoin') {
        openConversations++;
      }
      if (intent != null) {
        intentCounts[intent] = (intentCounts[intent] ?? 0) + 1;
      }
    }

    String? dominantIntent;
    if (intentCounts.isNotEmpty) {
      dominantIntent = intentCounts.entries
          .reduce((a, b) => a.value > b.value ? a : b)
          .key;
    }

    return PlaceActivity(
      storyCount: snap.docs.length,
      openConversations: openConversations,
      dominantIntent: dominantIntent,
      intentCounts: intentCounts,
    );
  }

  // ── Stream live place activity ─────────────────────────────────────────────

  Stream<PlaceActivity> streamPlaceActivity(String placeId) {
    return _firestore
        .collection('places')
        .doc(placeId)
        .collection('stories')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .snapshots()
        .asyncMap((snap) async {
      int openConversations = 0;
      final Map<String, int> intentCounts = {};

      for (final doc in snap.docs) {
        final data = doc.data();
        final joinable = data['joinable'] as String?;
        final intent = data['intent'] as String?;

        if (joinable == 'openToReplies' || joinable == 'openToJoin') {
          openConversations++;
        }
        if (intent != null) {
          intentCounts[intent] = (intentCounts[intent] ?? 0) + 1;
        }
      }

      String? dominantIntent;
      if (intentCounts.isNotEmpty) {
        dominantIntent = intentCounts.entries
            .reduce((a, b) => a.value > b.value ? a : b)
            .key;
      }

      final activity = PlaceActivity(
        storyCount: snap.docs.length,
        openConversations: openConversations,
        dominantIntent: dominantIntent,
        intentCounts: intentCounts,
      );

      // Write mood back to the place document for cheap reads elsewhere
      try {
        await _firestore.collection('places').doc(placeId).set({
          'currentMood': activity.mood.name,
          'storyCount': snap.docs.length,
          'lastActivityAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {
        // Best-effort — don't break the stream if the write fails
      }

      return activity;
    });
  }
}
