import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/ble_proximity_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/nearby_chemistry_service.dart';
import '../../../core/services/proximity_hot_cold_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../groups/presentation/groups_page.dart';
import '../../home/presentation/discover_page.dart';
import 'chemistry_chat_page.dart';
import 'nearby_card_stack.dart';

class NearbyNowPage extends StatefulWidget {
  const NearbyNowPage({super.key});

  @override
  State<NearbyNowPage> createState() => _NearbyNowPageState();
}

class _NearbyNowPageState extends State<NearbyNowPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _bleService = BleProximityService();
  final _chemService = NearbyChemistryService();
  final _locationService = LocationService();
  final _hotCold = ProximityHotColdService();
  final _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';

  // BLE-detected devices (very close, real proximity)
  List<VennDevice> _bleDevices = [];

  // GPS-derived nearby users (broader fallback, also feeds the radar)
  List<_RadarBlip> _gpsBlips = [];

  // Latest pool of nearby user docs from Firestore. We re-derive blip
  // distances/bearings against fresh GPS positions without re-querying.
  List<DocumentSnapshot<Map<String, dynamic>>> _nearbyDocs = const [];

  // Latest GPS position — refreshed live by the position stream.
  Position? _myPosition;

  StreamSubscription<List<DocumentSnapshot<Map<String, dynamic>>>>? _docsSub;
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<CompassEvent>? _compassSub;
  Timer? _myLocationTicker;

  // Phone heading in degrees (0 = north). null = no compass on this device.
  double? _heading;
  // Toggle to flip between "compass rotates radar" and "north up".
  bool _compassMode = true;

  // UIDs we have a confirmed mutual match with (live from Firestore)
  Set<String> _mutualUids = const {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _chatsSub;
  StreamSubscription<String>? _appearedSub;

  bool _scanning = false;
  bool _advertising = false;

  late AnimationController _pulseController;
  late Animation<double> _pulse;
  late AnimationController _sweepController;

  // Radar scope only — much tighter than the swipe stack / map.
  // BLE = real "in the room" (~30m). GPS = "right around you" (≤100m).
  // The 5km discovery radius lives in DiscoverPage / MapPage, not here.
  static const double _gpsRadarMeters = 100.0;
  static const double _gpsRadarRadiusKm = _gpsRadarMeters / 1000.0;
  static const double _bleRadarMeters = 30.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulse = Tween(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _startDetection();
    _startGpsStream();
    _watchMutualMatches();
    _startCompass();

    // First time a mutual partner appears on the radar this session,
    // fire a heart-burst celebration + heavy haptic.
    _appearedSub = _hotCold.appearedStream.listen((uid) {
      if (!mounted) return;
      final state = _hotCold.current;
      final name = state?.partnerUid == uid ? state!.partnerName : 'Someone';
      HapticFeedback.heavyImpact();
      _showAppearedOverlay(name);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chatsSub?.cancel();
    _appearedSub?.cancel();
    _docsSub?.cancel();
    _positionSub?.cancel();
    _compassSub?.cancel();
    _myLocationTicker?.cancel();
    _hotCold.dispose();
    _bleService.stopAll();
    _pulseController.dispose();
    _sweepController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _hotCold.resume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _hotCold.pause();
    }
  }

  void _startCompass() {
    final stream = FlutterCompass.events;
    if (stream == null) return; // No compass on this device.
    _compassSub = stream.listen((event) {
      if (!mounted) return;
      final h = event.heading;
      if (h == null) return;
      // Throttle: only repaint if heading changed >1°
      if (_heading != null && (h - _heading!).abs() < 1) return;
      setState(() => _heading = h);
    });
  }

  void _watchMutualMatches() {
    _chatsSub = _chemService.streamChemistryChats().listen((snap) {
      if (!mounted) return;
      final uids = <String>{};
      for (final doc in snap.docs) {
        final participants =
            List<String>.from(doc.data()['participants'] ?? []);
        for (final p in participants) {
          if (p != _myUid) uids.add(p);
        }
      }
      setState(() => _mutualUids = uids);
      _refreshHotCold();
    });
  }

  /// Push the latest blips + mutual set into the hot/cold service.
  /// Picks the closest unmuted mutual partner and starts pulsing.
  void _refreshHotCold() {
    final blips = _allBlips;
    final candidates = blips
        .map((b) => ProximityCandidate(
              uid: b.uid,
              name: b.name,
              distanceMeters: b.distanceMeters,
              isBleVerified: b.isBleVerified,
            ))
        .toList();
    _hotCold.update(candidates: candidates, mutualUids: _mutualUids);
  }

  Future<void> _startDetection() async {
    setState(() => _scanning = true);
    final advertised = await _bleService.startAdvertising();
    if (mounted) setState(() => _advertising = advertised);

    await _bleService.startScan(
      onUpdate: (devices) {
        if (!mounted) return;
        setState(() => _bleDevices = devices);
        _refreshHotCold();
      },
    );
  }

  Future<void> _startGpsStream() async {
    // Push our own location so we appear to others, then keep it fresh.
    await _locationService.updateMyLocation();
    final initial = await _locationService.getCurrentPosition();
    if (!mounted) return;
    _myPosition = initial;

    // No GPS = no GPS blips. The radar is intentionally precise:
    // we don't fake positions for users we can't actually locate.
    if (initial == null) return;

    // Re-push our own location every 30s so others see us move.
    _myLocationTicker = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _locationService.updateMyLocation(),
    );

    // Live GPS — every meaningful move (≥5m) re-derives distances/bearings.
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) {
      if (!mounted) return;
      _myPosition = pos;
      _rebuildGpsBlips();
    });

    // Doc stream — when nearby users change (added/moved/left), refresh pool.
    _docsSub = _locationService
        .streamNearbyUsers(radiusKm: _gpsRadarRadiusKm)
        .listen((docs) {
      if (!mounted) return;
      _nearbyDocs = docs;
      _rebuildGpsBlips();
    });
  }

  /// Recompute GPS blips from cached docs against the latest position.
  /// Called whenever either the doc set OR our position changes.
  void _rebuildGpsBlips() {
    final pos = _myPosition;
    if (pos == null) return;

    final blips = <_RadarBlip>[];
    for (final doc in _nearbyDocs) {
      final data = doc.data();
      if (data == null) continue;
      if ((data['isVisible'] as bool?) == false) continue;

      final lat = (data['lat'] as num?)?.toDouble();
      final lng = (data['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final distMeters = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        lat,
        lng,
      );
      if (distMeters > _gpsRadarMeters) continue;

      final bearing = Geolocator.bearingBetween(
        pos.latitude,
        pos.longitude,
        lat,
        lng,
      );

      blips.add(_RadarBlip(
        uid: doc.id,
        name: (data['name'] ?? 'Unknown').toString(),
        photoUrl: (data['photoUrl'] as String?) ?? '',
        age: (data['age'] as String?) ?? '',
        distanceMeters: distMeters,
        bearingDegrees: bearing,
        isBleVerified: false,
      ));
    }

    blips.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    setState(() => _gpsBlips = blips);
    _refreshHotCold();
  }

  /// Merge BLE + GPS sources. BLE wins on conflicts (real proximity beats GPS).
  List<_RadarBlip> get _allBlips {
    final byUid = <String, _RadarBlip>{};

    for (final blip in _gpsBlips) {
      byUid[blip.uid] = blip;
    }

    // BLE devices ride the closest ring with a verified flag.
    for (var i = 0; i < _bleDevices.length; i++) {
      final d = _bleDevices[i];
      // Spread BLE devices around the inner ring
      final bearing = (i * (360.0 / math.max(1, _bleDevices.length))) % 360;
      byUid[d.uid] = _RadarBlip(
        uid: d.uid,
        name: d.name,
        photoUrl: byUid[d.uid]?.photoUrl ?? '',
        age: byUid[d.uid]?.age ?? '',
        distanceMeters: 10, // BLE = inside the very close ring
        bearingDegrees: bearing,
        isBleVerified: true,
      );
    }

    final list = byUid.values.toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    // Cap displayed blips to keep the radar readable
    return list.take(12).toList();
  }

  /// Build VennDevices for the card stack from radar blips (BLE first, then GPS).
  List<VennDevice> get _stackDevices {
    final blips = _allBlips;
    return blips.map((b) {
      String label;
      if (b.isBleVerified) {
        label = '📡 In the room';
      } else if (b.distanceMeters < 30) {
        label = '🟢 Within 30m';
      } else {
        label = '🔵 ${b.distanceMeters.round()}m away';
      }
      return VennDevice(
        uid: b.uid,
        name: b.name,
        endpointId: b.uid,
        proximityLabel: label,
        isVeryClose: b.isBleVerified || b.distanceMeters < 30,
      );
    }).toList();
  }

  // ── Dev tools ───────────────────────────────────────────────────────────────

  void _showDevSheet() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: VennColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Dev tools',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Long-pressed Live → these are seed/clear utilities for testing.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 18),
              _DevButton(
                icon: Icons.location_on_outlined,
                label: 'Seed 30 Dortmund profiles',
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _runSeedDortmund();
                },
              ),
              const SizedBox(height: 10),
              _DevButton(
                icon: Icons.flag_outlined,
                label: 'Seed Dortmund intentions (groups)',
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _runSeedIntentions();
                },
              ),
              const SizedBox(height: 10),
              _DevButton(
                icon: Icons.delete_outline,
                label: 'Clear all seeded data',
                isDanger: true,
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _runClearSeeded();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _runSeedDortmund() async {
    _showDevSnack('Seeding 30 profiles in Dortmund...');
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('seedDortmundProfiles')
          .call();
      final count = result.data['count'] ?? 0;
      _showDevSnack('Seeded $count profiles around Dortmund Hbf');
    } on FirebaseFunctionsException catch (e) {
      _showDevSnack('Seed failed: ${e.code} ${e.message ?? ''}');
    } catch (e) {
      _showDevSnack('Seed failed: $e');
    }
  }

  Future<void> _runSeedIntentions() async {
    _showDevSnack('Seeding example intentions in Dortmund...');
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('seedDortmundIntentions')
          .call();
      final count = result.data['count'] ?? 0;
      _showDevSnack('Seeded $count example intentions');
    } on FirebaseFunctionsException catch (e) {
      _showDevSnack('Seed failed: ${e.code} ${e.message ?? ''}');
    } catch (e) {
      _showDevSnack('Seed failed: $e');
    }
  }

  Future<void> _runClearSeeded() async {
    _showDevSnack('Clearing seeded data...');
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('clearSeededProfiles')
          .call();
      final p = result.data['deletedProfiles'] ?? 0;
      final g = result.data['deletedGroups'] ?? 0;
      _showDevSnack('Deleted $p profiles + $g groups');
    } on FirebaseFunctionsException catch (e) {
      _showDevSnack('Clear failed: ${e.code} ${e.message ?? ''}');
    } catch (e) {
      _showDevSnack('Clear failed: $e');
    }
  }

  void _showDevSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: VennColors.surfaceUp,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  void _showAppearedOverlay(String name) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _MatchAppearedOverlay(
        name: name,
        onDone: () {
          entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }

  void _showMutedSheet(Set<String> mutedUids) {
    showModalBottomSheet(
      context: context,
      backgroundColor: VennColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Muted partners',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Vibration is off for these matches.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              for (final uid in mutedUids)
                _MutedRow(
                  uid: uid,
                  onUnmute: () {
                    _hotCold.unmute(uid);
                    if (mounted) setState(() {});
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCardStack({String? focusUid}) {
    final devices = _stackDevices;
    if (devices.isEmpty) return;
    final initialIndex = focusUid == null
        ? 0
        : devices.indexWhere((d) => d.uid == focusUid).clamp(0, devices.length - 1);

    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.6,
        maxChildSize: 0.96,
        expand: false,
        builder: (_, scrollController) => Container(
          decoration: const BoxDecoration(
            color: VennColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: VennColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: NearbyCardStack(
                  devices: devices,
                  chemService: _chemService,
                  myUid: _myUid,
                  initialIndex: initialIndex,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final blips = _allBlips;
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Background glow
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) => Positioned(
              top: -80,
              left: -80,
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      VennColors.green.withOpacity(0.08 * _pulse.value),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Venn Nearby',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 36,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            blips.isEmpty
                                ? 'No one within 100m yet'
                                : '${blips.length} ${blips.length == 1 ? "person" : "people"} within 100m',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),

                      // Discover button
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DiscoverPage(),
                          ),
                        ),
                        child: Container(
                          width: 36,
                          height: 36,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: VennColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: VennColors.border),
                          ),
                          child: const Icon(
                            Icons.explore_rounded,
                            color: AppTheme.textMuted,
                            size: 18,
                          ),
                        ),
                      ),

                      // Groups button
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const GroupsPage(),
                          ),
                        ),
                        child: Container(
                          width: 36,
                          height: 36,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: VennColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: VennColors.border),
                          ),
                          child: const Icon(
                            Icons.group_rounded,
                            color: AppTheme.textMuted,
                            size: 18,
                          ),
                        ),
                      ),

                      // Live indicator (long-press → dev tools)
                      GestureDetector(
                        onLongPress: _showDevSheet,
                        child: AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, __) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: VennColors.green
                                  .withOpacity(0.1 * _pulse.value),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: VennColors.green.withOpacity(0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: VennColors.green,
                                    boxShadow: [
                                      BoxShadow(
                                        color: VennColors.green
                                            .withOpacity(_pulse.value),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Text(
                                  'Live',
                                  style: TextStyle(
                                    color: VennColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Hot/cold banner — shown whenever a mutual match is in range
                StreamBuilder<HotColdState?>(
                  stream: _hotCold.stateStream,
                  initialData: _hotCold.current,
                  builder: (context, snap) {
                    final state = snap.data;
                    if (state == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: _HotColdBanner(
                        state: state,
                        soundOn: _hotCold.soundOn,
                        onMute: () {
                          _hotCold.mute(state.partnerUid);
                          if (mounted) setState(() {});
                        },
                        onToggleSound: () async {
                          await _hotCold.setSoundOn(!_hotCold.soundOn);
                          if (mounted) setState(() {});
                        },
                        onTap: () => _openCardStack(focusUid: state.partnerUid),
                      ),
                    );
                  },
                ),

                // Muted partners pill (only when there are any muted)
                StreamBuilder<Set<String>>(
                  stream: _hotCold.mutesStream,
                  initialData: _hotCold.mutedUids,
                  builder: (context, snap) {
                    final muted = snap.data ?? const <String>{};
                    if (muted.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: GestureDetector(
                        onTap: () => _showMutedSheet(muted),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: VennColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: VennColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.notifications_off_outlined,
                                color: AppTheme.textMuted,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${muted.length} muted — tap to manage',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Live radar with profile faces
                Expanded(
                  child: _LiveRadar(
                    blips: blips,
                    pulse: _pulse,
                    sweep: _sweepController,
                    scanning: _scanning,
                    advertising: _advertising,
                    radiusMeters: _gpsRadarMeters,
                    bleRadiusMeters: _bleRadarMeters,
                    mutualUids: _mutualUids,
                    headingDegrees: _compassMode ? _heading : null,
                    onTapBlip: (uid) => _openCardStack(focusUid: uid),
                    onExpandAll: blips.isEmpty ? null : () => _openCardStack(),
                    onToggleCompass: _heading == null
                        ? null
                        : () =>
                            setState(() => _compassMode = !_compassMode),
                    compassMode: _compassMode,
                  ),
                ),

                // Chemistry chats strip
                _ChemistryChatStrip(chemService: _chemService),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Hot/cold banner ──────────────────────────────────────────────────────────

class _HotColdBanner extends StatelessWidget {
  final HotColdState state;
  final bool soundOn;
  final VoidCallback onMute;
  final VoidCallback onToggleSound;
  final VoidCallback onTap;

  const _HotColdBanner({
    required this.state,
    required this.soundOn,
    required this.onMute,
    required this.onToggleSound,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color glow;
    switch (state.level) {
      case HotColdLevel.cool:
        glow = VennColors.teal;
        break;
      case HotColdLevel.warm:
        glow = VennColors.lime;
        break;
      case HotColdLevel.hot:
        glow = const Color(0xFFD9905C);
        break;
      case HotColdLevel.burning:
        glow = const Color(0xFFE5677A);
        break;
    }

    final distLabel = state.isBleVerified
        ? 'right next to you'
        : '${state.distanceMeters.round()}m away';

    final showTrend = state.trend != ProximityTrend.unknown;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: glow.withOpacity(0.5), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: glow.withOpacity(0.25),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Text(state.level.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${state.level.label} — ${state.partnerName}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Mutual match $distLabel',
                          style: TextStyle(
                            color: glow,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showTrend) ...[
                        const SizedBox(width: 6),
                        _TrendChip(trend: state.trend, color: glow),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: soundOn ? 'Sound on' : 'Sound off',
              onPressed: onToggleSound,
              icon: Icon(
                soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                color: soundOn ? glow : AppTheme.textMuted,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
            IconButton(
              tooltip: 'Mute vibration',
              onPressed: onMute,
              icon: const Icon(
                Icons.vibration,
                color: AppTheme.textMuted,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendChip extends StatelessWidget {
  final ProximityTrend trend;
  final Color color;

  const _TrendChip({required this.trend, required this.color});

  @override
  Widget build(BuildContext context) {
    if (trend == ProximityTrend.unknown) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        '${trend.arrow} ${trend.label}',
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MutedRow extends StatelessWidget {
  final String uid;
  final VoidCallback onUnmute;

  const _MutedRow({required this.uid, required this.onUnmute});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snap) {
        final data = snap.data?.data();
        final name = (data?['name'] as String?) ?? 'Unknown';
        final photoUrl = (data?['photoUrl'] as String?) ?? '';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              VennAvatar(
                name: name,
                photoUrl: photoUrl.isEmpty ? null : photoUrl,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onUnmute,
                child: const Text(
                  'Unmute',
                  style: TextStyle(color: VennColors.green),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Radar blip data ──────────────────────────────────────────────────────────

class _RadarBlip {
  final String uid;
  final String name;
  final String photoUrl;
  final String age;
  final double distanceMeters;
  final double bearingDegrees;
  final bool isBleVerified;

  const _RadarBlip({
    required this.uid,
    required this.name,
    required this.photoUrl,
    required this.age,
    required this.distanceMeters,
    required this.bearingDegrees,
    required this.isBleVerified,
  });
}

// ── Live radar with face avatars ─────────────────────────────────────────────

class _LiveRadar extends StatelessWidget {
  final List<_RadarBlip> blips;
  final Animation<double> pulse;
  final AnimationController sweep;
  final bool scanning;
  final bool advertising;
  final double radiusMeters;
  final double bleRadiusMeters;
  final Set<String> mutualUids;
  final double? headingDegrees;
  final bool compassMode;
  final ValueChanged<String> onTapBlip;
  final VoidCallback? onExpandAll;
  final VoidCallback? onToggleCompass;

  const _LiveRadar({
    required this.blips,
    required this.pulse,
    required this.sweep,
    required this.scanning,
    required this.advertising,
    required this.radiusMeters,
    required this.bleRadiusMeters,
    required this.mutualUids,
    required this.headingDegrees,
    required this.compassMode,
    required this.onTapBlip,
    required this.onExpandAll,
    required this.onToggleCompass,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Make the radar a square that fits the available area
        final size = math.min(constraints.maxWidth, constraints.maxHeight) - 16;
        final radarSize = size.clamp(260.0, 380.0);

        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: radarSize,
                height: radarSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // The whole dial (rings + crosshairs + sweep + blips +
                    // N marker) rotates with the phone heading. The center
                    // "you" dot and the compass toggle stay stationary.
                    Transform.rotate(
                      angle: _dialRotation(),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Concentric rings
                          ..._buildRings(radarSize),

                          // Cross hairs
                          CustomPaint(
                            size: Size.square(radarSize),
                            painter: _CrossHairPainter(),
                          ),

                          // Sweeping radar beam
                          AnimatedBuilder(
                            animation: sweep,
                            builder: (_, __) => CustomPaint(
                              size: Size.square(radarSize),
                              painter: _SweepPainter(
                                angle: sweep.value * 2 * math.pi,
                              ),
                            ),
                          ),

                          // North marker (rotates with the dial → always points
                          // toward true north in the world)
                          Positioned(
                            top: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: VennColors.surface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: VennColors.green.withOpacity(0.4),
                                ),
                              ),
                              child: const Text(
                                'N',
                                style: TextStyle(
                                  color: VennColors.green,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),

                          // Blips (profile faces). Each face is counter-rotated
                          // back to upright by _RadarFace using the same dial
                          // rotation, so portraits are always readable.
                          ..._buildBlips(radarSize),
                        ],
                      ),
                    ),

                    // Center dot (you) — stays put no matter the heading
                    AnimatedBuilder(
                      animation: pulse,
                      builder: (_, __) => Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: VennColors.green,
                          boxShadow: [
                            BoxShadow(
                              color: VennColors.green
                                  .withOpacity(0.5 * pulse.value),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                          border: Border.all(
                            color: Colors.white.withOpacity(0.6),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),

                    // Compass toggle (top-right corner). Hidden if no compass.
                    if (onToggleCompass != null)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: onToggleCompass,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: VennColors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: compassMode
                                    ? VennColors.green.withOpacity(0.5)
                                    : VennColors.border,
                              ),
                            ),
                            child: Icon(
                              compassMode
                                  ? Icons.explore_rounded
                                  : Icons.explore_off_rounded,
                              color: compassMode
                                  ? VennColors.green
                                  : AppTheme.textMuted,
                              size: 16,
                            ),
                          ),
                        ),
                      ),

                    // Empty state hint
                    if (blips.isEmpty)
                      Positioned(
                        bottom: 4,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            scanning
                                ? 'Scanning a ${radiusMeters.toStringAsFixed(0)}m radius...'
                                : 'Waiting to start scan',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Distance legend
              if (blips.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      _LegendDot(color: VennColors.green, label: '📡 ≤30m'),
                      _LegendDot(color: VennColors.teal, label: '≤60m'),
                      _LegendDot(color: VennColors.lime, label: '≤100m'),
                    ],
                  ),
                ),

              if (blips.isNotEmpty && onExpandAll != null) ...[
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: onExpandAll,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [VennColors.greenDeep, VennColors.green],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: VennColors.green.withOpacity(0.3),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.style_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'Browse cards',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              if (!advertising && scanning && blips.isEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.orange.withOpacity(0.3),
                    ),
                  ),
                  child: const Text(
                    '⚠️ Bluetooth limited — using GPS only',
                    style: TextStyle(color: Colors.orange, fontSize: 11),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// Radians to rotate the dial. Compass mode → -heading so faces appear
  /// in their real-world bearing relative to where you're pointing.
  double _dialRotation() {
    final h = headingDegrees;
    if (!compassMode || h == null) return 0;
    return -h * math.pi / 180;
  }

  List<Widget> _buildRings(double radarSize) {
    return [
      for (final fraction in [1.0, 0.66, 0.33])
        AnimatedBuilder(
          animation: pulse,
          builder: (_, __) => Container(
            width: radarSize * fraction,
            height: radarSize * fraction,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: VennColors.green.withOpacity(0.10 + 0.06 * pulse.value),
                width: 1.2,
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _buildBlips(double radarSize) {
    if (blips.isEmpty) return const [];

    final center = radarSize / 2;
    // Reserve a bit of room at the edge so faces don't clip
    final maxRadius = center - 28;
    // Linear scale across the 0..radiusMeters range — at this scale (≤100m)
    // every meter matters, so we don't need the sqrt compression we used for km.
    final maxDist = math.max(20.0, radiusMeters);

    final widgets = <Widget>[];
    for (var i = 0; i < blips.length; i++) {
      final blip = blips[i];
      final clampedDist = blip.distanceMeters.clamp(0, maxDist).toDouble();
      final normalized = clampedDist / maxDist;
      final r = (normalized * maxRadius).clamp(24.0, maxRadius);

      // Convert bearing (0=N, clockwise) to math angle (0=E, ccw)
      final bearingRad = blip.bearingDegrees * math.pi / 180;
      final mathAngle = (math.pi / 2) - bearingRad;
      final dx = r * math.cos(mathAngle);
      final dy = -r * math.sin(mathAngle); // y grows downward

      final isMutual = mutualUids.contains(blip.uid);

      // Mutual matches get a hot-pink "you matched" ring regardless of distance
      // band — they're the only blips you really care about visually.
      final Color ringColor;
      if (isMutual) {
        ringColor = const Color(0xFFE5677A);
      } else if (blip.isBleVerified || blip.distanceMeters <= bleRadiusMeters) {
        ringColor = VennColors.green;
      } else if (blip.distanceMeters <= 60) {
        ringColor = VennColors.teal;
      } else {
        ringColor = VennColors.lime;
      }

      widgets.add(
        Positioned(
          left: center + dx - 22,
          top: center + dy - 22,
          child: _RadarFace(
            blip: blip,
            ringColor: ringColor,
            sweep: sweep,
            isMutual: isMutual,
            // Counter-rotate so the face stays upright while the dial spins
            dialRotation: _dialRotation(),
            // Stagger entry by index so faces appear in waves
            indexFraction: blips.isEmpty ? 0 : i / blips.length,
            onTap: () => onTapBlip(blip.uid),
          ),
        ),
      );
    }
    return widgets;
  }
}

class _DevButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDanger;
  final VoidCallback onTap;

  const _DevButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? VennColors.danger : VennColors.green;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: VennColors.surfaceUp,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(color: color.withOpacity(0.5), blurRadius: 6),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ── A single radar face avatar ───────────────────────────────────────────────

class _RadarFace extends StatelessWidget {
  final _RadarBlip blip;
  final Color ringColor;
  final AnimationController sweep;
  final bool isMutual;
  final double dialRotation;
  final double indexFraction;
  final VoidCallback onTap;

  const _RadarFace({
    required this.blip,
    required this.ringColor,
    required this.sweep,
    required this.isMutual,
    required this.dialRotation,
    required this.indexFraction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: sweep,
      builder: (_, __) {
        // Distance from sweep angle controls a temporary glow / pop
        final sweepFrac = sweep.value;
        // Convert blip bearing (0 N) to fraction matching sweep (0 = top, increasing clockwise)
        final blipFrac = (blip.bearingDegrees / 360) % 1.0;
        var diff = (sweepFrac - blipFrac).abs();
        if (diff > 0.5) diff = 1.0 - diff;
        // 0..1 where 1 = sweep is right on this blip
        final highlight = (1.0 - (diff * 8).clamp(0.0, 1.0));

        // Subtle floating drift — different per blip
        final driftPhase =
            (sweepFrac * 2 * math.pi) + (indexFraction * math.pi * 2);
        final dx = math.sin(driftPhase) * 1.8;
        final dy = math.cos(driftPhase * 0.7) * 1.8;

        // Mutual-match boost: thicker ring, stronger glow, subtle pulse
        final mutualBoost = isMutual ? (0.5 + 0.5 * highlight) : 0.0;
        final borderWidth = (isMutual ? 2.4 : (blip.isBleVerified ? 2.0 : 1.4));

        return Transform.translate(
          offset: Offset(dx, dy),
          // Counter-rotate so portraits stay upright while the dial rotates.
          child: Transform.rotate(
            angle: -dialRotation,
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ringColor.withOpacity(0.5 + 0.5 * highlight),
                      width: borderWidth,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: ringColor.withOpacity(
                          0.25 + 0.55 * highlight + 0.2 * mutualBoost,
                        ),
                        blurRadius: 8 + 14 * highlight + 8 * mutualBoost,
                        spreadRadius:
                            0.5 + 1.5 * highlight + 1.0 * mutualBoost,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: VennAvatar(
                      name: blip.name,
                      photoUrl:
                          blip.photoUrl.isEmpty ? null : blip.photoUrl,
                      size: 40,
                    ),
                  ),
                ),
                  if (isMutual)
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5677A),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: VennColors.background,
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.favorite,
                          color: Colors.white,
                          size: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Painters ─────────────────────────────────────────────────────────────────

class _CrossHairPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = VennColors.green.withOpacity(0.06)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      paint,
    );
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SweepPainter extends CustomPainter {
  final double angle;

  _SweepPainter({required this.angle});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    final rect = Rect.fromCircle(center: center, radius: radius);

    // 60° wedge trailing the leading edge
    const sweepRad = math.pi / 3;
    // 0° in our system points up (north). Rotate -pi/2 so angle 0 aligns with top.
    final start = angle - math.pi / 2 - sweepRad;

    final paint = Paint()
      ..shader = SweepGradient(
        startAngle: start,
        endAngle: start + sweepRad,
        colors: [
          VennColors.green.withOpacity(0.0),
          VennColors.green.withOpacity(0.28),
        ],
      ).createShader(rect)
      ..style = PaintingStyle.fill;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: radius),
      start,
      sweepRad,
      true,
      paint,
    );
    canvas.restore();

    // Bright leading line
    final leadingPaint = Paint()
      ..color = VennColors.green.withOpacity(0.55)
      ..strokeWidth = 1.2;
    final leadingAngle = angle - math.pi / 2;
    canvas.drawLine(
      center,
      center + Offset(math.cos(leadingAngle), math.sin(leadingAngle)) * radius,
      leadingPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SweepPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

// ── Chemistry chat strip ──────────────────────────────────────────────────────

// ── Match-appeared celebration ───────────────────────────────────────────────

class _MatchAppearedOverlay extends StatefulWidget {
  final String name;
  final VoidCallback onDone;

  const _MatchAppearedOverlay({required this.name, required this.onDone});

  @override
  State<_MatchAppearedOverlay> createState() => _MatchAppearedOverlayState();
}

class _MatchAppearedOverlayState extends State<_MatchAppearedOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            final t = _ctrl.value; // 0..1
            // The label fades in then out
            final labelOpacity = t < 0.2
                ? t / 0.2
                : (t > 0.8 ? (1 - t) / 0.2 : 1.0);

            return Stack(
              children: [
                // 8 hearts radiating from center
                for (var i = 0; i < 8; i++)
                  _radiatingHeart(media.size, i, t),

                // Center label
                Center(
                  child: Opacity(
                    opacity: labelOpacity.clamp(0.0, 1.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: VennColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFE5677A).withOpacity(0.6),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFFE5677A).withOpacity(0.35),
                            blurRadius: 24,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('💖',
                              style: TextStyle(fontSize: 36)),
                          const SizedBox(height: 6),
                          Text(
                            '${widget.name} is on your radar',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _radiatingHeart(Size screen, int index, double t) {
    final angle = (index / 8) * 2 * math.pi;
    final reach = 180.0;
    final dx = math.cos(angle) * reach * t;
    final dy = math.sin(angle) * reach * t;
    final fade = (1 - t).clamp(0.0, 1.0);
    return Positioned(
      left: screen.width / 2 + dx - 14,
      top: screen.height / 2 + dy - 14,
      child: Opacity(
        opacity: fade,
        child: Transform.scale(
          scale: 0.5 + 0.7 * t,
          child: const Text('💗', style: TextStyle(fontSize: 28)),
        ),
      ),
    );
  }
}

class _ChemistryChatStrip extends StatelessWidget {
  final NearbyChemistryService chemService;

  const _ChemistryChatStrip({required this.chemService});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: chemService.streamChemistryChats(),
      builder: (context, snap) {
        final chats = snap.data?.docs ?? [];
        if (chats.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 10),
              child: Text(
                'NEARBY CONNECTIONS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMuted,
                  letterSpacing: 1,
                ),
              ),
            ),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: chats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final data = chats[index].data();
                  final chatId = chats[index].id;
                  final participants =
                      List<String>.from(data['participants'] ?? []);
                  final myUid =
                      FirebaseAuth.instance.currentUser?.uid ?? '';
                  final otherId = participants.firstWhere(
                    (id) => id != myUid,
                    orElse: () => '',
                  );

                  return GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChemistryChatPage(
                          chatId: chatId,
                          otherUid: otherId,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                VennColors.greenDeep,
                                VennColors.green,
                              ],
                            ),
                          ),
                          child: VennAvatar(name: otherId, size: 48),
                        ),
                        const SizedBox(height: 4),
                        const Text('✨',
                            style: TextStyle(fontSize: 10)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
