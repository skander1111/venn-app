import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/models/user_intent.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/widgets/intent_badge_row.dart';
import '../../subscription/presentation/subscription_page.dart';
import '../../../core/services/filter_service.dart';
import '../../../core/services/match_service.dart';
import '../../../core/services/block_service.dart';
import '../../../core/services/swipe_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../../core/widgets/block_report_sheet.dart';
import '../../../core/widgets/reputation_badge.dart';
import '../../../core/widgets/reputation_tags_row.dart';
import '../../map/presentation/map_page.dart';
import '../../matches/presentation/matches_page.dart';
import '../../nearby/presentation/ble_scan_page.dart';
import '../../profile/presentation/public_profile_page.dart';
import '../../settings/presentation/filter_page.dart';
import '../../../core/services/location_service.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _matchService = MatchService();
  final _blockService = BlockService();
  final _filterService = FilterService();
  final _swipeService = SwipeService();
  final Set<String> _reviewedIds = {};
  Set<String> _blockedIds = {};
  Set<String> _passedIds = {};
  DiscoveryFilter _filter = const DiscoveryFilter();
  int _remainingSwipes = SwipeService.freeLimit;
  String? _intentFilter;
  StreamSubscription? _blockedSub;
  StreamSubscription? _passedSub;

  @override
  void initState() {
    super.initState();
    _blockedSub = _blockService.streamBlockedIds().listen((ids) {
      if (mounted) setState(() => _blockedIds = ids.toSet());
    });
    _passedSub = _swipeService.streamPassedIds().listen((ids) {
      if (mounted) setState(() => _passedIds = ids);
    });
    _loadFilter();
    _loadSwipeCount();
  }

  @override
  void dispose() {
    _blockedSub?.cancel();
    _passedSub?.cancel();
    super.dispose();
  }

  Future<void> _loadSwipeCount() async {
    final remaining = await _swipeService.getRemainingSwipes();
    if (mounted) setState(() => _remainingSwipes = remaining);
  }

  Future<void> _loadFilter() async {
    final filter = await _filterService.loadFilter();
    if (mounted) setState(() => _filter = filter);
  }

  Future<void> _likeUser({
    required BuildContext context,
    required String userId,
    required String userName,
  }) async {
    if (_remainingSwipes <= 0) {
      _showLimitDialog(context);
      return;
    }
    HapticFeedback.mediumImpact();
    try {
      final isMatch = await _matchService.likeUser(
        otherUserId: userId,
        otherUserName: userName,
      );
      await _swipeService.recordSwipe();
      setState(() {
        _reviewedIds.add(userId);
        _remainingSwipes = (_remainingSwipes - 1).clamp(0, 999);
      });
      await AnalyticsService.logLikeUser(userId);
      if (!context.mounted) return;
      if (isMatch) {
        _showMatchPopup(context, userName);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Liked $userName ❤️'),
            backgroundColor: AppTheme.surface,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Like failed: $e')),
      );
    }
  }

  Future<void> _passUser({
    required BuildContext context,
    required String userId,
    required String userName,
  }) async {
    HapticFeedback.lightImpact();
    await _swipeService.recordPass(userId);
    setState(() {
      _reviewedIds.add(userId);
    });
  }

  void _showLimitDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.rose.withOpacity(0.4)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.rose.withOpacity(0.15),
                blurRadius: 40,
                spreadRadius: 4,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.lock_rounded, color: Colors.white, size: 32),
              ),
              const SizedBox(height: 20),
              Text(
                "Daily Limit Reached",
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Free accounts get 10 swipes/day.\nUpgrade to Premium for 30 swipes/day.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SubscriptionPage(),
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.rose.withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      '✨  Upgrade to Premium',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: const Text(
                  'Come back tomorrow',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMatchPopup(BuildContext context, String userName) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.rose.withOpacity(0.4)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.rose.withOpacity(0.2),
                blurRadius: 40,
                spreadRadius: 4,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                ).createShader(bounds),
                child: const Icon(
                  Icons.favorite_rounded,
                  size: 60,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                "It's a Match!",
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 34,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You and $userName liked each other.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.rose.withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Keep Discovering',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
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
    final currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          Positioned(
            top: -80,
            left: -80,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.rose.withOpacity(0.06),
                    Colors.transparent,
                  ],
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
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 0),
                  child: Row(
                    children: [
                      Text(
                        'Discover',
                        style: GoogleFonts.cormorantGaramond(
                          fontSize: 36,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _remainingSwipes > 3
                              ? AppTheme.surface
                              : AppTheme.rose.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _remainingSwipes > 3
                                ? const Color(0xFF2A2A45)
                                : AppTheme.rose.withOpacity(0.5),
                          ),
                        ),
                        child: Text(
                          '$_remainingSwipes left',
                          style: TextStyle(
                            color: _remainingSwipes > 3
                                ? AppTheme.textMuted
                                : AppTheme.rose,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _HeaderIconButton(
                        icon: Icons.bluetooth_searching_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BleScanPage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(
                        icon: Icons.map_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MapPage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(
                        icon: Icons.tune_rounded,
                        color: _filter.isDefault
                            ? null
                            : AppTheme.green,
                        onTap: () async {
                          final result =
                              await Navigator.of(context)
                                  .push<DiscoveryFilter>(
                            MaterialPageRoute(
                              builder: (_) => const FilterPage(),
                            ),
                          );
                          if (result != null && mounted) {
                            setState(() => _filter = result);
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(
                        icon: Icons.favorite_outline_rounded,
                        color: AppTheme.rose,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MatchesPage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Intent filter chips
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _IntentFilterChip(
                        label: 'All',
                        emoji: '✨',
                        isSelected: _intentFilter == null,
                        color: AppTheme.green,
                        onTap: () =>
                            setState(() => _intentFilter = null),
                      ),
                      ...kAllIntents.map((intent) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _IntentFilterChip(
                          label: intent.label,
                          emoji: intent.emoji,
                          isSelected:
                              _intentFilter == intent.intentName,
                          color: intent.color,
                          onTap: () => setState(
                              () => _intentFilter = intent.intentName),
                        ),
                      )),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>> >(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .where('isVisible', isEqualTo: true)
                        .limit(50)
                        .snapshots(),
                    builder: (context, usersSnapshot) {
                      if (usersSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.rose,
                            strokeWidth: 2,
                          ),
                        );
                      }

                      return StreamBuilder<QuerySnapshot<Map<String, dynamic>> >(
                        stream: FirebaseFirestore.instance
                            .collection('likes')
                            .doc(currentUser!.uid)
                            .collection('given')
                            .snapshots(),
                        builder: (context, likesSnapshot) {
                          final likedIds = likesSnapshot.data?.docs
                                  .map((e) => e.id)
                                  .toSet() ??
                              {};

                          final rawUsers =
                              (usersSnapshot.data?.docs ?? []).where((doc) {
                            final data = doc.data();
                            return doc.id != currentUser.uid &&
                                data['isVisible'] != false &&
                                !likedIds.contains(doc.id) &&
                                !_reviewedIds.contains(doc.id) &&
                                !_blockedIds.contains(doc.id) &&
                                !_passedIds.contains(doc.id);
                          }).toList();

                          var allUsers = _filterService.applyFilter(
                              rawUsers, _filter);

                          if (_intentFilter != null) {
                            allUsers = allUsers.where((doc) {
                              final openTo = List<String>.from(
                                  (doc.data()?['openTo'] as List?) ?? []);
                              return openTo.contains(_intentFilter);
                            }).toList();
                          }

                          if (allUsers.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      color: AppTheme.surface,
                                      borderRadius:
                                          BorderRadius.circular(24),
                                      border: Border.all(
                                          color: const Color(0xFF2A2A45)),
                                    ),
                                    child: const Icon(
                                      Icons.explore_outlined,
                                      color: AppTheme.textMuted,
                                      size: 36,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'No more profiles nearby',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Check back later or explore\nthe map to find people.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          final topUser = allUsers[0];
                          final topData = topUser.data() ?? {};
                          final nextUser =
                              allUsers.length > 1 ? allUsers[1] : null;
                          final thirdUser =
                              allUsers.length > 2 ? allUsers[2] : null;

                          return Padding(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      if (thirdUser != null)
                                        Transform.scale(
                                          scale: 0.92,
                                          child: Opacity(
                                            opacity: 0.35,
                                            child: _DiscoverCard(
                                              name: ((thirdUser.data() ?? {})['name'] ?? 'Unknown').toString(),
                                              age: ((thirdUser.data() ?? {})['age'] ?? '').toString(),
                                              bio: ((thirdUser.data() ?? {})['bio'] ?? '').toString(),
                                              photoUrl: ((thirdUser.data() ?? {})['photoUrl'] ?? '').toString(),
                                              photoUrls: List<String>.from((thirdUser.data() ?? {})['photoUrls'] ?? []),
                                            ),
                                          ),
                                        ),
                                      if (nextUser != null)
                                        Transform.scale(
                                          scale: 0.96,
                                          child: Opacity(
                                            opacity: 0.6,
                                            child: _DiscoverCard(
                                              name: ((nextUser.data() ?? {})['name'] ?? 'Unknown').toString(),
                                              age: ((nextUser.data() ?? {})['age'] ?? '').toString(),
                                              bio: ((nextUser.data() ?? {})['bio'] ?? '').toString(),
                                              photoUrl: ((nextUser.data() ?? {})['photoUrl'] ?? '').toString(),
                                              photoUrls: List<String>.from((nextUser.data() ?? {})['photoUrls'] ?? []),
                                            ),
                                          ),
                                        ),
                                      Dismissible(
                                        key: ValueKey(topUser.id),
                                        direction: DismissDirection.horizontal,
                                        onDismissed: (direction) {
                                          final name = (topData['name'] ?? 'Unknown').toString();
                                          if (direction == DismissDirection.startToEnd) {
                                            _likeUser(context: context, userId: topUser.id, userName: name);
                                          } else {
                                            _passUser(context: context, userId: topUser.id, userName: name);
                                          }
                                        },
                                        background: Container(
                                          alignment: Alignment.centerLeft,
                                          padding: const EdgeInsets.symmetric(horizontal: 32),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                AppTheme.rose.withOpacity(0.25),
                                                Colors.transparent,
                                              ],
                                            ),
                                            borderRadius: BorderRadius.circular(28),
                                          ),
                                          child: const Icon(Icons.favorite_rounded, size: 40, color: AppTheme.rose),
                                        ),
                                        secondaryBackground: Container(
                                          alignment: Alignment.centerRight,
                                          padding: const EdgeInsets.symmetric(horizontal: 32),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.transparent,
                                                Colors.white.withOpacity(0.08),
                                              ],
                                            ),
                                            borderRadius: BorderRadius.circular(28),
                                          ),
                                          child: const Icon(Icons.close_rounded, size: 40, color: AppTheme.textMuted),
                                        ),
                                        child: GestureDetector(
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => PublicProfilePage(
                                                  uid: topUser.id,
                                                  name: (topData['name'] ?? 'Unknown').toString(),
                                                ),
                                              ),
                                            );
                                          },
                                          child: _DiscoverCard(
                                            name: (topData['name'] ?? 'Unknown').toString(),
                                            age: (topData['age'] ?? '').toString(),
                                            bio: (topData['bio'] ?? '').toString(),
                                            photoUrl: (topData['photoUrl'] ?? '').toString(),
                                            photoUrls: List<String>.from(topData['photoUrls'] ?? []),
                                            reputationScore: (topData['reputationScore'] as num?)?.toDouble() ?? 0.0,
                                            reputationCount: (topData['reputationCount'] as num?)?.toInt() ?? 0,
                                            reputationTags: Map<String, int>.from(
                                              (topData['reputationTags'] as Map<String, dynamic>?)
                                                  ?.map((k, v) => MapEntry(k, (v as num).toInt())) ?? {},
                                            ),
                                            openTo: List<String>.from(topData['openTo'] ?? []),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 16),

                                Text(
                                  'Swipe right to like  •  swipe left to pass',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMuted.withOpacity(0.7),
                                  ),
                                ),

                                const SizedBox(height: 16),

                                Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _passUser(
                                          context: context,
                                          userId: topUser.id,
                                          userName: (topData['name'] ?? 'Unknown').toString(),
                                        ),
                                        child: Container(
                                          height: 52,
                                          decoration: BoxDecoration(
                                            color: AppTheme.surface,
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(color: const Color(0xFF2A2A45)),
                                          ),
                                          child: const Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.close_rounded, color: AppTheme.textMuted, size: 22),
                                              SizedBox(width: 8),
                                              Text('Pass', style: TextStyle(color: AppTheme.textMuted, fontSize: 15, fontWeight: FontWeight.w600)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Block/report button
                                    GestureDetector(
                                      onTap: () => BlockReportSheet.show(
                                        context,
                                        targetUid: topUser.id,
                                        targetName: (topData['name'] ?? 'Unknown').toString(),
                                      ),
                                      child: Container(
                                        width: 52,
                                        height: 52,
                                        decoration: BoxDecoration(
                                          color: AppTheme.surface,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: const Color(0xFF2A2A45)),
                                        ),
                                        child: const Icon(
                                          Icons.more_vert_rounded,
                                          color: AppTheme.textMuted,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _likeUser(
                                          context: context,
                                          userId: topUser.id,
                                          userName: (topData['name'] ?? 'Unknown').toString(),
                                        ),
                                        child: Container(
                                          height: 52,
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                                            ),
                                            borderRadius: BorderRadius.circular(16),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppTheme.rose.withOpacity(0.3),
                                                blurRadius: 16,
                                                offset: const Offset(0, 6),
                                              ),
                                            ],
                                          ),
                                          child: const Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.favorite_rounded, color: Colors.white, size: 22),
                                              SizedBox(width: 8),
                                              Text('Like', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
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

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2A2A45)),
        ),
        child: Icon(icon, size: 20, color: color ?? AppTheme.textMuted),
      ),
    );
  }
}
class _DiscoverStream extends StatefulWidget {
  final Set<String> reviewedIds;
  final Set<String> blockedIds;
  final Set<String> passedIds;
  final Function(String uid, String name) onLike;
  final Function(String uid, String name) onPass;
  final Function(String uid, String name) onReport;
  final Function(String name) onShowMatch;

  const _DiscoverStream({
    required this.reviewedIds,
    required this.blockedIds,
    required this.passedIds,
    required this.onLike,
    required this.onPass,
    required this.onReport,
    required this.onShowMatch,
  });

  @override
  State<_DiscoverStream> createState() => _DiscoverStreamState();
}

class _DiscoverStreamState extends State<_DiscoverStream> {
  final _locationService = LocationService();
  double _radiusKm = 5.0;

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    return StreamBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
      stream: _locationService.streamNearbyUsers(radiusKm: _radiusKm),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: AppTheme.rose,
              strokeWidth: 2,
            ),
          );
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>> >(
          stream: FirebaseFirestore.instance
              .collection('likes')
              .doc(currentUser!.uid)
              .collection('given')
              .snapshots(),
          builder: (context, likesSnapshot) {
            final likedIds = likesSnapshot.data?.docs
                    .map((e) => e.id)
                    .toSet() ??
                {};

            final allUsers = (snapshot.data ?? []).where((doc) {
              return !likedIds.contains(doc.id) &&
                  !widget.reviewedIds.contains(doc.id) &&
                  !widget.blockedIds.contains(doc.id) &&
                  !widget.passedIds.contains(doc.id);
            }).toList();

            if (allUsers.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(24),
                        border:
                            Border.all(color: const Color(0xFF2A2A45)),
                      ),
                      child: const Icon(
                        Icons.explore_outlined,
                        color: AppTheme.textMuted,
                        size: 36,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'No one nearby',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Within ${_radiusKm.toInt()}km of you',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Radius adjuster
                    _RadiusSlider(
                      radiusKm: _radiusKm,
                      onChanged: (val) =>
                          setState(() => _radiusKm = val),
                    ),
                  ],
                ),
              );
            }

            final topDoc = allUsers[0];
            final topData =
                topDoc.data() as Map<String, dynamic>;
            final nextDoc =
                allUsers.length > 1 ? allUsers[1] : null;
            final thirdDoc =
                allUsers.length > 2 ? allUsers[2] : null;

            return Column(
              children: [
                // Radius pill
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.radar_rounded,
                        color: AppTheme.textMuted,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${_radiusKm.toInt()}km radius  •  ${allUsers.length} people',
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: Padding(
                    padding:
                        const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (thirdDoc != null)
                          Transform.scale(
                            scale: 0.92,
                            child: Opacity(
                              opacity: 0.35,
                              child: _DiscoverCard(
                                name: ((thirdDoc.data() as Map)['name'] ?? 'Unknown').toString(),
                                age: ((thirdDoc.data() as Map)['age'] ?? '').toString(),
                                bio: ((thirdDoc.data() as Map)['bio'] ?? '').toString(),
                                photoUrl: ((thirdDoc.data() as Map)['photoUrl'] ?? '').toString(),
                              ),
                            ),
                          ),
                        if (nextDoc != null)
                          Transform.scale(
                            scale: 0.96,
                            child: Opacity(
                              opacity: 0.6,
                              child: _DiscoverCard(
                                name: ((nextDoc.data() as Map)['name'] ?? 'Unknown').toString(),
                                age: ((nextDoc.data() as Map)['age'] ?? '').toString(),
                                bio: ((nextDoc.data() as Map)['bio'] ?? '').toString(),
                                photoUrl: ((nextDoc.data() as Map)['photoUrl'] ?? '').toString(),
                              ),
                            ),
                          ),
                        Dismissible(
                          key: ValueKey(topDoc.id),
                          direction: DismissDirection.horizontal,
                          onDismissed: (direction) {
                            final name = (topData['name'] ?? 'Unknown').toString();
                            if (direction == DismissDirection.startToEnd) {
                              widget.onLike(topDoc.id, name);
                            } else {
                              widget.onPass(topDoc.id, name);
                            }
                          },
                          background: Container(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 32),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppTheme.rose.withOpacity(0.25),
                                  Colors.transparent,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(28),
                            ),
                            child: const Icon(
                              Icons.favorite_rounded,
                              size: 40,
                              color: AppTheme.rose,
                            ),
                          ),
                          secondaryBackground: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 32),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withOpacity(0.08),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(28),
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 40,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          child: _DiscoverCard(
                            name: (topData['name'] ?? 'Unknown').toString(),
                            age: (topData['age'] ?? '').toString(),
                            bio: (topData['bio'] ?? '').toString(),
                            photoUrl: (topData['photoUrl'] ?? '').toString(),
                            reputationScore: (topData['reputationScore'] as num?)?.toDouble() ?? 0.0,
                            reputationCount: (topData['reputationCount'] as num?)?.toInt() ?? 0,
                            reputationTags: Map<String, int>.from(
                              (topData['reputationTags'] as Map<String, dynamic>?)
                                  ?.map((k, v) => MapEntry(k, (v as num).toInt())) ?? {},
                            ),
                            openTo: List<String>.from(topData['openTo'] ?? []),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  'Swipe right to like  •  swipe left to pass',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted.withOpacity(0.7),
                  ),
                ),

                const SizedBox(height: 12),

                // Radius slider
                _RadiusSlider(
                  radiusKm: _radiusKm,
                  onChanged: (val) =>
                      setState(() => _radiusKm = val),
                ),

                const SizedBox(height: 12),

                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => widget.onPass(
                            topDoc.id,
                            (topData['name'] ?? 'Unknown').toString(),
                          ),
                          child: Container(
                            height: 52,
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: const Color(0xFF2A2A45)),
                            ),
                            child: const Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Icon(Icons.close_rounded,
                                    color: AppTheme.textMuted,
                                    size: 22),
                                SizedBox(width: 8),
                                Text(
                                  'Pass',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => widget.onReport(
                          topDoc.id,
                          (topData['name'] ?? 'Unknown').toString(),
                        ),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: const Color(0xFF2A2A45)),
                          ),
                          child: const Icon(
                            Icons.more_vert_rounded,
                            color: AppTheme.textMuted,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => widget.onLike(
                            topDoc.id,
                            (topData['name'] ?? 'Unknown').toString(),
                          ),
                          child: Container(
                            height: 52,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFFE8426A),
                                  Color(0xFF9B1D6A),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppTheme.rose.withOpacity(0.3),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Icon(Icons.favorite_rounded,
                                    color: Colors.white, size: 22),
                                SizedBox(width: 8),
                                Text(
                                  'Like',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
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
              ],
            );
          },
        );
      },
    );
  }
}

// ── Radius slider widget ──────────────────────────────────────────────────────

class _RadiusSlider extends StatelessWidget {
  final double radiusKm;
  final Function(double) onChanged;

  const _RadiusSlider({
    required this.radiusKm,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2A2A45)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.radar_rounded,
                  color: AppTheme.rose,
                  size: 16,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Search radius',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  '${radiusKm.toInt()} km',
                  style: const TextStyle(
                    color: AppTheme.rose,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: AppTheme.rose,
                inactiveTrackColor: const Color(0xFF2A2A45),
                thumbColor: AppTheme.rose,
                overlayColor: AppTheme.rose.withOpacity(0.1),
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 7,
                ),
              ),
              child: Slider(
                value: radiusKm,
                min: 1,
                max: 50,
                divisions: 49,
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class _DiscoverCard extends StatelessWidget {
  final String name;
  final String age;
  final String bio;
  final String photoUrl;
  final List<String> photoUrls;
  final double reputationScore;
  final int reputationCount;
  final Map<String, int> reputationTags;
  final List<String> openTo;

  const _DiscoverCard({
    required this.name,
    required this.age,
    required this.bio,
    required this.photoUrl,
    this.photoUrls = const [],
    this.reputationScore = 0.0,
    this.reputationCount = 0,
    this.reputationTags = const {},
    this.openTo = const [],
  });

  @override
  Widget build(BuildContext context) {
    // Build photo list: use photoUrls if present, fall back to single photoUrl
    final allPhotos = photoUrls.where((u) => u.isNotEmpty).toList();
    if (allPhotos.isEmpty && photoUrl.isNotEmpty) allPhotos.add(photoUrl);
    final displayPhotos = allPhotos.take(3).toList();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFF2A2A45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vertically stacked photos (Tinder profile style)
              if (displayPhotos.isNotEmpty) ...[
                ...displayPhotos.asMap().entries.map((e) {
                  return Padding(
                    padding: EdgeInsets.only(
                        bottom: e.key < displayPhotos.length - 1 ? 8 : 0),
                    child: AspectRatio(
                      aspectRatio: 4 / 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: e.value,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => Container(
                                color: const Color(0xFF1A2840),
                              ),
                            ),
                            // Gradient overlay at bottom of first photo only
                            if (e.key == 0)
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 120,
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        Color(0xCC0D1420),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            // Name + age overlay on first photo
                            if (e.key == 0)
                              Positioned(
                                bottom: 16,
                                left: 16,
                                right: 16,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: GoogleFonts.cormorantGaramond(
                                          fontSize: 32,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                    ),
                                    if (age.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppTheme.rose.withOpacity(0.85),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          age,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            // Photo count dots on last photo
                            if (e.key == displayPhotos.length - 1 &&
                                displayPhotos.length > 1)
                              Positioned(
                                top: 12,
                                right: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${displayPhotos.length} photos',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
              ] else ...[
                Center(
                  child: VennAvatar(name: name, photoUrl: photoUrl, size: 80),
                ),
                const SizedBox(height: 20),
              ],

              Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 34,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                if (age.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.rose.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppTheme.rose.withOpacity(0.3)),
                    ),
                    child: Text(
                      age,
                      style: const TextStyle(
                        color: AppTheme.rose,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ReputationBadge(
                  score: reputationScore,
                  count: reputationCount,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ReputationTagsRow(tags: reputationTags),
            const SizedBox(height: 10),
            if (openTo.isNotEmpty) ...[
              IntentBadgeRow(intents: openTo),
              const SizedBox(height: 10),
            ],
            Container(height: 1, color: const Color(0xFF2A2A45)),
            const SizedBox(height: 14),
            Text(
              bio.isEmpty ? 'No bio yet.' : bio,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.textMuted,
                height: 1.5,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.person_rounded, size: 13, color: AppTheme.textMuted),
                SizedBox(width: 5),
                Text(
                  'Tap to view full profile',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    ),
  );
  }
}

// ── Intent filter chip ────────────────────────────────────────────────────────

class _IntentFilterChip extends StatelessWidget {
  final String label;
  final String emoji;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _IntentFilterChip({
    required this.label,
    required this.emoji,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.15) : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? color.withOpacity(0.5)
                : const Color(0xFF2A2A45),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isSelected ? color : AppTheme.textMuted,
                fontWeight:
                    isSelected ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}