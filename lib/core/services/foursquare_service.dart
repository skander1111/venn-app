import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_keys.dart';

// ── Category emoji map ────────────────────────────────────────────────────────

const Map<String, String> kCategoryEmoji = {
  'cafe': '☕',
  'bar': '🍺',
  'club': '🎵',
  'gym': '🏋️',
  'restaurant': '🍽️',
  'park': '🌳',
  'campus': '🎓',
  'mall': '🛍️',
  'place': '📍',
};

const List<String> kMapCategories = [
  'All',
  'cafe',
  'bar',
  'club',
  'gym',
  'restaurant',
  'park',
  'campus',
  'mall',
];

// ── Model ─────────────────────────────────────────────────────────────────────

class FoursquarePlace {
  final String fsqId;
  final String name;
  final String category;
  final String address;
  final double lat;
  final double lng;
  final int storyCount;

  const FoursquarePlace({
    required this.fsqId,
    required this.name,
    required this.category,
    required this.address,
    required this.lat,
    required this.lng,
    this.storyCount = 0,
  });

  String get emoji => kCategoryEmoji[category] ?? '📍';

  factory FoursquarePlace.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return FoursquarePlace(
      fsqId: doc.id,
      name: (data['name'] ?? 'Unknown').toString(),
      category: (data['category'] ?? 'place').toString(),
      address: (data['address'] ?? '').toString(),
      lat: (data['lat'] as num?)?.toDouble() ?? 0,
      lng: (data['lng'] as num?)?.toDouble() ?? 0,
      storyCount: (data['storyCount'] as num?)?.toInt() ?? 0,
    );
  }
}

// ── Service ───────────────────────────────────────────────────────────────────

class FoursquareService {
  static const _foursquareUrl =
      'https://places-api.foursquare.com/places/search';

  // Overpass mirrors used as a fallback if Foursquare fails.
  static const _overpassUrls = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  final _firestore = FirebaseFirestore.instance;

  // ── Public entry point ─────────────────────────────────────────────────────

  Future<List<FoursquarePlace>> getNearbyPlaces({
    required double lat,
    required double lng,
    double radiusM = 1500,
  }) async {
    final cacheKey = 'v4_${lat.toStringAsFixed(3)}_${lng.toStringAsFixed(3)}';
    final cacheDoc = _firestore.collection('places_cache').doc(cacheKey);

    final snap = await cacheDoc.get();
    final cachedIds = snap.exists
        ? List<String>.from(snap.data()?['placeIds'] ?? [])
        : <String>[];
    if (snap.exists) {
      final cachedAt = (snap.data()?['cachedAt'] as Timestamp?)?.toDate();
      if (cachedAt != null &&
          DateTime.now().difference(cachedAt).inHours < 24 &&
          cachedIds.isNotEmpty) {
        return _loadFromCache(cachedIds);
      }
    }

    debugPrint('[Places] Cache miss — fetching from Foursquare');
    var places = await _fetchFromFoursquare(lat, lng, radiusM);

    if (places.isEmpty) {
      debugPrint('[Places] Foursquare returned 0 — falling back to Overpass');
      places = await _fetchFromOverpass(lat, lng, radiusM);
    }
    debugPrint('[Places] Got ${places.length} places');

    if (places.isNotEmpty) {
      await _savePlacesToFirestore(places);
      final ids = places.map((p) => p.fsqId).toList();
      await cacheDoc.set({
        'placeIds': ids,
        'cachedAt': FieldValue.serverTimestamp(),
      });
      return places;
    }

    if (cachedIds.isNotEmpty) {
      debugPrint('[Places] Both APIs failed — serving stale cache');
      return _loadFromCache(cachedIds);
    }
    return [];
  }

  // ── Foursquare Places API ────────────────────────────────────────────────

  Future<List<FoursquarePlace>> _fetchFromFoursquare(
      double lat, double lng, double radiusM) async {
    try {
      final r = radiusM.toInt().clamp(1, 100000);
      final uri = Uri.parse(_foursquareUrl).replace(queryParameters: {
        'll': '$lat,$lng',
        'radius': '$r',
        'limit': '50',
        'fields': 'fsq_place_id,name,latitude,longitude,categories,location',
      });

      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer ${ApiKeys.foursquare}',
          'X-Places-Api-Version': ApiKeys.foursquareApiVersion,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        debugPrint('[Places] Foursquare HTTP ${response.statusCode}: '
            '${response.body.substring(0, response.body.length.clamp(0, 200))}');
        return [];
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (body['results'] as List?) ?? [];

      final out = <FoursquarePlace>[];
      final seen = <String>{};
      for (final r in results) {
        final m = r as Map<String, dynamic>;
        final id = m['fsq_place_id']?.toString();
        final name = m['name']?.toString().trim();
        if (id == null || name == null || name.isEmpty) continue;
        if (seen.contains(id)) continue;
        seen.add(id);

        final placeLat = (m['latitude'] as num?)?.toDouble();
        final placeLng = (m['longitude'] as num?)?.toDouble();
        if (placeLat == null || placeLng == null) continue;

        final category = _mapFoursquareCategories(
            m['categories'] as List? ?? const []);
        final address =
            (m['location']?['formatted_address'] as String?) ?? '';

        out.add(FoursquarePlace(
          fsqId: 'fsq_$id',
          name: name,
          category: category,
          address: address,
          lat: placeLat,
          lng: placeLng,
        ));
      }
      return out;
    } catch (e) {
      debugPrint('[Places] Foursquare error: $e');
      return [];
    }
  }

  // Foursquare returns multiple categories per place; pick the first match
  // against our internal buckets, falling back to "place".
  String _mapFoursquareCategories(List categories) {
    for (final c in categories) {
      final m = c as Map<String, dynamic>;
      final iconPrefix = (m['icon']?['prefix'] as String? ?? '').toLowerCase();
      final name = (m['name'] as String? ?? '').toLowerCase();

      // Cafe / coffee / bakery / ice cream
      if (iconPrefix.contains('/cafe_') ||
          iconPrefix.contains('/coffeeshop_') ||
          iconPrefix.contains('/icecream_') ||
          iconPrefix.contains('/bakery_') ||
          name.contains('café') ||
          name.contains('cafe') ||
          name.contains('coffee') ||
          name.contains('bakery') ||
          name.contains('ice cream')) {
        return 'cafe';
      }

      // Bar / pub / brewery / cocktail
      if (iconPrefix.contains('/bar_') ||
          iconPrefix.contains('/pub_') ||
          iconPrefix.contains('/cocktail_') ||
          iconPrefix.contains('/winery_') ||
          iconPrefix.contains('/beergarden_') ||
          iconPrefix.contains('/brewery_') ||
          name == 'bar' ||
          name.contains('pub') ||
          name.contains('brewery') ||
          name.contains('cocktail') ||
          name.contains('beer garden') ||
          name.contains('wine bar')) {
        return 'bar';
      }

      // Clubs / nightclubs
      if (iconPrefix.contains('/nightclub_') ||
          name.contains('nightclub') ||
          name.contains('night club') ||
          name.contains('discoteca') ||
          name.contains('disco')) {
        return 'club';
      }

      // Gym / fitness / yoga / crossfit
      if (iconPrefix.contains('/gym_') ||
          iconPrefix.contains('/fitness') ||
          iconPrefix.contains('/yoga') ||
          iconPrefix.contains('/martial') ||
          name.contains('gym') ||
          name.contains('fitness') ||
          name.contains('yoga') ||
          name.contains('crossfit') ||
          name.contains('pilates') ||
          name.contains('martial arts') ||
          name.contains('boxing') ||
          name.contains('climbing')) {
        return 'gym';
      }

      // Park / garden / plaza
      if (iconPrefix.contains('/park_') ||
          iconPrefix.contains('/garden_') ||
          iconPrefix.contains('/plaza_') ||
          name == 'park' ||
          name.contains('garden') ||
          name.contains('plaza')) {
        return 'park';
      }

      // Campus / university / school
      if (iconPrefix.contains('/university') ||
          iconPrefix.contains('/college') ||
          iconPrefix.contains('/school_') ||
          name.contains('university') ||
          name.contains('college') ||
          name.contains('school')) {
        return 'campus';
      }

      // Mall / supermarket / shopping
      if (iconPrefix.contains('/mall_') ||
          iconPrefix.contains('/supermarket_') ||
          iconPrefix.contains('/shopping') ||
          name.contains('mall') ||
          name.contains('supermarket') ||
          name.contains('shopping center') ||
          name.contains('department store')) {
        return 'mall';
      }

      // Anything else under /food/ → restaurant
      if (iconPrefix.contains('/food/') ||
          name.contains('restaurant') ||
          name.contains('pizza') ||
          name.contains('burger') ||
          name.contains('sushi') ||
          name.contains('steakhouse')) {
        return 'restaurant';
      }
    }
    return 'place';
  }

  // ── Overpass fallback ─────────────────────────────────────────────────────

  Future<List<FoursquarePlace>> _fetchFromOverpass(
      double lat, double lng, double radiusM) async {
    // Keep the free OpenStreetMap servers happy: smaller radius, fewer results.
    final r = radiusM.clamp(300, 1200).toInt();
    final query = '''
[out:json][timeout:20];
(
  node["amenity"~"restaurant|fast_food|cafe|bar|pub|nightclub|biergarten|food_court|ice_cream|gym|fitness_centre|library|cinema|theatre|university|college|school|marketplace|community_centre|arts_centre"](around:$r,$lat,$lng);
  node["leisure"~"fitness_centre|sports_centre|gym|park|garden|stadium|pitch|swimming_pool|playground|dance"](around:$r,$lat,$lng);
  node["shop"~"mall|supermarket|convenience|department_store|books|sports"](around:$r,$lat,$lng);
  node["tourism"~"museum|gallery|attraction|hostel|hotel|viewpoint"](around:$r,$lat,$lng);
  way["amenity"~"restaurant|fast_food|cafe|bar|pub|nightclub|biergarten|food_court|gym|fitness_centre|library|cinema|theatre|university|college|school|community_centre|arts_centre"](around:$r,$lat,$lng);
  way["leisure"~"fitness_centre|sports_centre|gym|park|garden|stadium|pitch|swimming_pool"](around:$r,$lat,$lng);
  way["shop"~"mall|supermarket|department_store"](around:$r,$lat,$lng);
  way["tourism"~"museum|gallery|attraction"](around:$r,$lat,$lng);
);
out center 120;
''';

    for (final url in _overpassUrls) {
      try {
        // Overpass servers reject anonymous clients: identify the app.
        final response = await http
            .post(
              Uri.parse(url),
              headers: const {
                'User-Agent': 'Venn/2.0 (com.venn.app; Flutter)',
                'Accept': 'application/json',
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          debugPrint('[Places] Overpass $url returned ${response.statusCode}');
          continue;
        }

        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final elements = (body['elements'] as List?) ?? [];
        if (elements.isEmpty) continue;

        final parsed = _parseOverpassElements(elements);
        if (parsed.isNotEmpty) return parsed;
      } catch (e) {
        debugPrint('[Places] Overpass $url failed: $e');
      }
    }
    return [];
  }

  List<FoursquarePlace> _parseOverpassElements(List elements) {
    final places = <FoursquarePlace>[];
    final seen = <String>{};

    for (final el in elements) {
      final tags = el['tags'] as Map<String, dynamic>? ?? {};
      final name = (tags['name'] ??
              tags['name:en'] ??
              tags['brand'] ??
              tags['operator'] ??
              tags['short_name'])
          ?.toString()
          .trim();
      if (name == null || name.isEmpty) continue;

      double placeLat, placeLng;
      final type = el['type']?.toString();
      if (type == 'way' || type == 'relation') {
        final center = el['center'] as Map<String, dynamic>?;
        if (center == null) continue;
        placeLat = (center['lat'] as num).toDouble();
        placeLng = (center['lon'] as num).toDouble();
      } else {
        if (el['lat'] == null || el['lon'] == null) continue;
        placeLat = (el['lat'] as num).toDouble();
        placeLng = (el['lon'] as num).toDouble();
      }

      final amenity = tags['amenity']?.toString() ?? '';
      final leisure = tags['leisure']?.toString() ?? '';
      final shop = tags['shop']?.toString() ?? '';
      final tourism = tags['tourism']?.toString() ?? '';
      final category = _mapOsmTags(amenity, leisure, shop, tourism);

      final id = 'osm_${type}_${el['id']}';
      if (seen.contains(id)) continue;
      seen.add(id);

      final street = tags['addr:street']?.toString() ?? '';
      final number = tags['addr:housenumber']?.toString() ?? '';
      final address = (number.isNotEmpty && street.isNotEmpty)
          ? '$number $street'
          : street;

      places.add(FoursquarePlace(
        fsqId: id,
        name: name,
        category: category,
        address: address,
        lat: placeLat,
        lng: placeLng,
      ));
    }
    return places;
  }

  String _mapOsmTags(
      String amenity, String leisure, String shop, String tourism) {
    switch (amenity) {
      case 'cafe':
      case 'coffee_shop':
      case 'ice_cream':
        return 'cafe';
      case 'bar':
      case 'pub':
      case 'biergarten':
        return 'bar';
      case 'nightclub':
        return 'club';
      case 'gym':
      case 'fitness_centre':
        return 'gym';
      case 'restaurant':
      case 'fast_food':
      case 'food_court':
        return 'restaurant';
      case 'university':
      case 'college':
      case 'school':
        return 'campus';
      case 'library':
      case 'cinema':
      case 'theatre':
      case 'arts_centre':
      case 'community_centre':
        return 'place';
      case 'marketplace':
        return 'mall';
    }
    switch (leisure) {
      case 'park':
      case 'garden':
      case 'playground':
        return 'park';
      case 'fitness_centre':
      case 'sports_centre':
      case 'pitch':
      case 'swimming_pool':
      case 'dance':
        return 'gym';
      case 'stadium':
        return 'place';
    }
    switch (shop) {
      case 'mall':
      case 'supermarket':
      case 'department_store':
      case 'books':
      case 'sports':
      case 'convenience':
        return 'mall';
    }
    switch (tourism) {
      case 'museum':
      case 'gallery':
      case 'attraction':
      case 'viewpoint':
        return 'place';
    }
    return 'place';
  }

  // ── Save places to Firestore (preserve existing storyCount) ───────────────

  Future<void> _savePlacesToFirestore(List<FoursquarePlace> places) async {
    final batch = _firestore.batch();
    for (final place in places) {
      final ref =
          _firestore.collection('places_cache_data').doc(place.fsqId);
      final existing = await ref.get();
      batch.set(ref, {
        'name': place.name,
        'category': place.category,
        'address': place.address,
        'lat': place.lat,
        'lng': place.lng,
        'storyCount': existing.data()?['storyCount'] ?? 0,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }

  Future<List<FoursquarePlace>> _loadFromCache(List<String> ids) async {
    if (ids.isEmpty) return [];
    final snaps = await Future.wait(
      ids.map((id) =>
          _firestore.collection('places_cache_data').doc(id).get()),
    );
    return snaps
        .where((s) => s.exists)
        .map((s) => FoursquarePlace.fromFirestore(s))
        .toList();
  }

  // ── Live story count stream ────────────────────────────────────────────────

  Stream<Map<String, int>> streamPlaceStoryCounts(List<String> fsqIds) {
    if (fsqIds.isEmpty) return Stream.value({});
    final chunks = <List<String>>[];
    for (var i = 0; i < fsqIds.length; i += 10) {
      chunks.add(fsqIds.sublist(
          i, i + 10 > fsqIds.length ? fsqIds.length : i + 10));
    }

    final streams = chunks.map((chunk) {
      return _firestore
          .collection('places_cache_data')
          .where(FieldPath.documentId, whereIn: chunk)
          .snapshots()
          .map((snap) {
        final map = <String, int>{};
        for (final doc in snap.docs) {
          map[doc.id] =
              (doc.data()['storyCount'] as num?)?.toInt() ?? 0;
        }
        return map;
      });
    });

    return streams.fold<Stream<Map<String, int>>>(
      Stream.value({}),
      (combined, stream) => combined.asyncExpand(
        (acc) => stream.map((chunk) => {...acc, ...chunk}),
      ),
    );
  }
}
