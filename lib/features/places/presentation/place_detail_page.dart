import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/places_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_badge.dart';
import '../../../core/widgets/joinable_badge.dart';
import '../../../core/widgets/place_mood_card.dart';
import '../../../core/widgets/venn_avatar.dart';
import 'create_place_story_page.dart';
import 'place_story_viewer_page.dart';

class PlaceDetailPage extends StatelessWidget {
  final String placeId;
  final String placeName;
  final String placeCategory;

  const PlaceDetailPage({
    super.key,
    required this.placeId,
    required this.placeName,
    required this.placeCategory,
  });

  String _categoryIcon(String category) {
    switch (category) {
      case 'gym':        return '🏋️';
      case 'cafe':       return '☕';
      case 'restaurant': return '🍽️';
      case 'club':       return '🎵';
      case 'park':       return '🌳';
      case 'campus':     return '🎓';
      case 'mall':       return '🛍️';
      case 'library':    return '📚';
      case 'stadium':    return '🏟️';
      default:           return '📍';
    }
  }

  @override
  Widget build(BuildContext context) {
    final placesService = PlacesService();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _categoryIcon(placeCategory),
                    style: const TextStyle(fontSize: 24),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      placeName,
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Post story button
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CreatePlaceStoryPage(
                          placeId: placeId,
                          placeName: placeName,
                        ),
                      ),
                    ),
                    child: Container(
                      height: 36,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF06D6A0), Color(0xFF4CC9F0)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.add_rounded,
                              color: Colors.white, size: 16),
                          SizedBox(width: 4),
                          Text(
                            'Post',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  // ── Who's active here ────────────────────────────
                  StreamBuilder<PlaceActivity>(
                    stream: placesService.streamPlaceActivity(placeId),
                    builder: (context, activitySnap) {
                      final activity = activitySnap.data ??
                          const PlaceActivity(
                            storyCount: 0,
                            openConversations: 0,
                            intentCounts: {},
                          );
                      return PlaceMoodCard(
                        activity: activity,
                        placeName: placeName,
                      );
                    },
                  ),

                  const SizedBox(height: 20),

                  // ── Stories header ───────────────────────────────
                  const Row(
                    children: [
                      Text(
                        'LIVE STORIES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      Spacer(),
                      Text(
                        '24h only',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // ── Stories list ─────────────────────────────────
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('places')
                        .doc(placeId)
                        .collection('stories')
                        .where('expiresAt',
                            isGreaterThan: Timestamp.now())
                        .orderBy('expiresAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(
                              color: AppTheme.green,
                              strokeWidth: 2,
                            ),
                          ),
                        );
                      }

                      final stories = snapshot.data?.docs ?? [];

                      if (stories.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: const Color(0xFF1E3A50)),
                          ),
                          child: Column(
                            children: [
                              const Text('📭',
                                  style: TextStyle(fontSize: 40)),
                              const SizedBox(height: 12),
                              const Text(
                                'No stories yet',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Be the first to share\nwhat\'s happening here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              GestureDetector(
                                onTap: () => Navigator.of(context)
                                    .push(MaterialPageRoute(
                                  builder: (_) => CreatePlaceStoryPage(
                                    placeId: placeId,
                                    placeName: placeName,
                                  ),
                                )),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 12),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF06D6A0),
                                        Color(0xFF4CC9F0),
                                      ],
                                    ),
                                    borderRadius:
                                        BorderRadius.circular(14),
                                  ),
                                  child: const Text(
                                    'Post first story',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return Column(
                        children:
                            stories.asMap().entries.map((entry) {
                          final index = entry.key;
                          final doc = entry.value;
                          final data = doc.data();
                          final authorName =
                              (data['authorName'] ?? 'Unknown')
                                  .toString();
                          final text =
                              (data['text'] ?? '').toString();
                          final type =
                              (data['type'] ?? 'text').toString();
                          final intent =
                              data['intent'] as String?;
                          final joinable =
                              data['joinable'] as String?;
                          final visibility =
                              (data['visibility'] ?? 'public')
                                  .toString();
                          final expiresAt =
                              data['expiresAt'] as Timestamp?;
                          final hoursLeft = expiresAt == null
                              ? 0
                              : expiresAt
                                  .toDate()
                                  .difference(DateTime.now())
                                  .inHours;

                          return GestureDetector(
                            onTap: () async {
                              HapticFeedback.lightImpact();
                              final snap = await FirebaseFirestore
                                  .instance
                                  .collection('places')
                                  .doc(placeId)
                                  .collection('stories')
                                  .where('expiresAt',
                                      isGreaterThan: Timestamp.now())
                                  .orderBy('expiresAt',
                                      descending: true)
                                  .get();
                              if (!context.mounted) return;
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PlaceStoryViewerPage(
                                    placeId: placeId,
                                    placeName: placeName,
                                    stories: snap.docs,
                                    initialIndex: index,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              margin: const EdgeInsets.only(
                                  bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius:
                                    BorderRadius.circular(18),
                                border: Border.all(
                                  color: joinable == 'openToJoin'
                                      ? AppTheme.green
                                          .withOpacity(0.4)
                                      : const Color(0xFF1E3A50),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Avatar ring
                                      Container(
                                        padding:
                                            const EdgeInsets.all(2),
                                        decoration:
                                            const BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: LinearGradient(
                                            colors: [
                                              Color(0xFF06D6A0),
                                              Color(0xFF4CC9F0),
                                            ],
                                          ),
                                        ),
                                        child: Container(
                                          padding:
                                              const EdgeInsets.all(
                                                  2),
                                          decoration:
                                              const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color:
                                                AppTheme.background,
                                          ),
                                          child: VennAvatar(
                                            name: authorName,
                                            size: 38,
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
                                            // Author + visibility
                                            Row(
                                              children: [
                                                Text(
                                                  authorName,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight:
                                                        FontWeight
                                                            .w600,
                                                    color:
                                                        Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(
                                                    width: 6),
                                                Text(
                                                  visibility ==
                                                          'public'
                                                      ? '🌍'
                                                      : '🔒',
                                                  style:
                                                      const TextStyle(
                                                          fontSize:
                                                              11),
                                                ),
                                              ],
                                            ),

                                            // Text content
                                            if (text
                                                .isNotEmpty) ...[
                                              const SizedBox(
                                                  height: 4),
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
                                              ),
                                            ],

                                            // Media type
                                            if (type ==
                                                'image') ...[
                                              const SizedBox(
                                                  height: 4),
                                              const Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .image_rounded,
                                                    color: AppTheme
                                                        .textMuted,
                                                    size: 13,
                                                  ),
                                                  SizedBox(
                                                      width: 4),
                                                  Text(
                                                    'Photo',
                                                    style: TextStyle(
                                                      color: AppTheme
                                                          .textMuted,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],

                                            if (type ==
                                                'video') ...[
                                              const SizedBox(
                                                  height: 4),
                                              const Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .videocam_rounded,
                                                    color: AppTheme
                                                        .textMuted,
                                                    size: 13,
                                                  ),
                                                  SizedBox(
                                                      width: 4),
                                                  Text(
                                                    'Video',
                                                    style: TextStyle(
                                                      color: AppTheme
                                                          .textMuted,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),

                                      // Time left
                                      Text(
                                        '${hoursLeft}h',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Intent + Joinable badges
                                  if (intent != null ||
                                      (joinable != null &&
                                          joinable !=
                                              'openToReplies')) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        if (intent != null)
                                          IntentBadge(
                                              intent: intent),
                                        if (joinable != null &&
                                            joinable !=
                                                'openToReplies')
                                          JoinableBadge(
                                              joinable: joinable),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
