import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/services/foursquare_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/places_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/block_report_sheet.dart';
import '../../../core/widgets/place_pin.dart';
import '../../../core/widgets/place_bottom_sheet.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../../core/widgets/venn_logo.dart';
import '../../../core/widgets/venn_logo_animated.dart';
import '../../groups/presentation/group_chat_page.dart';
import '../../profile/presentation/public_profile_page.dart';
import '../../places/presentation/search_place_page.dart';
import 'ar_view_page.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with TickerProviderStateMixin {
  final _mapController = MapController();
  final _locationService = LocationService();
  final _foursquareService = FoursquareService();
  LatLng _center = const LatLng(48.8566, 2.3522);
  bool _locationLoaded = false;
  List<FoursquarePlace> _places = [];
  List<Map<String, dynamic>> _nearbyUsers = [];

  bool _showPeople = true;
  bool _showPlaces = true;
  String _selectedCategory = 'All';
  bool _placesLoading = false;
  bool _showLogoAnimation = true;

  final Map<String, int> _groupCounts = {};
  final Map<String, bool> _liveGroups = {};
  StreamSubscription? _nearbyUsersSub;
  StreamSubscription? _intentionsSub;

  // Live intentions (groups with their own lat/lng). Drives the pins.
  List<_IntentionPin> _intentions = const [];

  // Currently highlighted category (null = no highlight, all pins normal)
  String? _highlightedCategoryId;

  // Pulse animation for active place markers
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _loadLocation();
    _watchGroupCounts();
    _watchIntentions();
    // Replay logo animation each time map tab is opened
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _showLogoAnimation = true);
    });
  }

  @override
  void dispose() {
    _nearbyUsersSub?.cancel();
    _intentionsSub?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _watchIntentions() {
    _intentionsSub = FirebaseFirestore.instance
        .collection('groups')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .snapshots()
        .listen((snap) {
      final pins = <_IntentionPin>[];
      for (final doc in snap.docs) {
        final data = doc.data();
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        // Skip ones that don't have intent fields — old-style groups
        // attached to a place are already represented by the place pin.
        final categoryId = (data['categoryId'] as String?) ?? '';
        if (categoryId.isEmpty) continue;
        pins.add(_IntentionPin(
          groupId: doc.id,
          lat: lat,
          lng: lng,
          name: (data['name'] ?? 'Group').toString(),
          intent: (data['intent'] as String?) ?? '',
          categoryId: categoryId,
          memberCount: (data['memberIds'] as List?)?.length ?? 0,
          city: (data['city'] as String?) ?? '',
          isLive: (data['isLive'] as bool?) ?? false,
        ));
      }
      if (mounted) setState(() => _intentions = pins);
    });
  }

  void _watchGroupCounts() {
    FirebaseFirestore.instance
        .collection('groups')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .snapshots()
        .listen((snap) {
      final counts = <String, int>{};
      final live = <String, bool>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        final placeId = data['linkedPlaceId'] as String?;
        if (placeId != null) {
          counts[placeId] = (counts[placeId] ?? 0) + 1;
          if (data['isLive'] == true) {
            live[placeId] = true;
          }
        }
      }
      if (mounted) {
        setState(() {
          _groupCounts
            ..clear()
            ..addAll(counts);
          _liveGroups
            ..clear()
            ..addAll(live);
        });
      }
    });
  }

  Future<void> _loadLocation() async {
    // Update current user's geo position in Firestore so they appear for others
    _locationService.updateMyLocation();

    final position = await _locationService.getCurrentPosition();
    if (position != null && mounted) {
      setState(() {
        _center = LatLng(position.latitude, position.longitude);
        _locationLoaded = true;
      });
      _mapController.move(_center, 15);
      _loadNearbyPlaces(position.latitude, position.longitude);
    }
    if (mounted) {
      _loadNearbyUsers(
        position?.latitude ?? _center.latitude,
        position?.longitude ?? _center.longitude,
      );
    }
  }

  Future<void> _loadNearbyPlaces(double lat, double lng) async {
    if (mounted) setState(() => _placesLoading = true);
    try {
      final places = await _foursquareService.getNearbyPlaces(
        lat: lat,
        lng: lng,
        radiusM: 1500,
      );
      if (mounted) setState(() => _places = places);
    } catch (e) {
      debugPrint('[Map] Places load error: $e');
    }
    if (mounted) setState(() => _placesLoading = false);
  }

  void _loadNearbyUsers(double lat, double lng) {
    _nearbyUsersSub?.cancel();
    _nearbyUsersSub = _locationService
        .streamNearbyUsers(radiusKm: 2.0, centerLat: lat, centerLng: lng)
        .listen((docs) {
      final users = docs
          .where((doc) {
            final data = doc.data();
            return data != null &&
                data['lat'] != null &&
                data['lng'] != null;
          })
          .map((doc) {
            final data = doc.data()!;
            return {
              'uid': doc.id,
              'name': (data['name'] ?? 'Unknown').toString(),
              'photoUrl': (data['photoUrl'] ?? '').toString(),
              'lat': (data['lat'] as num).toDouble(),
              'lng': (data['lng'] as num).toDouble(),
              'reputationScore':
                  (data['reputationScore'] as num?)?.toDouble() ?? 0.0,
            };
          })
          .toList();

      if (mounted) setState(() => _nearbyUsers = users);
    });
  }

  List<FoursquarePlace> get _filteredPlaces {
    if (_selectedCategory == 'All') return _places;
    return _places.where((p) => p.category == _selectedCategory).toList();
  }

  // Active places (has stories)
  List<FoursquarePlace> get _activePlaces =>
      _filteredPlaces.where((p) => p.storyCount > 0).toList();

  void _showUserCard(Map<String, dynamic> user) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: VennColors.textPrimary,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            VennAvatar(
              name: user['name'].toString(),
              photoUrl: user['photoUrl'].toString(),
              size: 72,
            ),
            const SizedBox(height: 14),
            Text(
              user['name'].toString(),
              style: GoogleFonts.bricolageGrotesque(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: VennColors.surface,
              ),
            ),
            if ((user['reputationScore'] as double) > 0) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.star_rounded, color: VennColors.sun, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    (user['reputationScore'] as double).toStringAsFixed(1),
                    style: const TextStyle(
                      color: VennColors.sun,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: VennColors.leaf),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_searching_rounded,
                      color: VennColors.leaf, size: 13),
                  SizedBox(width: 6),
                  Text(
                    'Approximate area only',
                    style: TextStyle(
                      color: VennColors.leaf,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PublicProfilePage(
                    uid: user['uid'].toString(),
                    name: user['name'].toString(),
                  ),
                ));
              },
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [VennColors.sun, VennColors.sun],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: VennColors.sun.withOpacity(0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    'View Profile',
                    style: TextStyle(
                      color: VennColors.sunTint,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop();
                BlockReportSheet.show(
                  context,
                  targetUid: user['uid'].toString(),
                  targetName: user['name'].toString(),
                );
              },
              child: Container(
                width: double.infinity,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: Text(
                    'Block or Report',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredPlaces;
    final totalStories = filtered.where((p) => p.storyCount > 0).length;
    final activePlaces = _activePlaces;

    return Scaffold(
      backgroundColor: VennColors.textPrimary,
      body: Stack(
        children: [
          // ── Map ──────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 15,
              minZoom: 10,
              maxZoom: 18,
            ),
            children: [
              // Snapchat-style light colorful map tiles
              TileLayer(
                urlTemplate:
                    'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'com.venn.app',
              ),

              // ── Heatmap glow blobs for active places (Snap Map style) ──
              if (_showPlaces && activePlaces.isNotEmpty)
                AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, __) => CircleLayer(
                    circles: activePlaces.map((place) {
                      final activity = PlaceActivity(
                        storyCount: place.storyCount,
                        openConversations: 0,
                        intentCounts: const {},
                      );
                      final color = activity.mood.color;
                      return CircleMarker(
                        point: LatLng(place.lat, place.lng),
                        radius: (60 + (place.storyCount * 8).clamp(0, 80)).toDouble(),
                        useRadiusInMeter: false,
                        color: color.withOpacity(0.12 * _pulseAnim.value),
                        borderColor: color.withOpacity(0.25 * _pulseAnim.value),
                        borderStrokeWidth: 1.5,
                      );
                    }).toList(),
                  ),
                ),

              MarkerLayer(
                markers: [
                  // ── My location ─────────────────────────────────────
                  if (_locationLoaded)
                    Marker(
                      point: _center,
                      width: 28,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: VennColors.sky,
                          border: Border.all(color: VennColors.onAccent, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: VennColors.sky.withOpacity(0.5),
                              blurRadius: 12,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                      ),
                    ),

                  // ── Nearby user markers (Snap Map Bitmoji style) ─────
                  if (_showPeople)
                    ..._nearbyUsers.map((user) {
                      final lat = user['lat'] as double;
                      final lng = user['lng'] as double;
                      final random = math.Random(user['uid'].toString().hashCode);
                      final offsetLat = (random.nextDouble() - 0.5) * 0.00022;
                      final offsetLng = (random.nextDouble() - 0.5) * 0.00022;

                      return Marker(
                        point: LatLng(lat + offsetLat, lng + offsetLng),
                        width: 56,
                        height: 68,
                        child: GestureDetector(
                          onTap: () => _showUserCard(user),
                          child: _SnapStyleUserMarker(
                            name: user['name'].toString(),
                            photoUrl: user['photoUrl'].toString(),
                          ),
                        ),
                      );
                    }),

                  // ── Place markers ─────────────────────────────────────
                  if (_showPlaces)
                    ...filtered.map((place) {
                      return Marker(
                        point: LatLng(place.lat, place.lng),
                        width: 80,
                        height: 80,
                        child: FutureBuilder<PlaceActivity>(
                          future: PlacesService()
                              .getPlaceActivity(place.fsqId),
                          builder: (context, snap) {
                            final activity = snap.data ??
                                const PlaceActivity(
                                  storyCount: 0,
                                  openConversations: 0,
                                  intentCounts: {},
                                );
                            return PlacePin(
                              emoji: place.emoji,
                              energy: activity.energy,
                              storyCount: activity.storyCount,
                              groupCount:
                                  _groupCounts[place.fsqId] ?? 0,
                              isLiveGroup:
                                  _liveGroups[place.fsqId] ?? false,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                PlaceBottomSheet.show(
                                  context,
                                  placeId: place.fsqId,
                                  placeName: place.name,
                                  placeCategory: place.category,
                                  placeEmoji: place.emoji,
                                  placeLat: place.lat,
                                  placeLng: place.lng,
                                );
                              },
                            );
                          },
                        ),
                      );
                    }),

                  // ── Intention pins ─────────────────────────────────────
                  ..._intentions.map((p) {
                    final dim = _highlightedCategoryId != null &&
                        _highlightedCategoryId != p.categoryId;
                    final highlighted =
                        _highlightedCategoryId == p.categoryId;
                    return Marker(
                      point: LatLng(p.lat, p.lng),
                      width: 64,
                      height: 64,
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => GroupChatPage(
                                groupId: p.groupId,
                                groupName: p.name,
                              ),
                            ),
                          );
                        },
                        child: AnimatedBuilder(
                          animation: _pulseAnim,
                          builder: (_, __) => _IntentionMarker(
                            pin: p,
                            pulse: _pulseAnim.value,
                            dim: dim,
                            highlighted: highlighted,
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),

          // ── Top header bar (Snap Map style) ──────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    // Title pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: VennColors.textPrimary,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 400),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(opacity: animation, child: child),
                            child: _showLogoAnimation
                                ? VennLogoAnimated(
                                    key: const ValueKey('animated'),
                                    height: 36,
                                    showText: true,
                                    onComplete: () {
                                      if (mounted) {
                                        setState(() => _showLogoAnimation = false);
                                      }
                                    },
                                  )
                                : const VennLogo(
                                    key: ValueKey('static'),
                                    height: 36,
                                    showText: true,
                                  ),
                          ),
                          if (_nearbyUsers.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: VennColors.sun,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${_nearbyUsers.length} nearby',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: VennColors.sunTint,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const Spacer(),

                    // Loading indicator
                    if (_placesLoading)
                      Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: VennColors.textPrimary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(9),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: VennColors.sky,
                          ),
                        ),
                      ),

                    // Add place button (Snap Map yellow style)
                    GestureDetector(
                      onTap: () async {
                        final result =
                            await Navigator.of(context).push<String>(
                          MaterialPageRoute(
                            builder: (_) => const SearchPlacePage(),
                          ),
                        );
                        if (result != null) _loadLocation();
                      },
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: VennColors.sun,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: VennColors.sun.withOpacity(0.5),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_location_alt_rounded,
                          color: VennColors.sunTint,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Category filter strip ─────────────────────────────────────
          Positioned(
            top: 86,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: kMapCategories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final cat = kMapCategories[i];
                  final selected = _selectedCategory == cat;
                  final emoji =
                      cat == 'All' ? '🗺️' : kCategoryEmoji[cat] ?? '📍';
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedCategory = cat);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: selected
                            ? VennColors.surface
                            : VennColors.textPrimary,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(
                                selected ? 0.2 : 0.08),
                            blurRadius: selected ? 8 : 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(emoji,
                              style: const TextStyle(fontSize: 13)),
                          const SizedBox(width: 5),
                          Text(
                            cat == 'All'
                                ? 'All'
                                : cat[0].toUpperCase() + cat.substring(1),
                            style: TextStyle(
                              fontSize: 12,
                              color: selected
                                  ? VennColors.textPrimary
                                  : VennColors.textMuted,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // ── Intent-category pulse strip ──────────────────────────────
          // Tap a category to make matching intent pins glow gold and dim
          // the rest. Tap again or tap "All" to clear.
          Positioned(
            top: 130,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: kIntentCategories.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    final selected = _highlightedCategoryId == null;
                    return _IntentChipMini(
                      emoji: '✨',
                      label: 'All',
                      selected: selected,
                      onTap: () => setState(
                          () => _highlightedCategoryId = null),
                    );
                  }
                  final cat = kIntentCategories[i - 1];
                  final selected = _highlightedCategoryId == cat.id;
                  return _IntentChipMini(
                    emoji: cat.emoji,
                    label: cat.label,
                    selected: selected,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _highlightedCategoryId = selected ? null : cat.id;
                      });
                    },
                  );
                },
              ),
            ),
          ),

          // ── Layer toggles (right side) ────────────────────────────────
          Positioned(
            top: 138,
            right: 16,
            child: Column(
              children: [
                _SnapToggle(
                  icon: '👤',
                  label: 'People',
                  active: _showPeople,
                  count: _nearbyUsers.length,
                  onTap: () => setState(() => _showPeople = !_showPeople),
                ),
                const SizedBox(height: 8),
                _SnapToggle(
                  icon: '📍',
                  label: 'Places',
                  active: _showPlaces,
                  count: filtered.length,
                  onTap: () => setState(() => _showPlaces = !_showPlaces),
                ),
              ],
            ),
          ),

          // ── Bottom stats pill (Snap Map style) ───────────────────────
          Positioned(
            bottom: 32,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StatPill(
                  icon: '👥',
                  value: '${_nearbyUsers.length}',
                  label: 'nearby',
                ),
                const SizedBox(width: 8),
                _StatPill(
                  icon: '📍',
                  value: '${filtered.length}',
                  label: 'places',
                ),
                if (totalStories > 0) ...[
                  const SizedBox(width: 8),
                  _StatPill(
                    icon: '🔥',
                    value: '$totalStories',
                    label: 'live',
                    highlight: true,
                  ),
                ],
              ],
            ),
          ),

          // ── Locate me button ──────────────────────────────────────────
          Positioned(
            bottom: 88,
            right: 16,
            child: GestureDetector(
              onTap: _loadLocation,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: VennColors.textPrimary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.my_location_rounded,
                  color: VennColors.sky,
                  size: 22,
                ),
              ),
            ),
          ),

          // ── AR "Look around" button ───────────────────────────────────
          Positioned(
            bottom: 142,
            right: 16,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ARViewPage(),
                  ),
                );
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [VennColors.greenDeep, VennColors.green],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: VennColors.green.withOpacity(0.45),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.view_in_ar_rounded,
                  color: VennColors.textPrimary,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Snap Map style user marker (speech bubble with avatar) ───────────────────

class _SnapStyleUserMarker extends StatelessWidget {
  final String name;
  final String photoUrl;

  const _SnapStyleUserMarker({required this.name, required this.photoUrl});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: VennColors.textPrimary,
            border: Border.all(color: VennColors.sun, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipOval(
            child: VennAvatar(name: name, photoUrl: photoUrl, size: 52),
          ),
        ),
        // Snap-style pointer triangle
        CustomPaint(
          size: const Size(12, 7),
          painter: _TrianglePainter(color: VennColors.sun),
        ),
      ],
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  const _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) => old.color != color;
}

// ── Snap-style toggle button ──────────────────────────────────────────────────

class _SnapToggle extends StatelessWidget {
  final String icon;
  final String label;
  final bool active;
  final int count;
  final VoidCallback onTap;

  const _SnapToggle({
    required this.icon,
    required this.label,
    required this.active,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? VennColors.surface : VennColors.textPrimary,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: active ? VennColors.textPrimary : VennColors.textMuted,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(height: 1),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? VennColors.sun
                      : VennColors.sky,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Bottom stats pill ─────────────────────────────────────────────────────────

class _StatPill extends StatelessWidget {
  final String icon;
  final String value;
  final String label;
  final bool highlight;

  const _StatPill({
    required this.icon,
    required this.value,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? VennColors.surface : VennColors.textPrimary,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 5),
          Text(
            '$value $label',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: highlight ? VennColors.textPrimary : VennColors.surface,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Intent category mini-chip ───────────────────────────────────────────────

class _IntentChipMini extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _IntentChipMini({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? VennColors.gold : VennColors.textPrimary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(selected ? 0.18 : 0.06),
              blurRadius: selected ? 8 : 3,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: selected ? VennColors.textPrimary : VennColors.textMuted,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Intention pin model ──────────────────────────────────────────────────────

class _IntentionPin {
  final String groupId;
  final double lat;
  final double lng;
  final String name;
  final String intent;
  final String categoryId;
  final int memberCount;
  final String city;
  final bool isLive;

  const _IntentionPin({
    required this.groupId,
    required this.lat,
    required this.lng,
    required this.name,
    required this.intent,
    required this.categoryId,
    required this.memberCount,
    required this.city,
    required this.isLive,
  });
}

// ── Intention marker — emoji over a glowing dot ──────────────────────────────

class _IntentionMarker extends StatelessWidget {
  final _IntentionPin pin;
  final double pulse;
  final bool dim;
  final bool highlighted;

  const _IntentionMarker({
    required this.pin,
    required this.pulse,
    required this.dim,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    final cat = intentCategoryById(pin.categoryId);
    final emoji = cat?.emoji ?? '🎯';
    final baseColor = highlighted
        ? VennColors.gold
        : (pin.isLive ? VennColors.green : VennColors.teal);
    final opacity = dim ? 0.32 : 1.0;
    final glowStrength = highlighted ? 1.4 : (pin.isLive ? 1.1 : 1.0);

    return Opacity(
      opacity: opacity,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: baseColor.withOpacity(0.18 * pulse * glowStrength),
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: baseColor.withOpacity(0.32 * glowStrength),
              border: Border.all(
                color: baseColor.withOpacity(0.65),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: baseColor.withOpacity(0.45 * glowStrength),
                  blurRadius: 14,
                  spreadRadius: 0.5,
                ),
              ],
            ),
          ),
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: VennColors.background,
              border: Border.all(color: baseColor, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: const TextStyle(fontSize: 14)),
          ),
          if (pin.memberCount > 1)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: VennColors.background,
                    width: 1.2,
                  ),
                ),
                child: Text(
                  '${pin.memberCount}',
                  style: const TextStyle(
                    color: VennColors.textPrimary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
