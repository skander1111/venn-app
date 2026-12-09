import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/venn_particle_bg.dart';
import '../../nearby/presentation/ble_scan_page.dart';
import '../../groups/presentation/groups_page.dart';
import 'discover_page.dart';

class MoodHubPage extends StatefulWidget {
  const MoodHubPage({super.key});

  @override
  State<MoodHubPage> createState() => _MoodHubPageState();
}

class _MoodHubPageState extends State<MoodHubPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulse;

  int _nearbyCount = 0;
  int _liveGroupsCount = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulse = Tween(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _watchCounts();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _watchCounts() {
    FirebaseFirestore.instance
        .collection('locations')
        .snapshots()
        .listen((snap) {
      final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (mounted) {
        setState(() {
          _nearbyCount = snap.docs.where((d) => d.id != myUid).length;
        });
      }
    });

    FirebaseFirestore.instance
        .collection('groups')
        .where('isLive', isEqualTo: true)
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .snapshots()
        .listen((snap) {
      if (mounted) setState(() => _liveGroupsCount = snap.docs.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // ── Animated radar background ──────────────────────────────────
          const Positioned.fill(
            child: VennParticleBg(style: VennBgStyle.radar),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ─────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mood',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 42,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: -1,
                            ),
                          ),
                          const Text(
                            'Discover who\'s around you',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      if (_nearbyCount > 0)
                        AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, __) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: VennColors.green.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: VennColors.green.withOpacity(
                                    0.3 + 0.2 * _pulse.value),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: VennColors.green
                                        .withOpacity(_pulse.value),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '$_nearbyCount nearby',
                                  style: const TextStyle(
                                    color: VennColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Main BLE Radar card ─────────────────────────────────
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const BleScanPage()),
                        );
                      },
                      child: AnimatedBuilder(
                        animation: _pulse,
                        builder: (_, __) => Container(
                          decoration: BoxDecoration(
                            color: VennColors.surface.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: VennColors.green.withOpacity(
                                  0.20 + 0.12 * _pulse.value),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: VennColors.green
                                    .withOpacity(0.10 * _pulse.value),
                                blurRadius: 32,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              // Subtle inner radar rings
                              Center(
                                child: _RadarDecoration(pulse: _pulse),
                              ),

                              Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    // Icon + title row
                                    Row(
                                      children: [
                                        Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            color: VennColors.green
                                                .withOpacity(0.10),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: VennColors.green
                                                  .withOpacity(0.30),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.bluetooth_searching_rounded,
                                            color: VennColors.green,
                                            size: 32,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Radar',
                                                style: GoogleFonts
                                                    .cormorantGaramond(
                                                  fontSize: 36,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.white,
                                                  letterSpacing: -0.5,
                                                ),
                                              ),
                                              const Text(
                                                'Bluetooth · Proximity · Real-time',
                                                style: TextStyle(
                                                  color: VennColors.green,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 20),

                                    const Text(
                                      'Find Venn users physically close to you using Bluetooth. No GPS needed — detect who\'s in the same room, venue, or street.',
                                      style: TextStyle(
                                        color: AppTheme.textMuted,
                                        fontSize: 14,
                                        height: 1.6,
                                      ),
                                    ),

                                    const Spacer(),

                                    // Feature chips
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _FeatureChip(
                                          icon: Icons.sensors_rounded,
                                          label: 'Live scan',
                                          color: VennColors.greenBright,
                                        ),
                                        _FeatureChip(
                                          icon: Icons.speed_rounded,
                                          label: 'Proximity',
                                          color: VennColors.green,
                                        ),
                                        _FeatureChip(
                                          icon: Icons.privacy_tip_outlined,
                                          label: 'Anonymous',
                                          color: AppTheme.textMuted,
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 20),

                                    // CTA button
                                    Container(
                                      width: double.infinity,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            VennColors.greenDeep,
                                            VennColors.green,
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(16),
                                        boxShadow: [
                                          BoxShadow(
                                            color: VennColors.green
                                                .withOpacity(0.35),
                                            blurRadius: 20,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.bluetooth_searching_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Open Radar',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ── Bottom action buttons: Discover + Groups ────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  child: Row(
                    children: [
                      // GPS Discover button
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const DiscoverPage()),
                            );
                          },
                          child: AnimatedBuilder(
                            animation: _pulse,
                            builder: (_, __) => Container(
                              height: 72,
                              decoration: BoxDecoration(
                                color: VennColors.surface.withOpacity(0.90),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: VennColors.green.withOpacity(
                                      0.20 + 0.10 * _pulse.value),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: VennColors.green
                                        .withOpacity(0.05 * _pulse.value),
                                    blurRadius: 16,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: VennColors.green
                                          .withOpacity(0.10),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.favorite_rounded,
                                      color: VennColors.green,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Discover',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        _nearbyCount > 0
                                            ? '$_nearbyCount nearby'
                                            : 'GPS swipe',
                                        style: TextStyle(
                                          color: VennColors.green
                                              .withOpacity(0.75),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 10),

                      // Groups button
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const GroupsPage()),
                            );
                          },
                          child: AnimatedBuilder(
                            animation: _pulse,
                            builder: (_, __) => Container(
                              height: 72,
                              decoration: BoxDecoration(
                                color: VennColors.surface.withOpacity(0.90),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: VennColors.teal.withOpacity(
                                      0.20 + 0.10 * _pulse.value),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: VennColors.teal
                                        .withOpacity(0.05 * _pulse.value),
                                    blurRadius: 16,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: VennColors.teal
                                          .withOpacity(0.10),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.group_rounded,
                                      color: VennColors.teal,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Groups',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        _liveGroupsCount > 0
                                            ? '$_liveGroupsCount live'
                                            : 'Join a vibe',
                                        style: TextStyle(
                                          color: VennColors.teal
                                              .withOpacity(0.75),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Radar ring decoration inside the card ─────────────────────────────────────

class _RadarDecoration extends StatelessWidget {
  final Animation<double> pulse;
  const _RadarDecoration({required this.pulse});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, __) => SizedBox(
        width: 260,
        height: 260,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final scale in [1.0, 0.65, 0.35])
              Container(
                width: 260 * scale,
                height: 260 * scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: VennColors.green
                        .withOpacity(0.05 + 0.035 * pulse.value),
                    width: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Feature chip ──────────────────────────────────────────────────────────────

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _FeatureChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
