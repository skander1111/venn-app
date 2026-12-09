import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/intent_taxonomy.dart';
import '../services/places_service.dart';
import '../theme/app_theme.dart';
import '../theme/venn_colors.dart';
import '../widgets/venn_avatar.dart';
import '../../features/places/presentation/create_place_story_page.dart';
import '../../features/groups/presentation/group_chat_page.dart';
import '../../features/profile/presentation/public_profile_page.dart';

class PlaceBottomSheet extends StatefulWidget {
  final String placeId;
  final String placeName;
  final String placeCategory;
  final String placeEmoji;
  final double? placeLat;
  final double? placeLng;

  const PlaceBottomSheet({
    super.key,
    required this.placeId,
    required this.placeName,
    required this.placeCategory,
    required this.placeEmoji,
    this.placeLat,
    this.placeLng,
  });

  static Future<void> show(
    BuildContext context, {
    required String placeId,
    required String placeName,
    required String placeCategory,
    required String placeEmoji,
    double? placeLat,
    double? placeLng,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: true,
      builder: (_) => PlaceBottomSheet(
        placeId: placeId,
        placeName: placeName,
        placeCategory: placeCategory,
        placeEmoji: placeEmoji,
        placeLat: placeLat,
        placeLng: placeLng,
      ),
    );
  }

  @override
  State<PlaceBottomSheet> createState() => _PlaceBottomSheetState();
}

class _PlaceBottomSheetState extends State<PlaceBottomSheet> {
  final _placesService = PlacesService();
  // ignore: unused_field
  final _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0A1020),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: StreamBuilder<PlaceActivity>(
            stream: _placesService.streamPlaceActivity(widget.placeId),
            builder: (context, activitySnap) {
              final activity = activitySnap.data ??
                  const PlaceActivity(
                    storyCount: 0,
                    openConversations: 0,
                    intentCounts: {},
                  );
              final energy = activity.energy;

              return CustomScrollView(
                controller: scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Drag handle
                        Center(
                          child: Container(
                            margin: const EdgeInsets.only(top: 12, bottom: 4),
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A2840),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),

                        // Header
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: Row(
                            children: [
                              // Place emoji with energy glow
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: energy.color.withOpacity(0.12),
                                  border: Border.all(
                                    color: energy.color.withOpacity(0.4),
                                    width: 1.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    widget.placeEmoji,
                                    style: const TextStyle(fontSize: 26),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 14),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.placeName,
                                      style: GoogleFonts.cormorantGaramond(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: energy.color.withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: energy.color.withOpacity(0.4),
                                            ),
                                          ),
                                          child: Text(
                                            energy.label,
                                            style: TextStyle(
                                              color: energy.color,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              // Post story button
                              GestureDetector(
                                onTap: () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => CreatePlaceStoryPage(
                                        placeId: widget.placeId,
                                        placeName: widget.placeName,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFF8C42),
                                        Color(0xFFFF6B35),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFFF6B35)
                                            .withOpacity(0.3),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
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

                        const SizedBox(height: 16),

                        // Stats bar
                        if (activity.isActive)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: energy.color.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: energy.color.withOpacity(0.2),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _StatPill(
                                    emoji: '📖',
                                    value: '${activity.storyCount}',
                                    label: 'stories',
                                    color: energy.color,
                                  ),
                                  _Divider(),
                                  _StatPill(
                                    emoji: '💬',
                                    value: '${activity.openConversations}',
                                    label: 'open',
                                    color: const Color(0xFF4CC9F0),
                                  ),
                                  _Divider(),
                                  _StatPill(
                                    emoji: '👥',
                                    value: _activeCount(activity),
                                    label: 'active',
                                    color: const Color(0xFFE040A0),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        const SizedBox(height: 20),

                        // Top vibes section
                        _SectionHeader(
                          title: 'TOP VIBE',
                          color: const Color(0xFFE040A0),
                        ),

                        const SizedBox(height: 10),

                        _TopVibesSection(placeId: widget.placeId),

                        const SizedBox(height: 20),

                        // Live groups (places-linked, isLive only)
                        _LiveGroupsSection(
                          placeId: widget.placeId,
                          placeName: widget.placeName,
                          placeCategory: widget.placeCategory,
                        ),

                        // Intentions in this area (intent-based groups)
                        if (widget.placeLat != null && widget.placeLng != null)
                          _IntentionsHereSection(
                            placeLat: widget.placeLat!,
                            placeLng: widget.placeLng!,
                          ),

                        const SizedBox(height: 20),

                        // Stories section
                        _SectionHeader(
                          title: 'LIVE STORIES',
                          color: energy.color,
                        ),

                        const SizedBox(height: 10),
                      ],
                    ),
                  ),

                  // Stories list
                  _StoriesSliver(placeId: widget.placeId),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 40),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  String _activeCount(PlaceActivity activity) {
    final count = activity.storyCount + activity.openConversations;
    return '$count';
  }
}

// ── Top vibes section ─────────────────────────────────────────────────────────

class _TopVibesSection extends StatelessWidget {
  final String placeId;

  const _TopVibesSection({required this.placeId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('places')
          .doc(placeId)
          .collection('stories')
          .where('expiresAt', isGreaterThan: Timestamp.now())
          .limit(5)
          .snapshots(),
      builder: (context, snap) {
        final stories = snap.data?.docs ?? [];
        if (stories.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'No active users here yet',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
              ),
            ),
          );
        }

        // Get unique authors
        final seen = <String>{};
        final authors = <Map<String, dynamic>>[];
        for (final doc in stories) {
          final data = doc.data();
          final authorId = data['authorId']?.toString() ?? '';
          if (authorId.isNotEmpty && !seen.contains(authorId)) {
            seen.add(authorId);
            authors.add(data);
          }
        }

        return SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: authors.take(5).length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final data = authors[index];
              final name = (data['authorName'] ?? '?').toString();
              final authorId = (data['authorId'] ?? '').toString();

              return GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PublicProfilePage(
                        uid: authorId,
                        name: name,
                      ),
                    ),
                  );
                },
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFE040A0),
                            Color(0xFF7B5CFF),
                          ],
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF0A1020),
                        ),
                        child: VennAvatar(
                          name: name,
                          size: 48,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      name.split(' ').first,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ── Live groups section ───────────────────────────────────────────────────────

class _LiveGroupsSection extends StatelessWidget {
  final String placeId;
  final String placeName;
  final String placeCategory;

  const _LiveGroupsSection({
    required this.placeId,
    required this.placeName,
    required this.placeCategory,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('groups')
          .where('linkedPlaceId', isEqualTo: placeId)
          .where('isLive', isEqualTo: true)
          .where('expiresAt', isGreaterThan: Timestamp.now())
          .limit(3)
          .snapshots(),
      builder: (context, snap) {
        final groups = snap.data?.docs ?? [];
        if (groups.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(
              title: 'LIVE NOW',
              color: const Color(0xFFFF3366),
              showDot: true,
            ),
            const SizedBox(height: 10),
            ...groups.map((doc) {
              final data = doc.data();
              final name = (data['name'] ?? 'Group').toString();
              final memberCount =
                  List.from(data['memberIds'] ?? []).length;

              return GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => GroupChatPage(
                        groupId: doc.id,
                        groupName: name,
                      ),
                    ),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3366).withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFFF3366).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF3366).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('🔴',
                            style: TextStyle(fontSize: 14)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '$memberCount members active',
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF3366),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Join',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

// ── Stories sliver ────────────────────────────────────────────────────────────

class _StoriesSliver extends StatelessWidget {
  final String placeId;

  const _StoriesSliver({required this.placeId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('places')
          .doc(placeId)
          .collection('stories')
          .where('expiresAt', isGreaterThan: Timestamp.now())
          .orderBy('expiresAt', descending: true)
          .limit(10)
          .snapshots(),
      builder: (context, snap) {
        final stories = snap.data?.docs ?? [];

        if (stories.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D1420),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF1A2840),
                  ),
                ),
                child: const Column(
                  children: [
                    Text('📭', style: TextStyle(fontSize: 32)),
                    SizedBox(height: 10),
                    Text(
                      'No stories yet',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Be the first to post here',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final doc = stories[index];
              final data = doc.data();
              final authorName =
                  (data['authorName'] ?? 'Unknown').toString();
              final text = (data['text'] ?? '').toString();
              final intent = data['intent'] as String?;
              final joinable = data['joinable'] as String?;
              final expiresAt = data['expiresAt'] as Timestamp?;
              final hoursLeft = expiresAt == null
                  ? 0
                  : expiresAt
                      .toDate()
                      .difference(DateTime.now())
                      .inHours;
              final isOpenToJoin = joinable == 'openToJoin';

              return GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                },
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isOpenToJoin
                        ? const Color(0xFF06D6A0).withOpacity(0.06)
                        : const Color(0xFF0D1420),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isOpenToJoin
                          ? const Color(0xFF06D6A0).withOpacity(0.3)
                          : const Color(0xFF1A2840),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      VennAvatar(name: authorName, size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              authorName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (text.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                text,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                            if (intent != null || isOpenToJoin) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                children: [
                                  if (intent != null)
                                    _MiniTag(
                                      text: intent,
                                      color: const Color(0xFFFF8C42),
                                    ),
                                  if (isOpenToJoin)
                                    _MiniTag(
                                      text: '🙌 Open to join',
                                      color: const Color(0xFF06D6A0),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${hoursLeft}h',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  const Color(0xFF06D6A0).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF06D6A0)
                                    .withOpacity(0.3),
                              ),
                            ),
                            child: const Text(
                              'Reply',
                              style: TextStyle(
                                color: Color(0xFF06D6A0),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
            childCount: stories.length,
          ),
        );
      },
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color color;
  final bool showDot;

  const _SectionHeader({
    required this.title,
    required this.color,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color.withOpacity(0.8),
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String emoji;
  final String value;
  final String label;
  final Color color;

  const _StatPill({
    required this.emoji,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      color: const Color(0xFF1A2840),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniTag({
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Intentions in this area ──────────────────────────────────────────────────

/// Streams active intent-based groups and renders the ones whose lat/lng is
/// within ~200m of this place. Turns a place into "where the action is" —
/// not just stories, but live human goals tied to this spot.
class _IntentionsHereSection extends StatelessWidget {
  final double placeLat;
  final double placeLng;

  /// How wide a radius counts as "here". 200m feels right for a venue —
  /// covers the building + a bit of street, narrow enough to feel "this place".
  static const _radiusMeters = 200.0;

  const _IntentionsHereSection({
    required this.placeLat,
    required this.placeLng,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('groups')
          .where('expiresAt', isGreaterThan: Timestamp.now())
          .limit(50)
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        // Filter client-side by distance + must have categoryId (intent-based)
        final hits = <_IntentHit>[];
        for (final doc in docs) {
          final data = doc.data();
          final categoryId = (data['categoryId'] as String?) ?? '';
          if (categoryId.isEmpty) continue;
          final lat = (data['lat'] as num?)?.toDouble();
          final lng = (data['lng'] as num?)?.toDouble();
          if (lat == null || lng == null) continue;
          final distMeters = Geolocator.distanceBetween(
            placeLat,
            placeLng,
            lat,
            lng,
          );
          if (distMeters > _radiusMeters) continue;
          hits.add(_IntentHit(
            groupId: doc.id,
            data: data,
            distance: distMeters,
          ));
        }
        if (hits.isEmpty) return const SizedBox.shrink();

        hits.sort((a, b) => a.distance.compareTo(b.distance));

        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    const Text('🎯', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 6),
                    Text(
                      'INTENTIONS HERE',
                      style: TextStyle(
                        color: VennColors.green,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: VennColors.green.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${hits.length}',
                        style: const TextStyle(
                          color: VennColors.green,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ...hits.take(5).map((hit) {
                final data = hit.data;
                final name = (data['name'] ?? 'Group').toString();
                final intent = (data['intent'] as String?) ?? '';
                final categoryId = (data['categoryId'] ?? '').toString();
                final cat = intentCategoryById(categoryId);
                final emoji = cat?.emoji ?? '🎯';
                final memberCount =
                    (data['memberIds'] as List?)?.length ?? 0;

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => GroupChatPage(
                          groupId: hit.groupId,
                          groupName: name,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: VennColors.green.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: VennColors.green.withOpacity(0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(emoji, style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                intent.isNotEmpty ? intent : name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  height: 1.3,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${cat?.label ?? "Intention"} · $memberCount '
                                '${memberCount == 1 ? "person" : "people"} · ${hit.distance.round()}m',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppTheme.textMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _IntentHit {
  final String groupId;
  final Map<String, dynamic> data;
  final double distance;

  const _IntentHit({
    required this.groupId,
    required this.data,
    required this.distance,
  });
}
