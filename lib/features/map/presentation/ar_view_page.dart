import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../groups/presentation/group_chat_page.dart';

/// "Look around" — point the phone, see live intent pins floating where
/// they actually are in the real world.
///
/// Implementation: not ARKit/ARCore. We do compass-projection AR:
///   - camera feed as background
///   - flutter_compass for phone heading (true bearing)
///   - geolocator.bearingBetween(me, target) for each intent's compass bearing
///   - difference (target_bearing − heading) maps to horizontal screen-x
///     across a ~60° field of view
///
/// Limitations: ignores phone tilt and elevation. Pins clamp to screen edges
/// with a directional arrow when off-axis, so users always see *which way*
/// to turn. Good enough to feel magical without the heavy AR stack.
class ARViewPage extends StatefulWidget {
  const ARViewPage({super.key});

  @override
  State<ARViewPage> createState() => _ARViewPageState();
}

class _ARViewPageState extends State<ARViewPage>
    with WidgetsBindingObserver {
  CameraController? _camera;
  bool _cameraReady = false;

  StreamSubscription<Position>? _positionSub;
  StreamSubscription<CompassEvent>? _compassSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _groupsSub;

  Position? _myPos;
  double? _heading;
  List<_ARTarget> _targets = const [];
  String? _highlightCategoryId;

  // Horizontal field of view for the projection. Most phone main cameras
  // are ~60–70° H-FoV; 60 is a safe default.
  static const double _hFovDeg = 60.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
    _watchSignals();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _compassSub?.cancel();
    _groupsSub?.cancel();
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cam = _camera;
    if (cam == null || !cam.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      cam.dispose();
      _camera = null;
      if (mounted) setState(() => _cameraReady = false);
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      // Prefer the back camera
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _cameraReady = true;
      });
    } catch (e) {
      // No camera or permission denied — page still works as a "no AR"
      // fallback that just shows the floating pins on a dark background.
      if (mounted) setState(() => _cameraReady = false);
    }
  }

  void _watchSignals() {
    // Position
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((pos) {
      if (!mounted) return;
      setState(() => _myPos = pos);
      _refreshTargets();
    });

    // Compass heading
    final compass = FlutterCompass.events;
    if (compass != null) {
      _compassSub = compass.listen((event) {
        if (!mounted) return;
        final h = event.heading;
        if (h == null) return;
        if (_heading != null && (h - _heading!).abs() < 1) return;
        setState(() => _heading = h);
      });
    }

    // Active intent groups
    _groupsSub = FirebaseFirestore.instance
        .collection('groups')
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .limit(80)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      _refreshTargets(rawDocs: snap.docs);
    });
  }

  /// Cached doc list so position updates can re-rank without a new query.
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _lastDocs = const [];

  void _refreshTargets({
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? rawDocs,
  }) {
    if (rawDocs != null) _lastDocs = rawDocs;
    final pos = _myPos;
    if (pos == null) return;

    final targets = <_ARTarget>[];
    for (final doc in _lastDocs) {
      final data = doc.data();
      final categoryId = (data['categoryId'] as String?) ?? '';
      if (categoryId.isEmpty) continue;
      final lat = (data['lat'] as num?)?.toDouble();
      final lng = (data['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;
      final dist = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        lat,
        lng,
      );
      // Only show within 2km — beyond that, AR is meaningless
      if (dist > 2000) continue;
      final bearing = Geolocator.bearingBetween(
        pos.latitude,
        pos.longitude,
        lat,
        lng,
      );
      targets.add(_ARTarget(
        groupId: doc.id,
        name: (data['name'] ?? 'Group').toString(),
        intent: (data['intent'] as String?) ?? '',
        categoryId: categoryId,
        distanceMeters: dist,
        bearingDegrees: bearing,
        memberCount: (data['memberIds'] as List?)?.length ?? 0,
      ));
    }
    targets.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    if (mounted) setState(() => _targets = targets.take(10).toList());
  }

  /// Maps a target's bearing to a horizontal screen position. Returns
  /// null if it's too far off-axis (handled separately as edge arrows).
  double? _projectX({
    required double targetBearing,
    required double heading,
    required double width,
  }) {
    var diff = targetBearing - heading;
    // Wrap to (-180, 180]
    while (diff > 180) {
      diff -= 360;
    }
    while (diff <= -180) {
      diff += 360;
    }
    final halfFov = _hFovDeg / 2;
    if (diff < -halfFov || diff > halfFov) return null;
    // map [-halfFov, halfFov] → [0, width]
    final t = (diff + halfFov) / _hFovDeg;
    return t * width;
  }

  /// For off-axis pins: which side of the screen they live on (-1 left, +1 right).
  int _offAxisSide({
    required double targetBearing,
    required double heading,
  }) {
    var diff = targetBearing - heading;
    while (diff > 180) {
      diff -= 360;
    }
    while (diff <= -180) {
      diff += 360;
    }
    return diff < 0 ? -1 : 1;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera preview (or solid fallback)
          if (_cameraReady && _camera != null)
            Positioned.fill(child: CameraPreview(_camera!))
          else
            Container(
              color: Colors.black,
              child: const Center(
                child: Text(
                  'Camera not available',
                  style: TextStyle(color: VennColors.ink54),
                ),
              ),
            ),

          // Vignette so floating UI is always readable
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.45),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withOpacity(0.55),
                    ],
                    stops: const [0, 0.18, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),

          // Floating pins
          _buildPins(),

          // Header
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  _RoundIconButton(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: VennColors.green.withOpacity(0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🔭',
                            style: TextStyle(fontSize: 14)),
                        const SizedBox(width: 6),
                        Text(
                          'Look around',
                          style: GoogleFonts.bricolageGrotesque(
                            color: VennColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _RoundIconButton(
                    icon: _highlightCategoryId == null
                        ? Icons.filter_list
                        : Icons.filter_list_alt,
                    onTap: _showCategoryFilter,
                    accent:
                        _highlightCategoryId != null ? VennColors.gold : null,
                  ),
                ],
              ),
            ),
          ),

          // Bottom info / coaching
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: _buildBottomInfo(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPins() {
    final heading = _heading;
    if (heading == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Calibrating compass…\nMove the phone in a figure-8.',
            textAlign: TextAlign.center,
            style: TextStyle(color: VennColors.ink70, fontSize: 14, height: 1.5),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final centerY = h * 0.42; // a touch above true vertical-center
        final widgets = <Widget>[];

        // Edge arrows for off-axis pins (limit to closest 4)
        final offAxis = <_ARTarget>[];

        for (final t in _targets) {
          final x = _projectX(
            targetBearing: t.bearingDegrees,
            heading: heading,
            width: w,
          );

          // Skip filtered-out categories entirely (just dim to 0)
          final dimByFilter = _highlightCategoryId != null &&
              _highlightCategoryId != t.categoryId;

          if (x == null) {
            offAxis.add(t);
            continue;
          }

          final cat = intentCategoryById(t.categoryId);
          final emoji = cat?.emoji ?? '🎯';
          final highlighted =
              _highlightCategoryId == t.categoryId;
          final baseColor = highlighted
              ? VennColors.gold
              : VennColors.green;

          // Vertical offset: closer = lower on screen, farther = higher
          // Range: 0..h*0.4 around centerY
          final closenessT =
              (1.0 - (t.distanceMeters / 2000)).clamp(0.0, 1.0);
          final y = centerY + (closenessT * h * 0.18) - h * 0.06;

          // Scale by distance — closer = larger
          final scale = 0.85 + 0.6 * closenessT;

          widgets.add(
            Positioned(
              left: x - 36,
              top: y - 36,
              child: Opacity(
                opacity: dimByFilter ? 0.25 : 1.0,
                child: Transform.scale(
                  scale: scale,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => GroupChatPage(
                            groupId: t.groupId,
                            groupName: t.name,
                          ),
                        ),
                      );
                    },
                    child: _ARPin(
                      emoji: emoji,
                      baseColor: baseColor,
                      distanceMeters: t.distanceMeters,
                      memberCount: t.memberCount,
                      label: t.intent.isNotEmpty ? t.intent : t.name,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        // Edge arrows (max 4)
        for (var i = 0; i < offAxis.length && i < 4; i++) {
          final t = offAxis[i];
          final side = _offAxisSide(
            targetBearing: t.bearingDegrees,
            heading: heading,
          );
          final cat = intentCategoryById(t.categoryId);
          final dimByFilter = _highlightCategoryId != null &&
              _highlightCategoryId != t.categoryId;
          if (dimByFilter) continue;

          widgets.add(Positioned(
            left: side < 0 ? 8 : null,
            right: side > 0 ? 8 : null,
            top: centerY - 32 + (i * 60),
            child: _EdgeArrow(
              emoji: cat?.emoji ?? '🎯',
              isLeft: side < 0,
              distanceMeters: t.distanceMeters,
            ),
          ));
        }

        return Stack(children: widgets);
      },
    );
  }

  Widget _buildBottomInfo() {
    final pos = _myPos;
    final heading = _heading;
    final visibleCount = _targets.length;
    if (pos == null) {
      return _bottomCard('Waiting for GPS…');
    }
    if (heading == null) {
      return _bottomCard('Calibrating compass…');
    }
    if (visibleCount == 0) {
      return _bottomCard('No active intentions within 2 km');
    }
    return _bottomCard(
      '$visibleCount nearby · turn slowly, tap a pin to join',
    );
  }

  Widget _bottomCard(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VennColors.ink.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          const Icon(Icons.explore, color: VennColors.onAccent, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: VennColors.onAccent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCategoryFilter() async {
    HapticFeedback.selectionClick();
    final result = await showModalBottomSheet<String?>(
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Highlight category',
                style: GoogleFonts.bricolageGrotesque(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: VennColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(sheetCtx).pop(null),
                    child: _filterChip('✨', 'All',
                        selected: _highlightCategoryId == null),
                  ),
                  ...kIntentCategories.map((c) {
                    final selected = _highlightCategoryId == c.id;
                    return GestureDetector(
                      onTap: () => Navigator.of(sheetCtx).pop(
                        selected ? '' : c.id,
                      ),
                      child: _filterChip(c.emoji, c.label, selected: selected),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      // null sentinel = clear; '' = also clear (re-tap on same chip)
      _highlightCategoryId = (result == null || result.isEmpty) ? null : result;
    });
  }

  Widget _filterChip(String emoji, String label, {required bool selected}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? VennColors.gold.withOpacity(0.18) : VennColors.surfaceUp,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected ? VennColors.gold : VennColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: selected ? VennColors.gold : VennColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ARTarget {
  final String groupId;
  final String name;
  final String intent;
  final String categoryId;
  final double distanceMeters;
  final double bearingDegrees;
  final int memberCount;

  const _ARTarget({
    required this.groupId,
    required this.name,
    required this.intent,
    required this.categoryId,
    required this.distanceMeters,
    required this.bearingDegrees,
    required this.memberCount,
  });
}

class _ARPin extends StatelessWidget {
  final String emoji;
  final Color baseColor;
  final double distanceMeters;
  final int memberCount;
  final String label;

  const _ARPin({
    required this.emoji,
    required this.baseColor,
    required this.distanceMeters,
    required this.memberCount,
    required this.label,
  });

  String _distLabel() {
    if (distanceMeters < 1000) return '${distanceMeters.round()}m';
    return '${(distanceMeters / 1000).toStringAsFixed(1)}km';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Glow ring
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: baseColor.withOpacity(0.18),
              ),
            ),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withOpacity(0.55),
                border: Border.all(color: baseColor, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: baseColor.withOpacity(0.5),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                emoji,
                style: const TextStyle(fontSize: 22),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          constraints: const BoxConstraints(maxWidth: 160),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.65),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: VennColors.ink.withOpacity(0.18)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: VennColors.onAccent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${_distLabel()} · $memberCount',
                style: TextStyle(
                  color: baseColor,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EdgeArrow extends StatelessWidget {
  final String emoji;
  final bool isLeft;
  final double distanceMeters;

  const _EdgeArrow({
    required this.emoji,
    required this.isLeft,
    required this.distanceMeters,
  });

  String _distLabel() {
    if (distanceMeters < 1000) return '${distanceMeters.round()}m';
    return '${(distanceMeters / 1000).toStringAsFixed(1)}km';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VennColors.green.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLeft) ...[
            const Icon(Icons.arrow_left, color: VennColors.green, size: 18),
            const SizedBox(width: 2),
          ],
          Text(emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 4),
          Text(
            _distLabel(),
            style: const TextStyle(
              color: VennColors.onAccent,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (!isLeft) ...[
            const SizedBox(width: 2),
            const Icon(Icons.arrow_right, color: VennColors.green, size: 18),
          ],
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? accent;

  const _RoundIconButton({
    required this.icon,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.55),
          shape: BoxShape.circle,
          border: Border.all(
            color: accent ?? VennColors.ink.withOpacity(0.2),
            width: accent != null ? 1.5 : 1,
          ),
        ),
        child: Icon(icon, color: accent ?? VennColors.onAccent, size: 19),
      ),
    );
  }
}
