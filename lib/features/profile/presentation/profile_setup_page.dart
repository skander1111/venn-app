import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/widgets/venn_button.dart';

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _bioController = TextEditingController();
  final _profileService = ProfileService();

  final List<String> _allInterests = [
    '🎵 Music', '✈️ Travel', '⚽ Sports', '🍕 Food',
    '🎨 Art', '💻 Tech', '🎮 Gaming', '📚 Books',
    '🎬 Film', '💃 Dance', '🏋️ Fitness', '📸 Photography',
  ];
  final List<String> _selected = [];
  bool _loading = false;
  File? _photoFile;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) {
      setState(() => _photoFile = File(picked.path));
    }
  }

  Future<void> _continue() async {
    try {
      setState(() => _loading = true);
      await _profileService.saveProfile(
        name: _nameController.text.trim().isEmpty
            ? 'Guest'
            : _nameController.text.trim(),
        age: _ageController.text.trim(),
        bio: _bioController.text.trim(),
        interests: _selected,
      );
      if (_photoFile != null) {
        await _profileService.uploadProfilePhoto(_photoFile!);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your profile',
                style: GoogleFonts.bricolageGrotesque(
                  fontSize: 42,
                  fontWeight: FontWeight.w600,
                  color: VennColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tell nearby people who you are.',
                style: TextStyle(
                  fontSize: 15,
                  color: VennColors.textMuted,
                ),
              ),

              const SizedBox(height: 36),

              // Avatar placeholder
              Center(
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: Stack(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: VennColors.surface,
                        border: Border.all(
                          color: VennColors.border,
                          width: 1.5,
                        ),
                        image: _photoFile != null
                            ? DecorationImage(
                                image: FileImage(_photoFile!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _photoFile == null
                          ? const Icon(
                              Icons.person_outline_rounded,
                              color: Color(0xFF3D3D5C),
                              size: 42,
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [VennColors.orange, VennColors.orangeDeep],
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: VennColors.orange.withOpacity(0.4),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: VennColors.onAccent,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              _label('Name'),
              TextField(
                controller: _nameController,
                style: const TextStyle(color: VennColors.textPrimary, fontSize: 15),
                decoration: const InputDecoration(hintText: 'Your name'),
              ),
              const SizedBox(height: 18),

              _label('Age'),
              TextField(
                controller: _ageController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: VennColors.textPrimary, fontSize: 15),
                decoration: const InputDecoration(hintText: 'Your age'),
              ),
              const SizedBox(height: 18),

              _label('Short bio'),
              TextField(
                controller: _bioController,
                maxLines: 3,
                style: const TextStyle(
                  color: VennColors.textPrimary,
                  fontSize: 15,
                  height: 1.5,
                ),
                decoration: const InputDecoration(
                  hintText: 'e.g. "Coffee lover. Always at the rooftop."',
                ),
              ),
              const SizedBox(height: 24),

              _label('Interests'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _allInterests.map((interest) {
                  final isSelected = _selected.contains(interest);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selected.remove(interest);
                        } else {
                          _selected.add(interest);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? VennColors.orange.withOpacity(0.15)
                            : VennColors.surface,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: isSelected
                              ? VennColors.orange
                              : VennColors.border,
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        interest,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: isSelected
                              ? VennColors.orangeSoft
                              : VennColors.textMuted,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 36),

              VennButton(
                label: 'Continue',
                loading: _loading,
                onPressed: _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: VennColors.textMuted,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}