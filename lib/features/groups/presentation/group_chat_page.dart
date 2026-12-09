import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/group_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/icebreaker_sheet.dart';
import '../../../core/widgets/rate_user_sheet.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../plans/presentation/plan_widgets.dart';

/// The chat for a plan (or an older group). It is a tool to get people to
/// the meetup, not a place to hang out: it opens when you join and closes
/// a day after the plan (`expiresAt`).
class GroupChatPage extends StatefulWidget {
  final String groupId;
  final String groupName;

  const GroupChatPage({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  State<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends State<GroupChatPage> {
  final _groupService = GroupService();
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _sending = false;
  bool _hasText = false;
  bool _joining = false;

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _groupStream =
      FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .snapshots();

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() {
      final has = _messageController.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    _messageController.clear();
    setState(() => _sending = true);

    try {
      await _groupService.sendMessage(groupId: widget.groupId, text: text);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Message didn't send. Try again.")),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openIcebreakers(String title, String place) async {
    final line = await IcebreakerSheet.show(
      context,
      planTitle: title,
      placeName: place,
    );
    if (line == null || !mounted) return;
    _messageController.text = line;
    _messageController.selection =
        TextSelection.collapsed(offset: line.length);
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      final result = await _groupService.joinPlan(widget.groupId);
      if (!mounted) return;
      if (result != GroupJoinResult.canJoin &&
          result != GroupJoinResult.alreadyMember) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't join right now.")),
        );
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _rateMembers() async {
    final contributors =
        await _groupService.getActiveContributors(widget.groupId);
    if (!mounted) return;
    if (contributors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nobody to tag from this plan.')),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _GroupRatingSheet(contributors: contributors),
    );
  }

  void _confirmLeave() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: VennColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Leave this plan?', style: VennType.display(size: 22)),
        content: Text(
          "Your spot opens up for someone else. Let the group know if "
          "you can't make it — it's kind.",
          style: VennType.body(size: 14.5, color: VennColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await _groupService.leaveGroup(widget.groupId);
              if (mounted) Navigator.of(context).pop();
            },
            style: TextButton.styleFrom(foregroundColor: VennColors.danger),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Color _senderColor(String senderId) {
    const colors = [
      VennColors.orange,
      VennColors.sky,
      VennColors.goldDeep,
      VennColors.leaf,
      VennColors.orangeDeep,
    ];
    return colors[senderId.hashCode.abs() % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VennColors.cream,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _groupStream,
        builder: (context, snap) {
          final data = snap.data?.data() ?? const <String, dynamic>{};
          final title = (data['name'] ?? widget.groupName).toString();
          final emoji = (data['activityEmoji'] ?? '✨').toString();
          final place = (data['placeName'] ?? '').toString();
          final start = GroupService.planStart(data);
          final expiresAt = (data['expiresAt'] as Timestamp?)?.toDate();
          final closed =
              expiresAt != null && expiresAt.isBefore(DateTime.now());
          final members = List<String>.from(data['memberIds'] ?? const []);
          final isMember = members.contains(myUid);
          final loaded = snap.hasData;

          return Column(
            children: [
              _Header(
                title: title,
                emoji: emoji,
                subtitle: [
                  if (data['eventStartAt'] != null) planTimeLabel(start),
                  '${members.length} going',
                ].join(' · '),
                onBack: () => Navigator.of(context).pop(),
                onInfo: () => PlanSheet.show(context, widget.groupId),
                onLeave: isMember && !closed ? _confirmLeave : null,
              ),
              if (loaded && isMember)
                _MeetBanner(
                  closed: closed,
                  place: place,
                  when: data['eventStartAt'] != null
                      ? planTimeLabel(start)
                      : null,
                ),
              Expanded(
                child: !loaded
                    ? const Center(child: CircularProgressIndicator())
                    : !isMember
                        ? _JoinGate(
                            title: title,
                            emoji: emoji,
                            place: place,
                            when: data['eventStartAt'] != null
                                ? planTimeLabel(start)
                                : null,
                            full: GroupService.isFull(data),
                            closed: closed,
                            joining: _joining,
                            onJoin: _join,
                          )
                        : _messages(title, place),
              ),
              if (loaded && isMember)
                closed
                    ? _ClosedBar(onRate: _rateMembers)
                    : _inputBar(title, place),
            ],
          );
        },
      ),
    );
  }

  Widget _messages(String title, String place) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      key: const ValueKey('messages'),
      stream: _groupService.streamMessages(widget.groupId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('👋', style: TextStyle(fontSize: 44)),
                  const SizedBox(height: 12),
                  Text('Say hi first', style: VennType.display(size: 24)),
                  const SizedBox(height: 6),
                  Text(
                    "Someone has to. A quick hello makes meeting up way "
                    "less awkward.",
                    textAlign: TextAlign.center,
                    style: VennType.body(
                        size: 14.5,
                        height: 1.4,
                        color: VennColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => _openIcebreakers(title, place),
                    icon: const Text('💡'),
                    label: const Text('Need an icebreaker?'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: VennColors.ink,
                      side: const BorderSide(color: VennColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        _scrollToBottom();

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final senderId = data['senderId']?.toString() ?? '';
            final senderName = data['senderName']?.toString() ?? 'Someone';
            final text = data['text']?.toString() ?? '';
            final time = _formatTime(data['createdAt'] as Timestamp?);
            final isMine = senderId == myUid;
            final showName = !isMine &&
                (index == 0 || docs[index - 1].data()['senderId'] != senderId);
            final nextIsSame = index < docs.length - 1 &&
                docs[index + 1].data()['senderId'] == senderId;

            return Padding(
              padding: EdgeInsets.only(
                bottom: nextIsSame ? 3 : 10,
                left: isMine ? 60 : 0,
                right: isMine ? 0 : 60,
              ),
              child: Column(
                crossAxisAlignment:
                    isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (showName)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 4),
                      child: Text(
                        senderName,
                        style: VennType.body(
                          size: 12,
                          weight: FontWeight.w700,
                          color: _senderColor(senderId),
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 15, vertical: 10),
                    decoration: BoxDecoration(
                      color: isMine ? VennColors.orange : VennColors.surface,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(20),
                        topRight: const Radius.circular(20),
                        bottomLeft: Radius.circular(isMine ? 20 : 6),
                        bottomRight: Radius.circular(isMine ? 6 : 20),
                      ),
                      border: isMine
                          ? null
                          : Border.all(color: VennColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          text,
                          style: VennType.body(
                            size: 15,
                            height: 1.35,
                            color: isMine
                                ? VennColors.onAccent
                                : VennColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          time,
                          style: VennType.body(
                            size: 10.5,
                            color: isMine
                                ? VennColors.onAccent.withOpacity(0.75)
                                : VennColors.textDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _inputBar(String title, String place) {
    return Container(
      decoration: const BoxDecoration(
        color: VennColors.cream,
        border: Border(top: BorderSide(color: VennColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: () => _openIcebreakers(title, place),
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: VennColors.sunTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text('💡', style: TextStyle(fontSize: 20)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 120),
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: _hasText
                          ? VennColors.orange.withOpacity(0.5)
                          : VennColors.border,
                    ),
                  ),
                  child: TextField(
                    controller: _messageController,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    style: VennType.body(size: 15),
                    decoration: InputDecoration(
                      hintText: 'Message the group…',
                      hintStyle:
                          VennType.body(size: 15, color: VennColors.textDim),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _hasText && !_sending ? _send : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: _hasText ? VennColors.orange : VennColors.surfaceUp,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.arrow_upward_rounded,
                    color: _hasText ? VennColors.onAccent : VennColors.textDim,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Pieces ───────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final String title;
  final String emoji;
  final String subtitle;
  final VoidCallback onBack;
  final VoidCallback onInfo;
  final VoidCallback? onLeave;

  const _Header({
    required this.title,
    required this.emoji,
    required this.subtitle,
    required this.onBack,
    required this.onInfo,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: VennColors.cream,
        border: Border(bottom: BorderSide(color: VennColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
          child: Row(
            children: [
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: onInfo,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: VennColors.orangeTint,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child:
                            Text(emoji, style: const TextStyle(fontSize: 22)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VennType.display(size: 17),
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VennType.body(
                                  size: 12.5, color: VennColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onLeave != null)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz_rounded),
                  color: VennColors.surface,
                  onSelected: (v) {
                    if (v == 'info') onInfo();
                    if (v == 'leave') onLeave!();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'info', child: Text('Plan details')),
                    PopupMenuItem(value: 'leave', child: Text('Leave plan')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MeetBanner extends StatelessWidget {
  final bool closed;
  final String place;
  final String? when;

  const _MeetBanner({
    required this.closed,
    required this.place,
    required this.when,
  });

  @override
  Widget build(BuildContext context) {
    final text = closed
        ? 'This plan is over. The chat is closed — hope it was a good one.'
        : [
            if (place.isNotEmpty) 'Meet at $place',
            if (when != null) when!,
          ].join(' · ');
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: closed ? VennColors.surfaceUp : VennColors.skyTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(closed ? '🌙' : '📍', style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              closed ? text : '$text\nChat closes a day after the plan.',
              style: VennType.body(
                size: 13,
                height: 1.35,
                weight: FontWeight.w600,
                color: closed ? VennColors.textSecondary : VennColors.blueDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JoinGate extends StatelessWidget {
  final String title;
  final String emoji;
  final String place;
  final String? when;
  final bool full;
  final bool closed;
  final bool joining;
  final VoidCallback onJoin;

  const _JoinGate({
    required this.title,
    required this.emoji,
    required this.place,
    required this.when,
    required this.full,
    required this.closed,
    required this.joining,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final canJoin = !full && !closed;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: VennColors.orangeTint,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 40)),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: VennType.display(size: 26, height: 1.1)),
            const SizedBox(height: 8),
            Text(
              [if (when != null) when!, if (place.isNotEmpty) place]
                  .join(' · '),
              textAlign: TextAlign.center,
              style: VennType.body(size: 15, color: VennColors.textSecondary),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: canJoin && !joining ? onJoin : null,
                style: ElevatedButton.styleFrom(
                  disabledBackgroundColor: VennColors.surfaceHigh,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
                child: Text(
                  closed
                      ? 'This plan is over'
                      : full
                          ? 'This plan is full'
                          : joining
                              ? 'Joining…'
                              : "I'm in",
                  style: VennType.body(
                    size: 16,
                    weight: FontWeight.w700,
                    color:
                        canJoin ? VennColors.onAccent : VennColors.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Join to see the chat and say hi to the group.',
              style: VennType.body(size: 13, color: VennColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClosedBar extends StatelessWidget {
  final VoidCallback onRate;

  const _ClosedBar({required this.onRate});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: VennColors.cream,
        border: Border(top: BorderSide(color: VennColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: onRate,
              style: ElevatedButton.styleFrom(
                backgroundColor: VennColors.ink,
                foregroundColor: VennColors.cream,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
              ),
              child: Text(
                'Leave vibe tags for the people you met',
                style: VennType.body(
                    size: 15, weight: FontWeight.w700, color: VennColors.cream),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Vibe tags for the people you met ──────────────────────────────────────────

class _GroupRatingSheet extends StatefulWidget {
  final List<Map<String, dynamic>> contributors;

  const _GroupRatingSheet({required this.contributors});

  @override
  State<_GroupRatingSheet> createState() => _GroupRatingSheetState();
}

class _GroupRatingSheetState extends State<_GroupRatingSheet> {
  int _currentIndex = 0;
  bool _done = false;

  void _next() {
    if (_currentIndex < widget.contributors.length - 1) {
      setState(() => _currentIndex++);
    } else {
      setState(() => _done = true);
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    if (_done) {
      return Container(
        decoration: const BoxDecoration(
          color: VennColors.cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(40, 40, 40, 40 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🧡', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text('Thanks!', style: VennType.display(size: 26)),
            const SizedBox(height: 6),
            Text(
              'Tags help people find good company.',
              style: VennType.body(size: 14, color: VennColors.textMuted),
            ),
          ],
        ),
      );
    }

    final contributor = widget.contributors[_currentIndex];
    final uid = contributor['uid'].toString();
    final name = contributor['name'].toString();

    return Container(
      decoration: const BoxDecoration(
        color: VennColors.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(24, 14, 24, 28 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: VennColors.borderLight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text('How was it?', style: VennType.display(size: 24)),
              const Spacer(),
              Text(
                '${_currentIndex + 1}/${widget.contributors.length}',
                style: VennType.body(size: 13, color: VennColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VennColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: VennColors.border),
            ),
            child: Row(
              children: [
                VennAvatar(name: name, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(name,
                      style: VennType.body(size: 16, weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                RateUserSheet.show(
                  context,
                  targetUid: uid,
                  targetName: name,
                  ratingContext: 'group',
                ).then((_) => _next());
              },
              child: Text('Tag ${name.split(' ').first}'),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _next,
            style: TextButton.styleFrom(foregroundColor: VennColors.textMuted),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
  }
}
