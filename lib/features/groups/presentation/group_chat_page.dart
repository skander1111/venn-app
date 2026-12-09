import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/live_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/rate_user_sheet.dart';
import '../../../core/widgets/venn_avatar.dart';
import 'group_live_page.dart';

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
  final _liveService = LiveService();
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _sending = false;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() {
      setState(() => _hasText = _messageController.text.trim().isNotEmpty);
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

  Future<void> _leaveAndPromptRatings() async {
    final contributors =
        await _groupService.getActiveContributors(widget.groupId);
    if (!mounted) return;
    await _groupService.leaveGroup(widget.groupId);
    if (!mounted) return;
    if (contributors.isNotEmpty) {
      await _showGroupRatingSheet(contributors);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _showGroupRatingSheet(
      List<Map<String, dynamic>> contributors) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _GroupRatingSheet(contributors: contributors),
    );
  }

  void _showLeaveDialog() {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF1E3A50)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Leave group?',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'You can rate the members before leaving.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  _leaveAndPromptRatings();
                },
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF06D6A0), Color(0xFF4CC9F0)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: Text(
                      'Leave + Rate members',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () async {
                  Navigator.of(context).pop();
                  await _groupService.leaveGroup(widget.groupId);
                  if (mounted) Navigator.of(context).pop();
                },
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF1E3A50)),
                  ),
                  child: const Center(
                    child: Text(
                      'Just leave',
                      style: TextStyle(
                        color: AppTheme.textMuted,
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

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    _messageController.clear();
    setState(() => _sending = true);

    try {
      await _groupService.sendMessage(
        groupId: widget.groupId,
        text: text,
      );
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Send failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  bool _showSenderName(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, int index) {
    if (index == 0) return true;
    return docs[index].data()['senderId'] !=
        docs[index - 1].data()['senderId'];
  }

  // Gold color per sender (consistent)
  Color _senderColor(String senderId) {
    final colors = [
      const Color(0xFFE8426A),
      const Color(0xFFD4A853),
      const Color(0xFF7B61FF),
      const Color(0xFF22C55E),
      const Color(0xFF3B82F6),
    ];
    return colors[senderId.hashCode.abs() % colors.length];
  }

  void _openLive({required bool asHost}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GroupLivePage(
        groupId: widget.groupId,
        groupName: widget.groupName,
        isHost: asHost,
      ),
    ));
  }

  void _showLiveOptions(Map<String, dynamic>? liveSession) {
    final isHost = liveSession?['hostUid'] == myUid;
    final hasLive = liveSession != null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0D1420),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Color(0xFF1A2840))),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF1A2840),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            if (hasLive) ...[
              // Join existing stream
              _liveOptionBtn(
                icon: Icons.live_tv_rounded,
                label: 'Watch live stream',
                sub: 'Hosted by ${liveSession!['hostName']}',
                color: const Color(0xFF06D6A0),
                onTap: () {
                  Navigator.of(context).pop();
                  _openLive(asHost: false);
                },
              ),
              if (isHost) ...[
                const SizedBox(height: 10),
                _liveOptionBtn(
                  icon: Icons.call_end_rounded,
                  label: 'End live stream',
                  sub: 'Stop your current stream',
                  color: const Color(0xFFEF4565),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await _liveService.endLiveSession(widget.groupId);
                  },
                ),
              ],
            ] else ...[
              _liveOptionBtn(
                icon: Icons.videocam_rounded,
                label: 'Go live',
                sub: 'Start a live video for this group',
                color: const Color(0xFFEF4565),
                onTap: () {
                  Navigator.of(context).pop();
                  _openLive(asHost: true);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _liveOptionBtn({
    required IconData icon,
    required String label,
    required String sub,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(sub,
                      style: const TextStyle(
                          color: AppTheme.textMuted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: _liveService.streamLiveSession(widget.groupId),
        builder: (context, liveSnap) {
          final liveSession = liveSnap.data;
          return Column(
        children: [
          // Header
          Container(
            decoration: BoxDecoration(
              color: AppTheme.background,
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFF2A2A45).withOpacity(0.6),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF2A2A45)),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // Group avatar
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.gold, Color(0xFFB8860B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.gold.withOpacity(0.3),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          widget.groupName.isNotEmpty
                              ? widget.groupName[0].toUpperCase()
                              : '#',
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.groupName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            'Group · expires in 6h',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Live button
                    GestureDetector(
                      onTap: () => _showLiveOptions(liveSession),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: liveSession != null
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFFEF4565),
                                    Color(0xFFB5195E)
                                  ],
                                )
                              : null,
                          color: liveSession != null
                              ? null
                              : const Color(0xFF1A2840),
                          borderRadius: BorderRadius.circular(10),
                          border: liveSession != null
                              ? null
                              : Border.all(
                                  color: const Color(0xFF243552)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              liveSession != null
                                  ? Icons.live_tv_rounded
                                  : Icons.videocam_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              liveSession != null ? 'LIVE' : 'Live',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: _showLeaveDialog,
                      icon: const Icon(
                        Icons.exit_to_app_rounded,
                        color: AppTheme.textMuted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Live session banner
          if (liveSession != null)
            GestureDetector(
              onTap: () => _openLive(asHost: liveSession['hostUid'] == myUid),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFEF4565), Color(0xFFB5195E)],
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.circle,
                        color: Colors.white, size: 8),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${liveSession['hostName']} is live — tap to watch',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded,
                        color: Colors.white70, size: 13),
                  ],
                ),
              ),
            ),

          // Messages
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _groupService.streamMessages(widget.groupId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.rose,
                      strokeWidth: 2,
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppTheme.gold, Color(0xFFB8860B)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.gold.withOpacity(0.3),
                                blurRadius: 20,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.group_rounded,
                            color: Colors.black87,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Start the conversation',
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Say hello to ${widget.groupName}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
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
                    final senderName =
                        data['senderName']?.toString() ?? 'Unknown';
                    final text = data['text']?.toString() ?? '';
                    final time =
                        _formatTime(data['createdAt'] as Timestamp?);
                    final isMine = senderId == myUid;
                    final showName = !isMine && _showSenderName(docs, index);
                    final senderColor = _senderColor(senderId);

                    final nextIsSame = index < docs.length - 1 &&
                        docs[index + 1].data()['senderId'] == senderId;

                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: nextIsSame ? 3 : 10,
                        left: isMine ? 60 : 0,
                        right: isMine ? 0 : 60,
                      ),
                      child: Column(
                        crossAxisAlignment: isMine
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          // Sender name
                          if (showName)
                            Padding(
                              padding:
                                  const EdgeInsets.only(left: 4, bottom: 4),
                              child: Text(
                                senderName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: senderColor,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),

                          // Bubble
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              gradient: isMine
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xFFE8426A),
                                        Color(0xFFB5195E),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    )
                                  : null,
                              color: isMine ? null : AppTheme.surface,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(18),
                                topRight: const Radius.circular(18),
                                bottomLeft:
                                    Radius.circular(isMine ? 18 : 4),
                                bottomRight:
                                    Radius.circular(isMine ? 4 : 18),
                              ),
                              border: isMine
                                  ? null
                                  : Border.all(
                                      color: const Color(0xFF2A2A45),
                                    ),
                              boxShadow: isMine
                                  ? [
                                      BoxShadow(
                                        color: AppTheme.rose
                                            .withOpacity(0.2),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  text,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: Colors.white,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  time,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isMine
                                        ? Colors.white.withOpacity(0.55)
                                        : AppTheme.textMuted,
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
            ),
          ),

          // Input bar
          Container(
            decoration: BoxDecoration(
              color: AppTheme.background,
              border: Border(
                top: BorderSide(
                  color: const Color(0xFF2A2A45).withOpacity(0.6),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        constraints: const BoxConstraints(maxHeight: 120),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _hasText
                                ? AppTheme.gold.withOpacity(0.3)
                                : const Color(0xFF2A2A45),
                          ),
                        ),
                        child: TextField(
                          controller: _messageController,
                          maxLines: null,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Message group...',
                            hintStyle: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 15,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    GestureDetector(
                      onTap: _hasText && !_sending ? _send : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: _hasText
                              ? const LinearGradient(
                                  colors: [
                                    AppTheme.gold,
                                    Color(0xFFB8860B),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: _hasText ? null : const Color(0xFF2A2A45),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: _hasText
                              ? [
                                  BoxShadow(
                                    color: AppTheme.gold.withOpacity(0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: _hasText ? Colors.black87 : AppTheme.textMuted,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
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

// ── Group rating sheet ────────────────────────────────────────────────────────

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
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0D1B2A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF06D6A0), Color(0xFF4CC9F0)],
              ).createShader(bounds),
              child: const Icon(
                Icons.check_circle_rounded,
                size: 56,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Ratings submitted!',
              style: GoogleFonts.cormorantGaramond(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Thanks for rating your group members.',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
            ),
          ],
        ),
      );
    }

    final contributor = widget.contributors[_currentIndex];
    final uid = contributor['uid'].toString();
    final name = contributor['name'].toString();
    final msgCount =
        (contributor['messageCount'] as num?)?.toInt() ?? 0;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D1B2A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A50),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Text(
                'Rate group members',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Text(
                '${_currentIndex + 1}/${widget.contributors.length}',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF1E3A50)),
            ),
            child: Row(
              children: [
                VennAvatar(name: name, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '$msgCount messages in this group',
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          GestureDetector(
            onTap: () {
              RateUserSheet.show(
                context,
                targetUid: uid,
                targetName: name,
                ratingContext: 'group',
              ).then((_) => _next());
            },
            child: Container(
              width: double.infinity,
              height: 50,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF06D6A0), Color(0xFF4CC9F0)],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.green.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  'Rate $name',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          GestureDetector(
            onTap: _next,
            child: Container(
              width: double.infinity,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF1E3A50)),
              ),
              child: const Center(
                child: Text(
                  'Skip',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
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