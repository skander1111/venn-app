import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/follow_service.dart';
import '../../../core/services/story_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_badge.dart';
import '../../../core/widgets/intent_picker.dart';
import '../../../core/widgets/joinable_badge.dart';
import '../../../core/widgets/joinable_picker.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../../core/widgets/visibility_picker.dart';
import '../../profile/presentation/public_profile_page.dart';
import 'story_viewer_page.dart';

class StoriesPage extends StatefulWidget {
  const StoriesPage({super.key});

  @override
  State<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends State<StoriesPage> {
  final _storyService = StoryService();
  final _followService = FollowService();
  final _picker = ImagePicker();
  List<String> _followingIds = [];
  List<String> _matchIds = [];

  @override
  void initState() {
    super.initState();
    _loadFollowData();
  }

  Future<void> _loadFollowData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    final followingIds = await _followService.getMyFollowingIds();

    final matchSnap = await FirebaseFirestore.instance
        .collection('matches')
        .where('participants', arrayContains: uid)
        .get();

    final matchIds = matchSnap.docs
        .map((d) => List<String>.from(d.data()['participants'] ?? []))
        .expand((p) => p)
        .where((id) => id != uid)
        .toSet()
        .toList();

    if (mounted) {
      setState(() {
        _followingIds = followingIds;
        _matchIds = matchIds;
      });
    }
  }

  bool _canSeeStory(Map<String, dynamic> data) {
    final authorId = (data['authorId'] ?? '').toString();
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (authorId == myUid) return true;

    final visibility = (data['visibility'] ?? 'public').toString();
    switch (visibility) {
      case 'followers':
        return _followingIds.contains(authorId);
      case 'matches':
        return _matchIds.contains(authorId);
      case 'friends':
        return _followingIds.contains(authorId) &&
            _matchIds.contains(authorId);
      default:
        return true;
    }
  }

  // ── Create story bottom sheet ──────────────────────────────────────────────

  void _showCreateSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _CreateStorySheet(
        storyService: _storyService,
        picker: _picker,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          Positioned(
            top: -60,
            left: -60,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.rose.withOpacity(0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(24, 20, 16, 0),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Live moments',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 32,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: -0.5,
                              height: 1.05,
                            ),
                          ),
                          const Text(
                            'What people are up to right now',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Add story button
                      GestureDetector(
                        onTap: _showCreateSheet,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFE8426A),
                                Color(0xFF9B1D6A),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.rose.withOpacity(0.3),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Expanded(
                  child: StreamBuilder<
                      QuerySnapshot<Map<String, dynamic>>>(
                    stream: _storyService.streamStoryGroups(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.rose,
                            strokeWidth: 2,
                          ),
                        );
                      }

                      final allGroups = snapshot.data?.docs ?? [];
                      final groups = allGroups
                          .where((doc) => _canSeeStory(doc.data()))
                          .toList();

                      if (groups.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: AppTheme.surface,
                                  borderRadius:
                                      BorderRadius.circular(20),
                                  border: Border.all(
                                      color: const Color(0xFF2A2A45)),
                                ),
                                child: const Icon(
                                  Icons.auto_stories_rounded,
                                  color: AppTheme.textMuted,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'No stories yet',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Be the first to share\na moment.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 24),
                              GestureDetector(
                                onTap: _showCreateSheet,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 12),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFE8426A),
                                        Color(0xFF9B1D6A),
                                      ],
                                    ),
                                    borderRadius:
                                        BorderRadius.circular(14),
                                  ),
                                  child: const Text(
                                    'Add your story',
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

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                            16, 0, 16, 24),
                        itemCount: groups.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final doc = groups[index];
                          final data = doc.data();
                          final authorName =
                              (data['authorName'] ?? 'Unknown')
                                  .toString();
                          final authorId =
                              (data['authorId'] ?? '').toString();
                          final expiresAt =
                              data['expiresAt'] as Timestamp?;
                          final hoursLeft = expiresAt == null
                              ? 0
                              : expiresAt
                                  .toDate()
                                  .difference(DateTime.now())
                                  .inHours;

                          void openProfile() {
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

                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => StoryViewerPage(
                                    groupId: doc.id,
                                    authorName: authorName,
                                    authorPhotoUrl: (data['photoUrl'] ?? '').toString(),
                                    authorId: authorId,
                                    createdAt: data['createdAt'] as Timestamp?,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius:
                                    BorderRadius.circular(18),
                                border: Border.all(
                                    color: const Color(0xFF2A2A45)),
                              ),
                              child: Row(
                                children: [
                                  // Avatar with teal ring → taps to profile
                                  GestureDetector(
                                    onTap: openProfile,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xFF00D2FF),
                                            Color(0xFF7B2FBE),
                                          ],
                                        ),
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppTheme.background,
                                        ),
                                        child: VennAvatar(
                                          name: authorName,
                                          size: 46,
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(width: 14),

                                  Expanded(
                                    child: GestureDetector(
                                      onTap: openProfile,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            authorName,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                                            stream: FirebaseFirestore.instance
                                                .collection('story_groups')
                                                .doc(doc.id)
                                                .collection('items')
                                                .orderBy('orderIndex')
                                                .limit(1)
                                                .snapshots(),
                                            builder: (context, itemSnap) {
                                              final itemData = itemSnap
                                                  .data?.docs.firstOrNull
                                                  ?.data();
                                              final intent = itemData?['intent'] as String?;
                                              final joinable = itemData?['joinable'] as String?;
                                              if (intent != null || joinable != null) {
                                                return Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Wrap(
                                                      spacing: 6,
                                                      children: [
                                                        if (intent != null)
                                                          IntentBadge(intent: intent),
                                                        if (joinable != null && joinable != 'justSharing')
                                                          JoinableBadge(joinable: joinable),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      '${hoursLeft}h left',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: AppTheme.textMuted,
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              }
                                              return Text(
                                                hoursLeft > 0
                                                    ? 'Expires in ${hoursLeft}h'
                                                    : 'Expiring soon',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppTheme.textMuted,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.textMuted,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Create story bottom sheet ─────────────────────────────────────────────────

class _CreateStorySheet extends StatefulWidget {
  final StoryService storyService;
  final ImagePicker picker;

  const _CreateStorySheet({
    required this.storyService,
    required this.picker,
  });

  @override
  State<_CreateStorySheet> createState() => _CreateStorySheetState();
}

class _CreateStorySheetState extends State<_CreateStorySheet> {
  final _textController = TextEditingController();
  bool _loading = false;
  double _uploadProgress = 0;
  String _selectedBg = '#E8426A';
  String? _selectedIntent;
  StoryJoinable _joinable = StoryJoinable.openToReplies;
  String _visibility = 'public';

  final _bgColors = [
    '#E8426A',
    '#9B1D6A',
    '#1A1A2E',
    '#D4A853',
    '#3B82F6',
    '#4ADE80',
  ];

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _postText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() => _loading = true);
    try {
      final groupId = await widget.storyService.createStoryGroup();
      await widget.storyService.addTextItem(
        groupId: groupId,
        text: text,
        bgColor: _selectedBg,
        orderIndex: 0,
        intent: _selectedIntent,
        joinable: _joinable,
        visibility: _visibility,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickImage() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Image stories require the Android app.'),
        ),
      );
      return;
    }

    final picked = await widget.picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 1080,
    );
    if (picked == null) return;
    if (!mounted) return;

    setState(() {
      _loading = true;
      _uploadProgress = 0;
    });

    try {
      final groupId = await widget.storyService.createStoryGroup();
      await widget.storyService.addImageItem(
        groupId: groupId,
        file: File(picked.path),
        orderIndex: 0,
        intent: _selectedIntent,
        joinable: _joinable,
        onProgress: (p) {
          if (mounted) setState(() => _uploadProgress = p);
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickVideo() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video stories require the Android app.'),
        ),
      );
      return;
    }

    final picked = await widget.picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 30),
    );
    if (picked == null) return;
    if (!mounted) return;

    setState(() {
      _loading = true;
      _uploadProgress = 0;
    });

    try {
      final groupId = await widget.storyService.createStoryGroup();
      await widget.storyService.addVideoItem(
        groupId: groupId,
        file: File(picked.path),
        orderIndex: 0,
        intent: _selectedIntent,
        joinable: _joinable,
        onProgress: (p) {
          if (mounted) setState(() => _uploadProgress = p);
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0F0F1C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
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
            'Share a moment',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'A short signal of what you are doing right now — '
            'others nearby can join.',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),

          if (_loading) ...[
            // Upload progress
            Column(
              children: [
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: _uploadProgress > 0 ? _uploadProgress : null,
                  backgroundColor: const Color(0xFF2A2A45),
                  valueColor:
                      const AlwaysStoppedAnimation(AppTheme.rose),
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 12),
                Text(
                  _uploadProgress > 0
                      ? 'Uploading ${(_uploadProgress * 100).toInt()}%...'
                      : 'Creating story...',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ] else ...[
            // Media buttons
            Row(
              children: [
                Expanded(
                  child: _MediaButton(
                    icon: Icons.image_rounded,
                    label: 'Photo',
                    color: const Color(0xFF3B82F6),
                    onTap: _pickImage,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MediaButton(
                    icon: Icons.videocam_rounded,
                    label: 'Video',
                    color: const Color(0xFF4ADE80),
                    onTap: _pickVideo,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Text(
              'OR write a short note',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),

            const SizedBox(height: 12),

            // Text input
            TextField(
              controller: _textController,
              style: const TextStyle(color: Colors.white),
              maxLines: 3,
              maxLength: 200,
              decoration: InputDecoration(
                hintText: 'What are you up to right now?',
                hintStyle:
                    const TextStyle(color: AppTheme.textMuted),
                filled: true,
                fillColor: AppTheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: Color(0xFF2A2A45)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: Color(0xFF2A2A45)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: AppTheme.rose.withOpacity(0.5)),
                ),
                counterStyle:
                    const TextStyle(color: AppTheme.textMuted),
              ),
            ),

            const SizedBox(height: 12),

            // Background color picker
            Row(
              children: [
                const Text(
                  'Background:',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 12),
                ..._bgColors.map((hex) {
                  final color = Color(
                    int.parse('FF${hex.replaceAll('#', '')}',
                        radix: 16),
                  );
                  final isSelected = _selectedBg == hex;
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _selectedBg = hex),
                    child: Container(
                      width: 28,
                      height: 28,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? Colors.white
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),

            const SizedBox(height: 20),

            // Intent picker
            IntentPicker(
              selectedIntent: _selectedIntent,
              onChanged: (intent) =>
                  setState(() => _selectedIntent = intent),
            ),

            const SizedBox(height: 20),

            // Interaction picker
            JoinablePicker(
              selected: _joinable,
              onChanged: (j) => setState(() => _joinable = j),
            ),

            const SizedBox(height: 20),

            // Visibility picker
            const Text(
              'Who can see this?',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            VisibilityPicker(
              selected: _visibility,
              onChanged: (v) => setState(() => _visibility = v),
            ),

            const SizedBox(height: 20),

            // Post text button
            GestureDetector(
              onTap: _postText,
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFE8426A),
                      Color(0xFF9B1D6A),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.rose.withOpacity(0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    'Post Text Story',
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
        ],
      ),
    );
  }
}

class _MediaButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MediaButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}