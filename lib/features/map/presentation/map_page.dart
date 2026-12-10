import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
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
import '../../plans/presentation/plan_widgets.dart';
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
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: VennColors.cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
            24, 12, 24, MediaQuery.of(sheetContext).padding.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: VennColors.borderLight,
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
            const SizedBox(height: 12),
            Text(user['name'].toString(), style: VennType.display(size: 26)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: VennColors.leafTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_searching_rounded,
                      color: VennColors.leaf, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Nearby · approximate area only',
                    style: VennType.body(
                        size: 12,
                        weight: FontWeight.w600,
                        color: VennColors.leaf),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => PublicProfilePage(
                      uid: user['uid'].toString(),
                      name: user['name'].toString(),
                    ),
                  ));
                },
                child: const Text('View profile'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: TextButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  BlockReportSheet.show(
                    context,
                    targetUid: user['uid'].toString(),
                    targetName: user['name'].toString(),
                  );
                },
                style: TextButton.styleFrom(
                    foregroundColor: VennColors.textMuted),
                child: const Text('Block or report'),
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
    final activePlaces = _activePlaces;
    final openPlans = _intentions.length;

    return Scaffold(
      backgroundColor: VennColors.cream,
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
              // OpenStreetMap tiles: free, no API key.
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.venn.app',
                maxZoom: 19,
              ),

              // ── Soft glow around places with activity ──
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

                  // ── People nearby who are open to meet ───────────────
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

                  // ── Plan pins ──────────────────────────────────────────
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
                          PlanSheet.show(context, p.groupId);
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

              const SimpleAttributionWidget(
                source: Text('OpenStreetMap contributors'),
                alignment: Alignment.bottomLeft,
              ),
            ],
          ),

          // ── Top overlay: title, filters, layer toggles ───────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
                          decoration: _floatingDecoration(radius: 20),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Live map',
                                  style: VennType.display(size: 18)),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: VennColors.orangeTint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$openPlans ${openPlans == 1 ? 'plan' : 'plans'} on',
                                  style: VennType.body(
                                    size: 11.5,
                                    weight: FontWeight.w700,
                                    color: VennColors.orangeDeep,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (_placesLoading)
                          Container(
                            width: 40,
                            height: 40,
                            margin: const EdgeInsets.only(right: 8),
                            decoration:
                                _floatingDecoration(shape: BoxShape.circle),
                            child: const Padding(
                              padding: EdgeInsets.all(11),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: VennColors.orange,
                              ),
                            ),
                          ),
                        // Add a place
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
                            decoration: _floatingDecoration(
                              shape: BoxShape.circle,
                              color: VennColors.sun,
                            ),
                            child: const Icon(
                              Icons.add_location_alt_rounded,
                              color: VennColors.ink,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Plan categories: highlight matching plan pins
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: kIntentCategories.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return _MapChip(
                            emoji: '✨',
                            label: 'All plans',
                            selected: _highlightedCategoryId == null,
                            onTap: () => setState(
                                () => _highlightedCategoryId = null),
                          );
                        }
                        final cat = kIntentCategories[i - 1];
                        final selected = _highlightedCategoryId == cat.id;
                        return _MapChip(
                          emoji: cat.emoji,
                          label: cat.label,
                          selected: selected,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _highlightedCategoryId =
                                  selected ? null : cat.id;
                            });
                          },
                        );
                      },
                    ),
                  ),

                  // Place types (only when places are shown)
                  if (_showPlaces) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: kMapCategories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, i) {
                          final cat = kMapCategories[i];
                          final emoji = cat == 'All'
                              ? '📍'
                              : kCategoryEmoji[cat] ?? '📍';
                          return _MapChip(
                            emoji: emoji,
                            label: cat == 'All'
                                ? 'All places'
                                : cat[0].toUpperCase() + cat.substring(1),
                            selected: _selectedCategory == cat,
                            small: true,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedCategory = cat);
                            },
                          );
                        },
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // Layer toggles, under the filters (never on top of them)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Column(
                        children: [
                          _SnapToggle(
                            icon: '👤',
                            label: 'People',
                            active: _showPeople,
                            count: _nearbyUsers.length,
                            onTap: () =>
                                setState(() => _showPeople = !_showPeople),
                          ),
                          const SizedBox(height: 8),
                          _SnapToggle(
                            icon: '📍',
                            label: 'Places',
                            active: _showPlaces,
                            count: filtered.length,
                            onTap: () =>
                                setState(() => _showPlaces = !_showPlaces),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom stats ─────────────────────────────────────────────
          Positioned(
            bottom: 24,
            left: 16,
            right: 76,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatPill(
                  icon: '🙌',
                  value: '$openPlans',
                  label: openPlans == 1 ? 'plan' : 'plans',
                  highlight: openPlans > 0,
                ),
                if (_nearbyUsers.isNotEmpty)
                  _StatPill(
                    icon: '👥',
                    value: '${_nearbyUsers.length}',
                    label: 'nearby',
                  ),
                if (filtered.isNotEmpty)
                  _StatPill(
                    icon: '📍',
                    value: '${filtered.length}',
                    label: 'places',
                  ),
              ],
            ),
          ),

          // ── Locate me ─────────────────────────────────────────────────
          Positioned(
            bottom: 24,
            right: 16,
            child: GestureDetector(
              onTap: _loadLocation,
              child: Container(
                width: 48,
                height: 48,
                decoration: _floatingDecoration(shape: BoxShape.circle),
                child: const Icon(
                  Icons.my_location_rounded,
                  color: VennColors.sky,
                  size: 22,
                ),
              ),
            ),
          ),

          // ── Look around (AR) ──────────────────────────────────────────
          Positioned(
            bottom: 84,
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
                width: 48,
                height: 48,
                decoration: _floatingDecoration(
                  shape: BoxShape.circle,
                  color: VennColors.orange,
                ),
                child: const Icon(
                  Icons.view_in_ar_rounded,
                  color: VennColors.onAccent,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// White floating card style used by everything that sits on the map.
  BoxDecoration _floatingDecoration({
    Color color = VennColors.surface,
    double radius = 16,
    BoxShape shape = BoxShape.rectangle,
  }) {
    return BoxDecoration(
      color: color,
      shape: shape,
      borderRadius:
          shape == BoxShape.circle ? null : BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: VennColors.ink.withOpacity(0.12),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }
}

// ── Person on the map (avatar bubble) ────────────────────────────────────────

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
            color: VennColors.surface,
            border: Border.all(color: VennColors.orange, width: 3),
            boxShadow: [
              BoxShadow(
                color: VennColors.ink.withOpacity(0.2),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipOval(
            child: VennAvatar(name: name, photoUrl: photoUrl, size: 52),
          ),
        ),
        CustomPaint(
          size: const Size(12, 7),
          painter: _TrianglePainter(color: VennColors.orange),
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

// ── Layer toggle (People / Places) ───────────────────────────────────────────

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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 64,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: active ? VennColors.surface : VennColors.surfaceUp,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? VennColors.orange : VennColors.border,
            width: active ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: VennColors.ink.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: active ? 1 : 0.45,
              child: Text(icon, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: VennType.body(
                size: 10.5,
                weight: FontWeight.w700,
                color: active ? VennColors.ink : VennColors.textMuted,
              ),
            ),
            if (count > 0)
              Text(
                '$count',
                style: VennType.body(
                  size: 10.5,
                  weight: FontWeight.w800,
                  color: active ? VennColors.orange : VennColors.textDim,
                ),
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: highlight ? VennColors.orange : VennColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: VennColors.ink.withOpacity(0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
          Text(
            '$value $label',
            style: VennType.body(
              size: 13,
              weight: FontWeight.w700,
              color: highlight ? VennColors.onAccent : VennColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Filter chip on the map ────────────────────────────────────────────────────

class _MapChip extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final bool small;
  final VoidCallback onTap;

  const _MapChip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.symmetric(horizontal: small ? 11 : 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (small ? VennColors.ink : VennColors.orange)
              : VennColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? (small ? VennColors.ink : VennColors.orange)
                : VennColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: VennColors.ink.withOpacity(selected ? 0.16 : 0.07),
              blurRadius: selected ? 8 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          '$emoji  $label',
          style: VennType.body(
            size: small ? 12 : 13,
            weight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected
                ? (small ? VennColors.cream : VennColors.onAccent)
                : VennColors.ink,
          ),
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
                  style: TextStyle(
                    color: highlighted ? VennColors.ink : VennColors.onAccent,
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
