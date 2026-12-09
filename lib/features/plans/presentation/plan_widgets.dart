import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/group_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../groups/presentation/group_chat_page.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today", "Tomorrow", "Sat 14 Dec".
String planDayLabel(DateTime start) {
  final now = DateTime.now();
  if (_sameDay(start, now)) return 'Today';
  if (_sameDay(start, now.add(const Duration(days: 1)))) return 'Tomorrow';
  return '${_weekdays[start.weekday - 1]} ${start.day} ${_months[start.month - 1]}';
}

/// "Today · 18:30", or "Happening now" while it's on.
String planTimeLabel(DateTime start) {
  final now = DateTime.now();
  final diff = start.difference(now);
  if (diff.isNegative && diff.inHours > -3) return 'Happening now';
  if (!diff.isNegative && diff.inMinutes < 60) {
    return 'In ${diff.inMinutes.clamp(1, 59)} min';
  }
  return '${planDayLabel(start)} · ${_hhmm(start)}';
}

/// Which bucket a plan goes into on the Plans screen.
String planSection(DateTime start) {
  final now = DateTime.now();
  if (start.isBefore(now) || _sameDay(start, now)) return 'Today';
  if (_sameDay(start, now.add(const Duration(days: 1)))) return 'Tomorrow';
  if (start.difference(now).inDays < 7) return 'This week';
  return 'Later';
}

/// Overlapping initials for the people going.
class AvatarStack extends StatelessWidget {
  final List<String> names;
  final double size;
  final int max;

  const AvatarStack({
    super.key,
    required this.names,
    this.size = 28,
    this.max = 4,
  });

  static const _tints = [
    VennColors.orangeTint,
    VennColors.skyTint,
    VennColors.sunTint,
    VennColors.leafTint,
  ];

  @override
  Widget build(BuildContext context) {
    final shown = names.take(max).toList();
    final extra = names.length - shown.length;
    final count = shown.length + (extra > 0 ? 1 : 0);
    if (count == 0) return const SizedBox.shrink();
    final overlap = size * 0.32;
    return SizedBox(
      height: size,
      width: size + (count - 1) * (size - overlap),
      child: Stack(
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: i * (size - overlap),
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < shown.length
                      ? _tints[i % _tints.length]
                      : VennColors.ink,
                  border: Border.all(color: VennColors.surface, width: 2),
                ),
                child: Text(
                  i < shown.length
                      ? (shown[i].trim().isEmpty
                          ? '?'
                          : shown[i].trim()[0].toUpperCase())
                      : '+$extra',
                  style: VennType.body(
                    size: size * 0.4,
                    weight: FontWeight.w700,
                    color: i < shown.length
                        ? VennColors.ink
                        : VennColors.cream,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<String> planMemberNames(Map<String, dynamic> data) {
  final ids = List<String>.from(data['memberIds'] ?? const []);
  final names = Map<String, dynamic>.from(data['memberNames'] ?? const {});
  return ids.map((id) => (names[id] ?? '').toString()).toList();
}

/// A plan in the feed: what, where, when, who's going, and a join button.
class PlanCard extends StatelessWidget {
  final DocumentSnapshot<Map<String, dynamic>> doc;

  const PlanCard({super.key, required this.doc});

  @override
  Widget build(BuildContext context) {
    final data = doc.data() ?? const <String, dynamic>{};
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final title = (data['name'] ?? 'Plan').toString();
    final emoji = (data['activityEmoji'] ?? '✨').toString();
    final place = (data['placeName'] ?? '').toString();
    final start = GroupService.planStart(data);
    final going = GroupService.memberCount(data);
    final max = GroupService.maxMembersOf(data);
    final isMember =
        List<String>.from(data['memberIds'] ?? const []).contains(myUid);
    final full = GroupService.isFull(data);
    final spotsLeft = max == null ? null : (max - going).clamp(0, max);

    return GestureDetector(
      onTap: () => PlanSheet.show(context, doc.id),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: VennColors.border),
          boxShadow: [
            BoxShadow(
              color: VennColors.ink.withOpacity(0.04),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: VennColors.orangeTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 26)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        planTimeLabel(start).toUpperCase(),
                        style: VennType.body(
                          size: 11.5,
                          weight: FontWeight.w700,
                          color: VennColors.orange,
                        ).copyWith(letterSpacing: 0.6),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: VennType.display(size: 19, height: 1.15),
                      ),
                      if (place.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(Icons.place_rounded,
                                size: 15, color: VennColors.textMuted),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                place,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VennType.body(
                                    size: 13.5, color: VennColors.textMuted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                AvatarStack(names: planMemberNames(data)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    full
                        ? 'Full · $going going'
                        : spotsLeft == null
                            ? '$going going'
                            : '$going going · $spotsLeft ${spotsLeft == 1 ? 'spot' : 'spots'} left',
                    style: VennType.body(
                      size: 13,
                      weight: FontWeight.w600,
                      color: VennColors.textSecondary,
                    ),
                  ),
                ),
                _JoinPill(
                  groupId: doc.id,
                  title: title,
                  isMember: isMember,
                  full: full,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JoinPill extends StatefulWidget {
  final String groupId;
  final String title;
  final bool isMember;
  final bool full;

  const _JoinPill({
    required this.groupId,
    required this.title,
    required this.isMember,
    required this.full,
  });

  @override
  State<_JoinPill> createState() => _JoinPillState();
}

class _JoinPillState extends State<_JoinPill> {
  bool _busy = false;

  Future<void> _join() async {
    setState(() => _busy = true);
    final ok = await joinPlanAndOpenChat(context, widget.groupId, widget.title);
    if (mounted && !ok) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isMember) {
      return _pill(
        label: "You're in",
        icon: Icons.check_rounded,
        bg: VennColors.leafTint,
        fg: VennColors.leaf,
        onTap: () => openPlanChat(context, widget.groupId, widget.title),
      );
    }
    if (widget.full) {
      return _pill(
        label: 'Full',
        bg: VennColors.surfaceUp,
        fg: VennColors.textMuted,
      );
    }
    return _pill(
      label: _busy ? '...' : "I'm in",
      bg: VennColors.orange,
      fg: VennColors.onAccent,
      onTap: _busy ? null : _join,
    );
  }

  Widget _pill({
    required String label,
    required Color bg,
    required Color fg,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: VennType.body(
                  size: 14, weight: FontWeight.w700, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

void openPlanChat(BuildContext context, String groupId, String title) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => GroupChatPage(groupId: groupId, groupName: title),
    ),
  );
}

/// Joins the plan, then opens its chat. Returns false if joining failed.
Future<bool> joinPlanAndOpenChat(
    BuildContext context, String groupId, String title) async {
  HapticFeedback.mediumImpact();
  try {
    final result = await GroupService().joinPlan(groupId);
    if (!context.mounted) return false;
    if (result == GroupJoinResult.canJoin ||
        result == GroupJoinResult.alreadyMember) {
      openPlanChat(context, groupId, title);
      return true;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't join right now. Try again.")),
      );
    }
  }
  return false;
}

/// Full details of a plan, with who's going and the join button.
class PlanSheet extends StatelessWidget {
  final String groupId;

  const PlanSheet({super.key, required this.groupId});

  static Future<void> show(BuildContext context, String groupId) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PlanSheet(groupId: groupId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('groups')
          .doc(groupId)
          .snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data();
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: VennColors.cream,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.fromLTRB(
              20, 12, 20, MediaQuery.of(context).padding.bottom + 20),
          child: data == null
              ? const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                )
              : _content(context, data, myUid),
        );
      },
    );
  }

  Widget _content(
      BuildContext context, Map<String, dynamic> data, String myUid) {
    final title = (data['name'] ?? 'Plan').toString();
    final emoji = (data['activityEmoji'] ?? '✨').toString();
    final category = (data['activityType'] ?? '').toString();
    final note = (data['description'] ?? '').toString();
    final place = (data['placeName'] ?? '').toString();
    final host = (data['creatorName'] ?? '').toString();
    final start = GroupService.planStart(data);
    final going = GroupService.memberCount(data);
    final max = GroupService.maxMembersOf(data);
    final names = planMemberNames(data);
    final isMember =
        List<String>.from(data['memberIds'] ?? const []).contains(myUid);
    final full = GroupService.isFull(data);

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: VennColors.orangeTint,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 30)),
              ),
              const SizedBox(width: 14),
              if (category.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: VennColors.border),
                  ),
                  child: Text(category,
                      style: VennType.body(
                          size: 13, weight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(title, style: VennType.display(size: 28, height: 1.1)),
          if (host.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Started by $host',
                style: VennType.body(size: 14, color: VennColors.textMuted)),
          ],
          const SizedBox(height: 18),
          _infoRow(Icons.schedule_rounded, planTimeLabel(start)),
          if (place.isNotEmpty) _infoRow(Icons.place_rounded, place),
          _infoRow(
            Icons.group_rounded,
            max == null ? '$going going' : '$going of $max going',
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VennColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: VennColors.border),
              ),
              child: Text(note, style: VennType.body(size: 15, height: 1.4)),
            ),
          ],
          const SizedBox(height: 18),
          Text("WHO'S GOING",
              style: VennType.body(
                size: 12,
                weight: FontWeight.w700,
                color: VennColors.textMuted,
              ).copyWith(letterSpacing: 0.8)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in names)
                Container(
                  padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: VennColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AvatarStack(names: [n], size: 24, max: 1),
                      const SizedBox(width: 6),
                      Text(n.isEmpty ? 'Someone' : n.split(' ').first,
                          style: VennType.body(
                              size: 13.5, weight: FontWeight.w600)),
                    ],
                  ),
                ),
              if (max != null)
                for (var i = going; i < max; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: VennColors.borderLight,
                          style: BorderStyle.solid),
                    ),
                    child: Text('Open spot',
                        style: VennType.body(
                            size: 13, color: VennColors.textDim)),
                  ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: full && !isMember
                  ? null
                  : () async {
                      if (isMember) {
                        Navigator.of(context).pop();
                        openPlanChat(context, groupId, title);
                        return;
                      }
                      await joinPlanAndOpenChat(context, groupId, title);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isMember ? VennColors.ink : VennColors.orange,
                foregroundColor:
                    isMember ? VennColors.cream : VennColors.onAccent,
                disabledBackgroundColor: VennColors.surfaceHigh,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                isMember
                    ? 'Open plan chat'
                    : full
                        ? 'This plan is full'
                        : "I'm in — count me in",
                style: VennType.body(
                  size: 16,
                  weight: FontWeight.w700,
                  color: isMember
                      ? VennColors.cream
                      : full
                          ? VennColors.textMuted
                          : VennColors.onAccent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'The chat opens when you join and closes a day after the plan.',
              textAlign: TextAlign.center,
              style: VennType.body(size: 12.5, color: VennColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: VennColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: VennColors.border),
            ),
            child: Icon(icon, size: 18, color: VennColors.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: VennType.body(size: 15, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
