import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/services/events_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../groups/presentation/group_chat_page.dart';
import '../../profile/presentation/public_profile_page.dart';

class EventDetailPage extends StatefulWidget {
  final VennEvent event;

  const EventDetailPage({super.key, required this.event});

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  final _eventsService = EventsService();
  EventInterest _myInterest = EventInterest.none;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadMyInterest();
  }

  Future<void> _loadMyInterest() async {
    final interest = await _eventsService.getMyInterest(widget.event.id);
    if (mounted) setState(() => _myInterest = interest);
  }

  Future<void> _markInterest(EventInterest interest) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _loading = true;
      _myInterest = interest;
    });
    await _eventsService.markInterest(
        eventId: widget.event.id, interest: interest);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: CustomScrollView(
        slivers: [
          // Hero image app bar
          SliverAppBar(
            expandedHeight: 240,
            backgroundColor: AppTheme.background,
            pinned: true,
            leading: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_back_ios_rounded,
                  color: VennColors.onAccent,
                  size: 18,
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: widget.event.imageUrl.isNotEmpty
                  ? Image.network(
                      widget.event.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _EmojiPlaceholder(
                          emoji: widget.event.emoji),
                    )
                  : _EmojiPlaceholder(emoji: widget.event.emoji),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    widget.event.title,
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Info chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoChip(
                        icon: Icons.calendar_today_rounded,
                        label: widget.event.dateLabel,
                        color: VennColors.green,
                      ),
                      _InfoChip(
                        icon: Icons.location_on_rounded,
                        label: '${widget.event.city}, ${widget.event.country}',
                        color: VennColors.teal,
                      ),
                      _InfoChip(
                        icon: Icons.account_balance_rounded,
                        label: widget.event.venueName,
                        color: AppTheme.textMuted,
                      ),
                      _InfoChip(
                        icon: Icons.category_rounded,
                        label: '${widget.event.emoji} ${widget.event.category}',
                        color: AppTheme.textMuted,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Interest buttons
                  Row(
                    children: [
                      Expanded(
                        child: _InterestButton(
                          icon: _myInterest == EventInterest.interested
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          label: 'Interested',
                          active: _myInterest == EventInterest.interested,
                          activeGradient: null,
                          activeColor: VennColors.green,
                          loading: _loading,
                          onTap: () => _markInterest(
                            _myInterest == EventInterest.interested
                                ? EventInterest.none
                                : EventInterest.interested,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _InterestButton(
                          icon: Icons.check_circle_rounded,
                          label: "I'm Going",
                          active: _myInterest == EventInterest.going,
                          activeGradient: const LinearGradient(
                            colors: [VennColors.greenDeep, VennColors.green],
                          ),
                          activeColor: VennColors.onAccent,
                          loading: _loading,
                          onTap: () => _markInterest(
                            _myInterest == EventInterest.going
                                ? EventInterest.none
                                : EventInterest.going,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _InterestButton(
                          icon: Icons.not_interested_rounded,
                          label: 'Not for me',
                          active: _myInterest == EventInterest.notInterested,
                          activeGradient: null,
                          activeColor: AppTheme.textMuted,
                          loading: _loading,
                          onTap: () => _markInterest(
                            _myInterest == EventInterest.notInterested
                                ? EventInterest.none
                                : EventInterest.notInterested,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Group section (live stream)
                  StreamBuilder<Map<String, dynamic>?>(
                    stream: _eventsService.streamEvent(widget.event.id),
                    builder: (context, snap) {
                      final data = snap.data;
                      final groupId = data?['vennGroupId'] as String?;
                      final interested =
                          (data?['interestedCount'] as num?)?.toInt() ?? 0;
                      final going =
                          (data?['goingCount'] as num?)?.toInt() ?? 0;

                      if (groupId != null) {
                        return _GroupSection(
                          groupId: groupId,
                          eventTitle: widget.event.title,
                          total: interested + going,
                        );
                      }
                      return _GroupProgress(total: interested + going);
                    },
                  ),

                  const SizedBox(height: 24),

                  // Who's going
                  const Text(
                    'WHO IS GOING',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _InterestedUsers(eventId: widget.event.id),

                  const SizedBox(height: 24),

                  // View on source
                  if (widget.event.sourceUrl.isNotEmpty &&
                      widget.event.source == 'Ticketmaster')
                    GestureDetector(
                      onTap: () =>
                          launchUrl(Uri.parse(widget.event.sourceUrl)),
                      child: Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          color: VennColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: VennColors.border),
                        ),
                        child: const Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.open_in_new_rounded,
                                  color: AppTheme.textMuted, size: 16),
                              SizedBox(width: 8),
                              Text(
                                'View on Ticketmaster',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Group section (group exists) ──────────────────────────────────────────────

class _GroupSection extends StatelessWidget {
  final String groupId;
  final String eventTitle;
  final int total;

  const _GroupSection({
    required this.groupId,
    required this.eventTitle,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VennColors.green.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VennColors.green.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: VennColors.green,
                  boxShadow: [
                    BoxShadow(
                      color: VennColors.green.withOpacity(0.5),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Event group active',
                style: TextStyle(
                  color: VennColors.green,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '$total people',
                style: const TextStyle(
                    color: AppTheme.textMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'A group has been created for this event. Join and connect with people going.',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => GroupChatPage(
                  groupId: groupId,
                  groupName: eventTitle,
                ),
              ),
            ),
            child: Container(
              width: double.infinity,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [VennColors.greenDeep, VennColors.green],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: VennColors.green.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Text(
                  'Join Event Group',
                  style: TextStyle(
                    color: VennColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Group progress (group not yet created) ────────────────────────────────────

class _GroupProgress extends StatelessWidget {
  final int total;

  const _GroupProgress({required this.total});

  @override
  Widget build(BuildContext context) {
    final needed = (3 - total).clamp(0, 3);
    final progress = (total / 3).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VennColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VennColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Group', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Event group',
                  style: TextStyle(
                    color: VennColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$total / 3',
                style: TextStyle(
                  color: total >= 3 ? VennColors.green : AppTheme.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: VennColors.border,
              valueColor: const AlwaysStoppedAnimation(VennColors.green),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            needed > 0
                ? '$needed more ${needed == 1 ? 'person' : 'people'} needed to create the group'
                : 'Creating group...',
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Interested users row ──────────────────────────────────────────────────────

class _InterestedUsers extends StatelessWidget {
  final String eventId;

  const _InterestedUsers({required this.eventId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: EventsService().streamInterestedUsers(eventId),
      builder: (context, snap) {
        final users = snap.data ?? [];
        if (users.isEmpty) {
          return const Text(
            'Be the first to mark interest',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          );
        }
        return SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: users.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final user = users[index];
              final uid = user['uid']?.toString() ?? '';
              final isGoing = user['status'] == 'going';
              return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .get(),
                builder: (context, snap) {
                  final name = snap.data?.data()?['name'] ?? '?';
                  return GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PublicProfilePage(uid: uid, name: name),
                      ),
                    ),
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: isGoing
                                      ? [VennColors.green, VennColors.teal]
                                      : [VennColors.border, VennColors.border],
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: VennColors.surface,
                                ),
                                child: VennAvatar(name: name, size: 44),
                              ),
                            ),
                            if (isGoing)
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: VennColors.green,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: VennColors.surface,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    color: VennColors.onAccent,
                                    size: 9,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          name.split(' ').first,
                          style: const TextStyle(
                              color: AppTheme.textMuted, fontSize: 10),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

// ── Info chip ─────────────────────────────────────────────────────────────────

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Emoji placeholder ─────────────────────────────────────────────────────────

class _EmojiPlaceholder extends StatelessWidget {
  final String emoji;

  const _EmojiPlaceholder({required this.emoji});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: VennColors.surfaceUp,
      child: Center(
        child: Text(emoji, style: const TextStyle(fontSize: 60)),
      ),
    );
  }
}

// ── Interest button ───────────────────────────────────────────────────────────

class _InterestButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final LinearGradient? activeGradient;
  final Color activeColor;
  final bool loading;
  final VoidCallback onTap;

  const _InterestButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeGradient,
    required this.activeColor,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 48,
        decoration: BoxDecoration(
          gradient: active ? activeGradient : null,
          color: active && activeGradient != null
              ? null
              : active
                  ? activeColor.withOpacity(0.12)
                  : VennColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? (activeGradient != null
                    ? Colors.transparent
                    : activeColor.withOpacity(0.6))
                : VennColors.border,
            width: active ? 1.5 : 1,
          ),
          boxShadow: active && activeGradient != null
              ? [
                  BoxShadow(
                    color: VennColors.green.withOpacity(0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: active
                    ? (activeGradient != null ? VennColors.textPrimary : activeColor)
                    : AppTheme.textMuted,
                size: 16,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: active
                      ? (activeGradient != null ? VennColors.textPrimary : activeColor)
                      : AppTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
