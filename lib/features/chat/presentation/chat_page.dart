import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/chat_service.dart';
import '../../../core/services/rating_service.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/block_report_sheet.dart';
import '../../../core/widgets/rate_user_sheet.dart';
import '../../profile/presentation/public_profile_page.dart';
class ChatPage extends StatefulWidget {
  final String chatId;
  final String otherUserName;
  final String otherUserId;

  const ChatPage({
    super.key,
    required this.chatId,
    required this.otherUserName,
    required this.otherUserId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _chatService = ChatService();
  final _subscriptionService = SubscriptionService();
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;
  bool _hasText = false;
  bool _isPremium = false;
  List<String> _readBy = [];
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _chatDocSub;

  @override
  void initState() {
    super.initState();
    _chatService.markAsRead(widget.chatId);
    _messageController.addListener(() {
      setState(() => _hasText = _messageController.text.trim().isNotEmpty);
    });
    _initPremiumAndReadBy();
  }

  void _initPremiumAndReadBy() {
    _subscriptionService.isPremium().then((p) {
      if (mounted) setState(() => _isPremium = p);
    });
    _chatDocSub = FirebaseFirestore.instance
        .collection('chats')
        .doc(widget.chatId)
        .snapshots()
        .listen((doc) {
      final data = doc.data();
      if (data == null) return;
      final readBy = List<String>.from(data['readBy'] as List? ?? []);
      if (mounted) setState(() => _readBy = readBy);
    });
  }

  Future<void> _promptRateIfNeeded() async {
    final eligibility =
        await RatingService().checkEligibility(widget.otherUserId);
    if (!eligibility.canRate) return;
    if (!mounted) return;

    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    RateUserSheet.show(
      context,
      targetUid: widget.otherUserId,
      targetName: widget.otherUserName,
      ratingContext: 'chat',
    );
  }

  @override
  void dispose() {
    _chatDocSub?.cancel();
    _promptRateIfNeeded();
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

    try {
      setState(() => _sending = true);
      _messageController.clear();
      await _chatService.sendMessage(chatId: widget.chatId, text: text);
      await AnalyticsService.logSendMessage(widget.chatId);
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

  bool _showTimestamp(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, int index) {
    if (index == 0) return true;
    final curr = (docs[index].data()['createdAt'] as Timestamp?)?.toDate();
    final prev =
        (docs[index - 1].data()['createdAt'] as Timestamp?)?.toDate();
    if (curr == null || prev == null) return false;
    return curr.difference(prev).inMinutes > 5;
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      body: Column(
        children: [
          // ── Header ────────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppTheme.background,
              border: Border(
                bottom: BorderSide(
                  color: VennColors.border.withOpacity(0.6),
                  width: 1,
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
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PublicProfilePage(
                            uid: widget.otherUserId,
                            name: widget.otherUserName,
                          ),
                        ),
                      ),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [VennColors.orange, VennColors.orangeDeep],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Center(
                          child: Text(
                            widget.otherUserName.isNotEmpty
                                ? widget.otherUserName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: VennColors.onAccent,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PublicProfilePage(
                              uid: widget.otherUserId,
                              name: widget.otherUserName,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.otherUserName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: VennColors.textPrimary,
                              ),
                            ),
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: VennColors.leaf,
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'Nearby',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: VennColors.leaf,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                    // ── Rate button ───────────────────────────────
                    IconButton(
                      onPressed: () async {
                        final already = await RatingService()
                            .hasRated(widget.otherUserId);
                        if (!context.mounted) return;
                        if (already) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  'You already rated ${widget.otherUserName}'),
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
                          targetUid: widget.otherUserId,
                          targetName: widget.otherUserName,
                          ratingContext: 'chat',
                        );
                      },
                      icon: const Icon(
                        Icons.star_outline_rounded,
                        color: VennColors.sun,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Messages ──────────────────────────────────────────────
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _chatService.streamMessages(widget.chatId),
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
                              colors: [
                                VennColors.orange,
                                VennColors.orangeDeep,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.rose.withOpacity(0.3),
                                blurRadius: 20,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: VennColors.textPrimary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Start the conversation',
                          style: GoogleFonts.bricolageGrotesque(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: VennColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Say something to ${widget.otherUserName}',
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
                    final isMine = data['senderId'] == myUid;
                    final text = data['text']?.toString() ?? '';
                    final time = _formatTime(
                        data['createdAt'] as Timestamp?);
                    final showTime = _showTimestamp(docs, index);
                    final isLast = index == docs.length - 1;
                    final nextIsSame = index < docs.length - 1 &&
                        docs[index + 1].data()['senderId'] ==
                            data['senderId'];

                    return Column(
                      children: [
                        if (showTime)
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              time,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: nextIsSame ? 3 : 10,
                            left: isMine ? 60 : 0,
                            right: isMine ? 0 : 60,
                          ),
                          child: Row(
                            mainAxisAlignment: isMine
                                ? MainAxisAlignment.end
                                : MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (!isMine) ...[
                                if (!nextIsSame)
                                  Container(
                                    width: 28,
                                    height: 28,
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          VennColors.orange,
                                          VennColors.orangeDeep,
                                        ],
                                      ),
                                      borderRadius:
                                          BorderRadius.circular(9),
                                    ),
                                    child: Center(
                                      child: Text(
                                        widget.otherUserName.isNotEmpty
                                            ? widget.otherUserName[0]
                                                .toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                          color: VennColors.textPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(width: 36),
                              ],
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: isMine
                                        ? const LinearGradient(
                                            colors: [
                                              VennColors.orange,
                                              VennColors.orangeDeep,
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : null,
                                    color:
                                        isMine ? null : AppTheme.surface,
                                    borderRadius: BorderRadius.only(
                                      topLeft:
                                          const Radius.circular(18),
                                      topRight:
                                          const Radius.circular(18),
                                      bottomLeft: Radius.circular(
                                          isMine ? 18 : 4),
                                      bottomRight: Radius.circular(
                                          isMine ? 4 : 18),
                                    ),
                                    border: isMine
                                        ? null
                                        : Border.all(
                                            color:
                                                VennColors.border,
                                            width: 1,
                                          ),
                                    boxShadow: isMine
                                        ? [
                                            BoxShadow(
                                              color: AppTheme.rose
                                                  .withOpacity(0.25),
                                              blurRadius: 12,
                                              offset:
                                                  const Offset(0, 4),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        text,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: VennColors.textPrimary,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            time,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: isMine
                                                  ? VennColors.textPrimary
                                                      .withOpacity(0.6)
                                                  : AppTheme.textMuted,
                                            ),
                                          ),
                                          if (isMine && isLast) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.done_all_rounded,
                                              size: 12,
                                              color: _isPremium &&
                                                      _readBy.contains(
                                                          widget.otherUserId)
                                                  ? VennColors.sky
                                                  : VennColors.onAccent
                                                      .withOpacity(0.6),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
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
            ),
          ),

          // ── Input bar ─────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppTheme.background,
              border: Border(
                top: BorderSide(
                  color: VennColors.border.withOpacity(0.6),
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        constraints:
                            const BoxConstraints(maxHeight: 120),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _hasText
                                ? AppTheme.rose.withOpacity(0.3)
                                : VennColors.border,
                          ),
                        ),
                        child: TextField(
                          controller: _messageController,
                          maxLines: null,
                          textCapitalization:
                              TextCapitalization.sentences,
                          style: const TextStyle(
                            color: VennColors.textPrimary,
                            fontSize: 15,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Message...',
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
                                    VennColors.orange,
                                    VennColors.orangeDeep,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: _hasText
                              ? null
                              : VennColors.border,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: _hasText
                              ? [
                                  BoxShadow(
                                    color:
                                        AppTheme.rose.withOpacity(0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: _hasText
                              ? VennColors.textPrimary
                              : AppTheme.textMuted,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Messages are subject to our community guidelines.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}