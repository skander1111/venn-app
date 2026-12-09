import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../../core/services/chat_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_badge.dart';
import '../../../core/widgets/joinable_badge.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../chat/presentation/chat_page.dart';
import '../../profile/presentation/public_profile_page.dart';

class PlaceStoryViewerPage extends StatefulWidget {
  final String placeId;
  final String placeName;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> stories;
  final int initialIndex;

  const PlaceStoryViewerPage({
    super.key,
    required this.placeId,
    required this.placeName,
    required this.stories,
    this.initialIndex = 0,
  });

  @override
  State<PlaceStoryViewerPage> createState() => _PlaceStoryViewerPageState();
}

class _PlaceStoryViewerPageState extends State<PlaceStoryViewerPage>
    with SingleTickerProviderStateMixin {
  final _chatService = ChatService();
  final _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';

  late AnimationController _progressController;
  VideoPlayerController? _videoController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _progressController = AnimationController(vsync: this);
    _startSlide(_currentIndex);
  }

  @override
  void dispose() {
    _progressController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _startSlide(int index) async {
    _progressController.stop();
    _progressController.reset();

    await _videoController?.dispose();
    _videoController = null;

    if (index >= widget.stories.length) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final item = widget.stories[index].data();
    final type = (item['type'] ?? 'text').toString();

    if (type == 'video') {
      final url = (item['mediaUrl'] ?? '').toString();
      if (url.isNotEmpty) {
        _videoController =
            VideoPlayerController.networkUrl(Uri.parse(url));
        await _videoController!.initialize();
        if (!mounted) return;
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
    if (_currentIndex < widget.stories.length - 1) {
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

  Future<void> _openReplySheet() async {
    _progressController.stop();
    _videoController?.pause();

    final story = widget.stories[_currentIndex].data();
    final authorId = (story['authorId'] ?? '').toString();
    final authorName = (story['authorName'] ?? 'Unknown').toString();

    if (authorId == _myUid) {
      _showViewersSheet();
      return;
    }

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
                'Reply to $authorName',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'at ${widget.placeName}',
                style: const TextStyle(color: AppTheme.rose, fontSize: 13),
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
                  style:
                      const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: const InputDecoration(
                    hintText: 'Say something...',
                    hintStyle: TextStyle(
                        color: AppTheme.textMuted, fontSize: 15),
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
                          // Save reply to Firestore
                          await FirebaseFirestore.instance
                              .collection('places')
                              .doc(widget.placeId)
                              .collection('stories')
                              .doc(widget.stories[_currentIndex].id)
                              .collection('replies')
                              .add({
                            'authorId': _myUid,
                            'authorName': FirebaseAuth
                                    .instance
                                    .currentUser
                                    ?.displayName ??
                                'Unknown',
                            'text': text,
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                          // Open chat
                          final chatId =
                              await _chatService.createOrOpenChat(
                            otherUserId: authorId,
                            otherUserName: authorName,
                            firstMessage: text,
                          );

                          if (!mounted) return;
                          Navigator.of(ctx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatPage(
                                chatId: chatId,
                                otherUserName: authorName,
                                otherUserId: authorId,
                              ),
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed: $e')));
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
                            'Send & Open Chat',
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
    if (mounted) {
      _progressController.forward();
      _videoController?.play();
    }
  }

  void _showViewersSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0F0F1C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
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
              'Your story',
              style: GoogleFonts.cormorantGaramond(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This is your story at this place.',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(Map<String, dynamic> item) {
    final type = (item['type'] ?? 'text').toString();
    final text = (item['text'] ?? '').toString();
    final mediaUrl = (item['mediaUrl'] ?? '').toString();
    final bgHex =
        (item['bgColor'] ?? '#1A1A2E').toString().replaceAll('#', '');
    final bgColor =
        Color(int.tryParse('FF$bgHex', radix: 16) ?? 0xFF1A1A2E);

    if (type == 'image' && mediaUrl.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: mediaUrl,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(color: bgColor),
            errorWidget: (_, __, ___) => Container(color: bgColor),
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
          if (text.isNotEmpty)
            Positioned(
              bottom: 110,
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
                  shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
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
      return Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(
              color: AppTheme.rose, strokeWidth: 2),
        ),
      );
    }

    // Text story
    return Container(
      color: bgColor,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.cormorantGaramond(
              fontSize: 34,
              fontWeight: FontWeight.w500,
              color: Colors.white,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stories.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text('No stories',
              style: TextStyle(color: Colors.white)),
        ),
      );
    }

    final story = widget.stories[_currentIndex].data();
    final authorName = (story['authorName'] ?? 'Unknown').toString();
    final authorId = (story['authorId'] ?? '').toString();
    final visibility = (story['visibility'] ?? 'public').toString();
    final isMyStory = authorId == _myUid;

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
            // Content
            _buildContent(story),

            // Progress bars
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 10,
              right: 10,
              child: Row(
                children: List.generate(widget.stories.length, (index) {
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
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

            // Intent badge
            if (story['intent'] != null)
              Positioned(
                top: MediaQuery.of(context).padding.top + 70,
                left: 16,
                child: IntentBadge(
                  intent: story['intent'].toString(),
                  large: true,
                ),
              ),

            // Joinable badge
            if (story['joinable'] != null &&
                story['joinable'] != 'justSharing')
              Positioned(
                top: MediaQuery.of(context).padding.top + 110,
                left: 16,
                child: JoinableBadge(
                  joinable: story['joinable'].toString(),
                  large: true,
                ),
              ),

            // Header
            Positioned(
              top: MediaQuery.of(context).padding.top + 22,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: !isMyStory
                        ? () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PublicProfilePage(
                                  uid: authorId,
                                  name: authorName,
                                ),
                              ),
                            );
                          }
                        : null,
                    child: Row(
                      children: [
                        VennAvatar(name: authorName, size: 36),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              authorName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            Row(
                              children: [
                                Text(
                                  widget.placeName,
                                  style: const TextStyle(
                                    color: AppTheme.rose,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  visibility == 'public' ? '🌍' : '🔒',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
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

            // Reply bar
            if (story['joinable'] != 'justSharing')
              Positioned(
              bottom: 28 + MediaQuery.of(context).padding.bottom,
              left: 16,
              right: 16,
              child: GestureDetector(
                onTap: _openReplySheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Colors.white24, width: 1),
                  ),
                  child: Row(
                    children: [
                      Text(
                        isMyStory
                            ? 'Your story · tap for details'
                            : 'Reply to $authorName...',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFE8426A),
                              Color(0xFF9B1D6A),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isMyStory
                              ? Icons.info_outline_rounded
                              : Icons.send_rounded,
                          color: Colors.white,
                          size: 15,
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
    );
  }
}
