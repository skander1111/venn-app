import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/rating_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_badge.dart';
import '../../../core/widgets/intent_badge_row.dart';
import '../../../core/widgets/reputation_badge.dart';
import '../../../core/widgets/reputation_context_card.dart';
import '../../../core/widgets/reputation_tags_row.dart';
import '../../../core/widgets/rate_user_sheet.dart';
import '../../../core/widgets/venn_avatar.dart';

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
                                Border.all(color: VennColors.border),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: VennColors.textPrimary,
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
                                                Color(0xB3141414),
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
                                                        .bricolageGrotesque(
                                                      fontSize: 32,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: VennColors.onAccent,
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
                                                        color: VennColors.onAccent,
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
                                              color: VennColors.onAccent,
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
                            style: GoogleFonts.bricolageGrotesque(
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              color: VennColors.textPrimary,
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
                                Border.all(color: VennColors.border),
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
                                colors: [VennColors.sun, VennColors.goldDeep],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      VennColors.sun.withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.star_rounded,
                                    color: VennColors.textPrimary, size: 18),
                                SizedBox(width: 8),
                                Text(
                                  'Rate this person',
                                  style: TextStyle(
                                    color: VennColors.textPrimary,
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
