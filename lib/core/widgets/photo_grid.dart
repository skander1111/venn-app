import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';

class PhotoGrid extends StatefulWidget {
  final List<String> photoUrls;
  final Function(List<String> updatedUrls) onUpdated;

  const PhotoGrid({
    super.key,
    required this.photoUrls,
    required this.onUpdated,
  });

  @override
  State<PhotoGrid> createState() => _PhotoGridState();
}

class _PhotoGridState extends State<PhotoGrid> {
  final _profileService = ProfileService();
  final _picker = ImagePicker();
  final Set<int> _uploadingIndexes = {};
  late List<String> _urls;

  @override
  void initState() {
    super.initState();
    _urls = List<String>.from(widget.photoUrls);
    while (_urls.length < 3) _urls.add('');
  }

  @override
  void didUpdateWidget(PhotoGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.photoUrls != oldWidget.photoUrls) {
      final updated = List<String>.from(widget.photoUrls);
      while (updated.length < 3) updated.add('');
      for (int i = 0; i < updated.length; i++) {
        if (!_uploadingIndexes.contains(i)) {
          if (i < _urls.length) {
            _urls[i] = updated[i];
          } else {
            _urls.add(updated[i]);
          }
        }
      }
      while (_urls.length < 3) _urls.add('');
      setState(() {});
    }
  }

  Future<void> _pickPhoto(int index) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo upload requires Android app.'),
        ),
      );
      return;
    }

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 800,
    );
    if (picked == null || !mounted) return;

    setState(() => _uploadingIndexes.add(index));

    try {
      final url = await _profileService.uploadAdditionalPhoto(
        File(picked.path),
        index,
      );
      setState(() => _urls[index] = url);
      widget.onUpdated(_urls.where((u) => u.isNotEmpty).toList());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploadingIndexes.remove(index));
    }
  }

  Future<void> _deletePhoto(int index) async {
    HapticFeedback.mediumImpact();
    setState(() => _uploadingIndexes.add(index));
    try {
      await _profileService.deletePhoto(index);
      setState(() => _urls[index] = '');
      widget.onUpdated(_urls.where((u) => u.isNotEmpty).toList());
    } finally {
      if (mounted) setState(() => _uploadingIndexes.remove(index));
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget _buildSlot(int index) {
      final url = index < _urls.length ? _urls[index] : '';
      final isUploading = _uploadingIndexes.contains(index);
      final hasPhoto = url.isNotEmpty;

      return GestureDetector(
        onTap: () => _pickPhoto(index),
        onLongPress: hasPhoto ? () => _showPhotoOptions(index) : null,
        child: AspectRatio(
          aspectRatio: 4 / 5,
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasPhoto
                    ? AppTheme.green.withOpacity(0.3)
                    : VennColors.border,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: isUploading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.green,
                        strokeWidth: 2,
                      ),
                    )
                  : hasPhoto
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: url,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => const Center(
                                child: CircularProgressIndicator(
                                  color: AppTheme.green,
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                            if (index == 0)
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        VennColors.green,
                                        VennColors.sky,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'Main',
                                    style: TextStyle(
                                      color: VennColors.onAccent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.edit_rounded,
                                  color: VennColors.onAccent,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_rounded,
                              color: index == 0
                                  ? AppTheme.green
                                  : AppTheme.textMuted,
                              size: 36,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              index == 0 ? 'Main photo' : 'Add photo ${index + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                color: index == 0
                                    ? AppTheme.green
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        _buildSlot(0),
        const SizedBox(height: 10),
        _buildSlot(1),
        const SizedBox(height: 10),
        _buildSlot(2),
      ],
    );
  }

  void _showPhotoOptions(int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: VennColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop();
                _pickPhoto(index);
              },
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VennColors.border),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.photo_library_rounded,
                        color: VennColors.textPrimary, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Replace photo',
                      style: TextStyle(
                        color: VennColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop();
                _deletePhoto(index);
              },
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.red.withOpacity(0.4)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.delete_rounded, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Delete photo',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VennColors.border),
                ),
                child: const Center(
                  child: Text(
                    'Cancel',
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
    );
  }
}
