import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/story_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_picker.dart';
import '../../../core/widgets/joinable_picker.dart';

enum PlaceStoryVisibility { public, matches, friends }

class CreatePlaceStoryPage extends StatefulWidget {
  final String placeId;
  final String placeName;

  const CreatePlaceStoryPage({
    super.key,
    required this.placeId,
    required this.placeName,
  });

  @override
  State<CreatePlaceStoryPage> createState() => _CreatePlaceStoryPageState();
}

class _CreatePlaceStoryPageState extends State<CreatePlaceStoryPage> {
  final _textController = TextEditingController();
  final _picker = ImagePicker();
  final _auth = FirebaseAuth.instance;
  final _storage = FirebaseStorage.instance;
  final _firestore = FirebaseFirestore.instance;

  PlaceStoryVisibility _visibility = PlaceStoryVisibility.public;
  bool _loading = false;
  double _uploadProgress = 0;
  String _selectedBg = '#E8426A';
  String? _selectedIntent;
  StoryJoinable _joinable = StoryJoinable.openToReplies;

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
      await _createStoryDoc(
        type: 'text',
        text: text,
        bgColor: _selectedBg,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Story posted at ${widget.placeName}!'),
          backgroundColor: AppTheme.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndPostImage() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Image stories require Android app.')),
      );
      return;
    }

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 1080,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _loading = true;
      _uploadProgress = 0;
    });

    try {
      final uid = _auth.currentUser?.uid ?? '';
      final fileName =
          '${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = _storage
          .ref()
          .child('place_stories')
          .child(widget.placeId)
          .child(fileName);

      final task = ref.putFile(
        File(picked.path),
        SettableMetadata(contentType: 'image/jpeg'),
      );

      task.snapshotEvents.listen((snap) {
        if (snap.totalBytes > 0 && mounted) {
          setState(() =>
              _uploadProgress = snap.bytesTransferred / snap.totalBytes);
        }
      });

      await task;
      final url = await ref.getDownloadURL();

      await _createStoryDoc(
        type: 'image',
        text: _textController.text.trim(),
        mediaUrl: url,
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

  Future<void> _createStoryDoc({
    required String type,
    String text = '',
    String? mediaUrl,
    String bgColor = '#1A1A2E',
  }) async {
    final uid = _auth.currentUser?.uid ?? '';
    final name = _auth.currentUser?.displayName ?? 'Unknown';

    await _firestore
        .collection('places')
        .doc(widget.placeId)
        .collection('stories')
        .add({
      'authorId': uid,
      'authorName': name,
      'type': type,
      'text': text,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      'bgColor': bgColor,
      'visibility': _visibility.name,
      if (_selectedIntent != null) 'intent': _selectedIntent,
      'joinable': _joinable.name,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 24)),
      ),
    });

    // Update place story count (use set+merge so the doc is created if missing)
    await _firestore.collection('places').doc(widget.placeId).set({
      'storyCount': FieldValue.increment(1),
      'lastStoryAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Also keep places_cache_data in sync (used by map to show story counts)
    await _firestore.collection('places_cache_data').doc(widget.placeId).set({
      'storyCount': FieldValue.increment(1),
      'lastStoryAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            MediaQuery.of(context).viewInsets.bottom + 32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Post a Story',
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 26,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'at ${widget.placeName}',
                          style: const TextStyle(
                            color: AppTheme.rose,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              if (_loading) ...[
                LinearProgressIndicator(
                  value: _uploadProgress > 0 ? _uploadProgress : null,
                  backgroundColor: const Color(0xFF2A2A45),
                  valueColor:
                      const AlwaysStoppedAnimation(AppTheme.rose),
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    _uploadProgress > 0
                        ? 'Uploading ${(_uploadProgress * 100).toInt()}%...'
                        : 'Posting...',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ] else ...[
                // Visibility selector
                const Text(
                  'WHO CAN SEE THIS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                    letterSpacing: 1,
                  ),
                ),

                const SizedBox(height: 10),

                Row(
                  children: PlaceStoryVisibility.values.map((v) {
                    final selected = _visibility == v;
                    final label = _visibilityLabel(v);
                    final icon = _visibilityIcon(v);
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _visibility = v);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding:
                              const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.rose.withOpacity(0.1)
                                : AppTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.rose.withOpacity(0.5)
                                  : const Color(0xFF2A2A45),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(icon,
                                  style: const TextStyle(fontSize: 18)),
                              const SizedBox(height: 4),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: selected
                                      ? Colors.white
                                      : AppTheme.textMuted,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 24),

                // Media button
                const Text(
                  'ADD MEDIA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                    letterSpacing: 1,
                  ),
                ),

                const SizedBox(height: 10),

                GestureDetector(
                  onTap: _pickAndPostImage,
                  child: Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF3B82F6).withOpacity(0.4),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.image_rounded,
                          color: Color(0xFF3B82F6),
                          size: 22,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Add Photo',
                          style: TextStyle(
                            color: Color(0xFF3B82F6),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Text input
                const Text(
                  'OR WRITE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                    letterSpacing: 1,
                  ),
                ),

                const SizedBox(height: 10),

                TextField(
                  controller: _textController,
                  style: const TextStyle(color: Colors.white),
                  maxLines: 4,
                  maxLength: 200,
                  decoration: InputDecoration(
                    hintText: 'What\'s happening here right now?',
                    hintStyle:
                        const TextStyle(color: AppTheme.textMuted),
                    filled: true,
                    fillColor: AppTheme.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: Color(0xFF2A2A45)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: Color(0xFF2A2A45)),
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
                      final color = Color(int.parse(
                          'FF${hex.replaceAll('#', '')}',
                          radix: 16));
                      final isSelected = _selectedBg == hex;
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedBg = hex),
                        child: Container(
                          width: 26,
                          height: 26,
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

                const SizedBox(height: 24),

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

                const SizedBox(height: 24),

                // Post button
                GestureDetector(
                  onTap: _postText,
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                      ),
                      borderRadius: BorderRadius.circular(16),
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
        ),
      ),
    );
  }

  String _visibilityLabel(PlaceStoryVisibility v) {
    switch (v) {
      case PlaceStoryVisibility.public: return 'Public';
      case PlaceStoryVisibility.matches: return 'Matches';
      case PlaceStoryVisibility.friends: return 'Friends';
    }
  }

  String _visibilityIcon(PlaceStoryVisibility v) {
    switch (v) {
      case PlaceStoryVisibility.public: return '🌍';
      case PlaceStoryVisibility.matches: return '❤️';
      case PlaceStoryVisibility.friends: return '👥';
    }
  }
}
