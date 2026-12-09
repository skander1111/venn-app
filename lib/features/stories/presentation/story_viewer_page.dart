import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../../core/services/chat_service.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/story_service.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/intent_badge.dart';
import '../../../core/widgets/joinable_badge.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../chat/presentation/chat_page.dart';
import '../../groups/presentation/group_chat_page.dart';
import '../../profile/presentation/public_profile_page.dart';
import 'story_analytics_page.dart';

class StoryViewerPage extends StatefulWidget {
  final String groupId;
  final String authorName;
  final String authorPhotoUrl;
  final String authorId;
  final Timestamp? createdAt;

  const StoryViewerPage({
    super.key,
    required this.groupId,
    required this.authorName,
    required this.authorPhotoUrl,
    required this.authorId,
    required this.createdAt,
  });

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage>
    with SingleTickerProviderStateMixin {
  final _storyService = StoryService();
  final _chatService = ChatService();
  final _subscriptionService = SubscriptionService();
  final _groupService = GroupService();
  final _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isPremium = false;
  bool _joiningMoment = false;

  late final AnimationController _progressController;
  VideoPlayerController? _videoController;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _items = [];
  bool _loading = true;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(vsync: this);
    _loadItems();
    _checkPremium();
  }

  Future<void> _checkPremium() async {
    final p = await _subscriptionService.isPremium();
    if (mounted) setState(() => _isPremium = p);
  }

  Future<void> _loadItems() async {
    final items = await _storyService.getStoryItems(widget.groupId);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
    if (_items.isNotEmpty) {
      _startSlide(0);
      // Track view for analytics (skip own stories)
      if (widget.authorId != _myUid) {
        _storyService.trackStoryView(widget.groupId);
      }
    }
  }

  Future<void> _startSlide(int index) async {
    _progressController.stop();
    _progressController.reset();

    // Dispose old video
    await _videoController?.dispose();
    _videoController = null;

    final item = _items[index].data();
    final type = item['type'] ?? 'text';

    if (type == 'video') {
      final url = item['mediaUrl'] ?? '';
      if (url.isNotEmpty) {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(url));
        await _videoController!.initialize();
        if (!mounted) return;
        setState(() {});
        _videoController!.play();
        _progressController.duration =
            _videoController!.value.duration;
      } else {
        _progressController.duration = const Duration(seconds: 5);
      }
    } else {
      _progressController.duration = const Duration(seconds: 5);
    }

    _progressController.forward().whenComplete(() {
      if (!mounted) return;
      _goNext();
    });

    if (mounted) setState(() => _currentIndex = index);
  }

  void _goNext() {
    if (_currentIndex < _items.length - 1) {
      _startSlide(_currentIndex + 1);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _goPrevious() {
    if (_currentIndex > 0) {
      _startSlide(_currentIndex - 1);
    }
  }

  /// Find or create a group linked to this story, join it, and open the
  /// group chat. Anyone tapping the same button on the same story lands in
  /// the same group — turning a moment into a multiplayer thing.
  Future<void> _joinMoment(Map<String, dynamic> currentItem) async {
    if (_joiningMoment) return;
    setState(() => _joiningMoment = true);
    _progressController.stop();
    _videoController?.pause();

    try {
      // Look for an existing linked group first.
      final existing = await FirebaseFirestore.instance
          .collection('groups')
          .where('linkedStoryId', isEqualTo: widget.groupId)
          .limit(1)
          .get();

      String groupId;
      String groupName;

      if (existing.docs.isNotEmpty) {
        final doc = existing.docs.first;
        groupId = doc.id;
        groupName = (doc.data()['name'] ?? '${widget.authorName}\'s moment')
            .toString();
        // Make sure the current user is a member (idempotent).
        await _groupService.joinGroup(groupId);
      } else {
        // Build a category guess from the story's intent if any.
        final intent = (currentItem['intent'] as String?)?.trim() ?? '';
        groupId = await _groupService.createGroupFromStory(
          storyGroupId: widget.groupId,
          storyAuthorName: widget.authorName,
          activityType: intent.isEmpty ? 'Moment' : intent,
          activityEmoji: '⚡',
        );
        groupName = '${widget.authorName}\'s moment';
        // The creator is auto-added; if I'm not the creator, join.
        if (widget.authorId != _myUid) {
          await _groupService.joinGroup(groupId);
        }
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => GroupChatPage(
            groupId: groupId,
            groupName: groupName,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not join moment: $e')),
      );
    } finally {
      if (mounted) setState(() => _joiningMoment = false);
    }
  }

  Future<void> _openReplySheet() async {
    _progressController.stop();
    _videoController?.pause();

    final replyController = TextEditingController();
    bool sending = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0F0F1C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A45),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Reply to ${widget.authorName}',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF2A2A45)),
                ),
                child: TextField(
                  controller: replyController,
                  autofocus: true,
                  maxLines: 3,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Say something...',
                    hintStyle: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 15,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: sending
                    ? null
                    : () async {
                        final text = replyController.text.trim();
                        if (text.isEmpty) return;
                        setModalState(() => sending = true);

                        try {
                          await _storyService.replyToStoryGroup(
                            groupId: widget.groupId,
                            replyText: text,
                          );

                          final chatId =
                              await _chatService.createOrOpenChat(
                            otherUserId: widget.authorId,
                            otherUserName: widget.authorName,
                            firstMessage: text,
                          );

                          if (!mounted) return;
                          Navigator.of(ctx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatPage(
                                chatId: chatId,
                                otherUserName: widget.authorName,
                                otherUserId: widget.authorId,
                              ),
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Reply failed: $e')),
                          );
                        }
                      },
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
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Send reply',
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

    replyController.dispose();
    if (mounted && _items.isNotEmpty) {
      _progressController.forward();
      _videoController?.play();
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Widget _buildSlideContent(Map<String, dynamic> item) {
    final type = item['type'] ?? 'text';
    final text = item['text'] ?? '';
    final mediaUrl = item['mediaUrl'] ?? '';

    if (type == 'image' && mediaUrl.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            mediaUrl,
            fit: BoxFit.cover,
            loadingBuilder: (ctx, child, progress) {
              if (progress == null) return child;
              return const Center(
                child: CircularProgressIndicator(
                  color: Colors.white54,
                  strokeWidth: 2,
                ),
              );
            },
          ),
          // Gradient overlay for text readability
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black54,
                ],
              ),
            ),
          ),
          if (text.isNotEmpty)
            Positioned(
              bottom: 100,
              left: 24,
              right: 24,
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    if (type == 'video') {
      if (_videoController != null &&
          _videoController!.value.isInitialized) {
        return Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _videoController!.value.size.width,
                height: _videoController!.value.size.height,
                child: VideoPlayer(_videoController!),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                ),
              ),
            ),
          ],
        );
      }
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.white54,
          strokeWidth: 2,
        ),
      );
    }

    // Text slide
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.background,
            const Color(0xFF1A0A14),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.cormorantGaramond(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(
            color: AppTheme.rose,
            strokeWidth: 2,
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_stories_outlined,
                  color: Colors.white38, size: 48),
              const SizedBox(height: 16),
              Text(
                'No slides found',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 22,
                  color: Colors.white54,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentItem = _items[_currentIndex].data();

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final width = MediaQuery.of(context).size.width;
          if (details.globalPosition.dx < width / 3) {
            _goPrevious();
          } else {
            _goNext();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Slide content ────────────────────────────────────
            _buildSlideContent(currentItem),

            // ── Progress bars ─────────────────────────────────────
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 10,
              right: 10,
              child: Row(
                children: List.generate(_items.length, (index) {
                  return Expanded(
                    child: Container(
                      margin:
                          const EdgeInsets.symmetric(horizontal: 2),
                      height: 3,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: AnimatedBuilder(
                        animation: _progressController,
                        builder: (_, __) {
                          double fill;
                          if (index < _currentIndex) {
                            fill = 1.0;
                          } else if (index == _currentIndex) {
                            fill = _progressController.value;
                          } else {
                            fill = 0.0;
                          }
                          return FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: fill,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                }),
              ),
            ),

            // ── Intent badge ──────────────────────────────────────
            if (currentItem['intent'] != null)
              Positioned(
                top: MediaQuery.of(context).padding.top + 70,
                left: 16,
                child: IntentBadge(
                  intent: currentItem['intent'].toString(),
                  large: true,
                ),
              ),

            // ── Joinable badge ────────────────────────────────────
            if (currentItem['joinable'] != null &&
                currentItem['joinable'] != 'justSharing')
              Positioned(
                top: MediaQuery.of(context).padding.top + 110,
                left: 16,
                child: JoinableBadge(
                  joinable: currentItem['joinable'].toString(),
                  large: true,
                ),
              ),

            // ── Author header ─────────────────────────────────────
            Positioned(
              top: MediaQuery.of(context).padding.top + 22,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: widget.authorId != _myUid
                        ? () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PublicProfilePage(
                                  uid: widget.authorId,
                                  name: widget.authorName,
                                ),
                              ),
                            );
                          }
                        : null,
                    child: Row(
                      children: [
                        VennAvatar(name: widget.authorName, size: 38),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.authorName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${_currentIndex + 1} / ${_items.length}',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // Analytics button for own story (premium)
                  if (widget.authorId == _myUid && _isPremium) ...[
                    GestureDetector(
                      onTap: () {
                        _progressController.stop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => StoryAnalyticsPage(
                              groupId: widget.groupId,
                              storyTitle: widget.authorName,
                            ),
                          ),
                        ).then((_) {
                          if (mounted && _items.isNotEmpty) {
                            _progressController.forward();
                          }
                        });
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.remove_red_eye_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.black38,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Bottom bar: Join moment + reply ─────────────────────
            if (currentItem['joinable'] != 'justSharing')
              Positioned(
                bottom: 28 + MediaQuery.of(context).padding.bottom,
                left: 16,
                right: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Join this moment — creates or finds the linked group
                    GestureDetector(
                      onTap: _joiningMoment
                          ? null
                          : () => _joinMoment(currentItem),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              VennColors.greenDeep,
                              VennColors.green,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: VennColors.green.withOpacity(0.35),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_joiningMoment) ...[
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ] else ...[
                              const Icon(Icons.bolt_rounded,
                                  color: Colors.white, size: 17),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              widget.authorId == _myUid
                                  ? 'Open my moment as a group'
                                  : 'Join ${widget.authorName}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Existing reply bar — only for non-author
                    if (widget.authorId != _myUid) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _openReplySheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white24,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                'Reply to ${widget.authorName}...',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              const Icon(
                                Icons.send_rounded,
                                color: Colors.white70,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}// Get story items once (not a stream)
