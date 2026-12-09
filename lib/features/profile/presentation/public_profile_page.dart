import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/follow_service.dart';
import '../../../core/services/rating_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_badge.dart';
import '../../../core/widgets/intent_badge_row.dart';
import '../../../core/widgets/joinable_badge.dart';
import '../../../core/widgets/reputation_badge.dart';
import '../../../core/widgets/reputation_context_card.dart';
import '../../../core/widgets/reputation_tags_row.dart';
import '../../../core/widgets/rate_user_sheet.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../stories/presentation/story_viewer_page.dart';

class PublicProfilePage extends StatefulWidget {
  final String uid;
  final String name;

  const PublicProfilePage({
    super.key,
    required this.uid,
    required this.name,
  });

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  final _followService = FollowService();
  bool _following = false;
  bool _followLoading = false;

  @override
  void initState() {
    super.initState();
    _checkFollowing();
  }

  Future<void> _checkFollowing() async {
    final following = await _followService.isFollowing(widget.uid);
    if (mounted) setState(() => _following = following);
  }

  Future<void> _toggleFollow() async {
    if (_followLoading) return;
    setState(() => _followLoading = true);
    try {
      if (_following) {
        await _followService.unfollow(widget.uid);
      } else {
        await _followService.follow(widget.uid);
      }
      if (mounted) setState(() => _following = !_following);
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(widget.uid)
            .snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? {};
          final displayName = (data['name'] ?? widget.name).toString();
          final age = (data['age'] ?? '').toString();
          final bio = (data['bio'] ?? '').toString();
          final photoUrl = (data['photoUrl'] ?? '').toString();
          final rawPhotoUrls = List<String>.from(data['photoUrls'] ?? []);
          final photoUrls = rawPhotoUrls.where((u) => u.isNotEmpty).take(3).toList();
          if (photoUrls.isEmpty && photoUrl.isNotEmpty) photoUrls.add(photoUrl);
          final score =
              (data['reputationScore'] as num?)?.toDouble() ?? 0.0;
          final count = (data['reputationCount'] as num?)?.toInt() ?? 0;
          final tags = Map<String, int>.from(
            (data['reputationTags'] as Map<String, dynamic>?)
                    ?.map((k, v) => MapEntry(k, (v as num).toInt())) ??
                {},
          );
          final followersCount =
              (data['followersCount'] as num?)?.toInt() ?? 0;
          final followingCount =
              (data['followingCount'] as num?)?.toInt() ?? 0;
          final hideReputation = data['hideReputation'] as bool? ?? false;

          return Stack(
            children: [
              // Ambient glow
              Positioned(
                top: -60,
                right: -60,
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppTheme.rose.withOpacity(0.07),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Back button
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: const Color(0xFF2A2A45)),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Photos stacked vertically (Tinder style)
                      if (photoUrls.isNotEmpty) ...[
                        ...photoUrls.asMap().entries.map((e) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: e.key < photoUrls.length - 1 ? 10 : 0,
                            ),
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
                                        color: AppTheme.surface,
                                      ),
                                    ),
                                    if (e.key == 0) ...[
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          height: 140,
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.bottomCenter,
                                              end: Alignment.topCenter,
                                              colors: [
                                                Color(0xDD0A1020),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 16,
                                        left: 16,
                                        right: 16,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    displayName,
                                                    style: GoogleFonts
                                                        .cormorantGaramond(
                                                      fontSize: 32,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                                if (age.isNotEmpty)
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: AppTheme.rose
                                                          .withOpacity(0.9),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                    ),
                                                    child: Text(
                                                      age,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (photoUrls.length > 1)
                                      Positioned(
                                        top: 10,
                                        right: 10,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${e.key + 1} / ${photoUrls.length}',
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
                        const SizedBox(height: 14),
                      ] else ...[
                        Center(
                          child: VennAvatar(
                            name: displayName,
                            photoUrl: photoUrl,
                            size: 90,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: Text(
                            displayName,
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (age.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Center(
                            child: Text(
                              age,
                              style: const TextStyle(
                                color: AppTheme.rose,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                      ],
                      if (bio.isNotEmpty) ...[
                        Text(
                          bio,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Open To badges
                      Builder(builder: (context) {
                        final openTo = List<String>.from(
                            data['openTo'] ?? []);
                        if (openTo.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'OPEN TO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMuted,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            IntentBadgeRow(intents: openTo, large: true),
                            const SizedBox(height: 16),
                          ],
                        );
                      }),

                      // Follower / Following counts
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _CountChip(
                              label: 'Followers', count: followersCount),
                          const SizedBox(width: 10),
                          _CountChip(
                              label: 'Following', count: followingCount),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Follow button
                      GestureDetector(
                        onTap: _toggleFollow,
                        child: Container(
                          width: double.infinity,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _following
                                ? AppTheme.surface
                                : AppTheme.green.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _following
                                  ? const Color(0xFF2A2A45)
                                  : AppTheme.green.withOpacity(0.5),
                            ),
                          ),
                          child: Center(
                            child: _followLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: AppTheme.green,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _following
                                            ? Icons.person_remove_rounded
                                            : Icons.person_add_rounded,
                                        color: _following
                                            ? AppTheme.textMuted
                                            : AppTheme.green,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _following
                                            ? 'Unfollow'
                                            : 'Follow',
                                        style: TextStyle(
                                          color: _following
                                              ? AppTheme.textMuted
                                              : AppTheme.green,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Reputation section (hidden if user has premium hideReputation)
                      if (!hideReputation) ...[
                        const Text(
                          'REPUTATION',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textMuted,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border:
                                Border.all(color: const Color(0xFF2A2A45)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ReputationBadge(
                                    score: score,
                                    count: count,
                                  ),
                                  const Spacer(),
                                  Text(
                                    '$count rating${count == 1 ? '' : 's'}',
                                    style: const TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              if (tags.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                ReputationTagsRow(tags: tags, maxTags: 8),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Context micro-scores
                        Builder(builder: (context) {
                          final card = ReputationContextCard.buildIfNeeded(
                            data: data,
                          );
                          if (card == null) return const SizedBox.shrink();
                          return card;
                        }),

                        const SizedBox(height: 24),
                      ],

                      // ── Recent public stories ─────────────────────────────
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('story_groups')
                            .where('authorId', isEqualTo: widget.uid)
                            .where('expiresAt',
                                isGreaterThan: Timestamp.now())
                            .orderBy('expiresAt', descending: true)
                            .limit(3)
                            .snapshots(),
                        builder: (context, storySnap) {
                          final stories = storySnap.data?.docs ?? [];
                          if (stories.isEmpty) return const SizedBox.shrink();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Section header
                              Row(
                                children: [
                                  const Text(
                                    'LIVE STORIES',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textMuted,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.green.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${stories.length}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppTheme.green,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 12),

                              // Story cards
                              Column(
                                children: stories.map((doc) {
                                  final storyData = doc.data();
                                  final intent =
                                      storyData['intent'] as String?;
                                  final joinable =
                                      storyData['joinable'] as String?;
                                  final expiresAt =
                                      storyData['expiresAt'] as Timestamp?;
                                  final hoursLeft = expiresAt == null
                                      ? 0
                                      : expiresAt
                                          .toDate()
                                          .difference(DateTime.now())
                                          .inHours;

                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => StoryViewerPage(
                                            groupId: doc.id,
                                            authorName: displayName,
                                            authorPhotoUrl: photoUrl,
                                            authorId: widget.uid,
                                            createdAt: storyData['createdAt']
                                                as Timestamp?,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      margin:
                                          const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: AppTheme.surface,
                                        borderRadius:
                                            BorderRadius.circular(16),
                                        border: Border.all(
                                          color: joinable == 'openToJoin'
                                              ? AppTheme.green.withOpacity(0.4)
                                              : const Color(0xFF1E3A50),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // Story item preview
                                          StreamBuilder<QuerySnapshot<
                                              Map<String, dynamic>>>(
                                            stream: FirebaseFirestore.instance
                                                .collection('story_groups')
                                                .doc(doc.id)
                                                .collection('items')
                                                .orderBy('orderIndex')
                                                .limit(1)
                                                .snapshots(),
                                            builder: (context, itemSnap) {
                                              final itemData = itemSnap
                                                  .data?.docs.firstOrNull
                                                  ?.data();
                                              final type =
                                                  (itemData?['type'] ?? 'text')
                                                      .toString();
                                              final text =
                                                  (itemData?['text'] ?? '')
                                                      .toString();

                                              return Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Container(
                                                    width: 36,
                                                    height: 36,
                                                    decoration: BoxDecoration(
                                                      color: AppTheme.green
                                                          .withOpacity(0.1),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                    ),
                                                    child: Center(
                                                      child: Text(
                                                        type == 'image'
                                                            ? '📸'
                                                            : type == 'video'
                                                                ? '🎥'
                                                                : '💬',
                                                        style: const TextStyle(
                                                            fontSize: 16),
                                                      ),
                                                    ),
                                                  ),

                                                  const SizedBox(width: 10),

                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        if (text.isNotEmpty)
                                                          Text(
                                                            text,
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 14,
                                                              color:
                                                                  Colors.white,
                                                              height: 1.4,
                                                            ),
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          )
                                                        else
                                                          Text(
                                                            type == 'image'
                                                                ? 'Shared a photo'
                                                                : 'Shared a video',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 14,
                                                              color: AppTheme
                                                                  .textMuted,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),

                                                  Text(
                                                    '${hoursLeft}h',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: AppTheme.textMuted,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),

                                          // Intent + joinable badges
                                          if (intent != null ||
                                              (joinable != null &&
                                                  joinable !=
                                                      'openToReplies')) ...[
                                            const SizedBox(height: 10),
                                            Wrap(
                                              spacing: 6,
                                              children: [
                                                if (intent != null)
                                                  IntentBadge(intent: intent),
                                                if (joinable != null &&
                                                    joinable != 'openToReplies')
                                                  JoinableBadge(
                                                      joinable: joinable),
                                              ],
                                            ),
                                          ],

                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons
                                                    .play_circle_outline_rounded,
                                                color: AppTheme.textMuted,
                                                size: 13,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Tap to view story',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: AppTheme.textMuted
                                                      .withOpacity(0.7),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),

                              const SizedBox(height: 24),
                            ],
                          );
                        },
                      ),

                      // Rate button
                      SizedBox(
                        width: double.infinity,
                        child: GestureDetector(
                          onTap: () async {
                            HapticFeedback.lightImpact();
                            final already =
                                await RatingService().hasRated(widget.uid);
                            if (!context.mounted) return;
                            if (already) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'You already rated $displayName'),
                                  backgroundColor: AppTheme.surface,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                              return;
                            }
                            RateUserSheet.show(
                              context,
                              targetUid: widget.uid,
                              targetName: displayName,
                              ratingContext: 'profile',
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF4C430), Color(0xFFE5A800)],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFFF4C430).withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.star_rounded,
                                    color: Colors.white, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Rate this person',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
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
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Count chip ────────────────────────────────────────────────────────────────

class _CountChip extends StatelessWidget {
  final String label;
  final int count;

  const _CountChip({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2A2A45)),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$count ',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: label,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
