import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/user_intent.dart';
import '../../../core/services/filter_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/intent_badge_row.dart';
import '../../../core/widgets/intent_picker_sheet.dart';
import '../../../core/widgets/photo_grid.dart';
import '../../../core/widgets/venn_button.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _profileService = ProfileService();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _bioController = TextEditingController();
  bool _loading = false;
  bool _initialized = false;
  List<String> _photoUrls = [];
  List<String> _interests = [];
  List<String> _openTo = [];

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      setState(() => _loading = true);
      await _profileService.updateProfile(
        name: _nameController.text.trim().isEmpty
            ? 'Guest'
            : _nameController.text.trim(),
        age: _ageController.text.trim(),
        bio: _bioController.text.trim(),
        interests: _interests,
        openTo: _openTo,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: VennColors.border),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 16,
              color: VennColors.textPrimary,
            ),
          ),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _profileService.streamMyProfile(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? {};

          if (!_initialized && snapshot.hasData) {
            _nameController.text = (data['name'] ?? '').toString();
            _ageController.text = (data['age'] ?? '').toString();
            _bioController.text = (data['bio'] ?? '').toString();
            _photoUrls = List<String>.from(data['photoUrls'] ?? []);
            _interests = List<String>.from(data['interests'] ?? []);
            _openTo = List<String>.from(data['openTo'] ?? []);
            _initialized = true;
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Edit profile',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 40,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Changes are saved when you tap Save.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.textMuted,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Photos section
                  const Text(
                    'PHOTOS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tap to add  •  Long press to replace or delete',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PhotoGrid(
                    photoUrls: _photoUrls,
                    onUpdated: (urls) =>
                        setState(() => _photoUrls = urls),
                  ),

                  const SizedBox(height: 28),

                  _label('Name'),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: VennColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(hintText: 'Your name'),
                  ),

                  const SizedBox(height: 20),

                  _label('Age'),
                  TextField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: VennColors.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(hintText: 'Your age'),
                  ),

                  const SizedBox(height: 20),

                  _label('Bio'),
                  TextField(
                    controller: _bioController,
                    maxLines: 4,
                    style: const TextStyle(
                      color: VennColors.textPrimary,
                      fontSize: 15,
                      height: 1.6,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Tell people who you are...',
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Interests section
                  Row(
                    children: [
                      const Text(
                        'INTERESTS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_interests.isNotEmpty)
                        Text(
                          '${_interests.length} selected',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: kAllInterests.map((interest) {
                      final selected = _interests.contains(interest);
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (selected) {
                              _interests.remove(interest);
                            } else {
                              _interests.add(interest);
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.green.withOpacity(0.12)
                                : AppTheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.green.withOpacity(0.6)
                                  : VennColors.border,
                            ),
                          ),
                          child: Text(
                            interest,
                            style: TextStyle(
                              fontSize: 12,
                              color: selected
                                  ? VennColors.textPrimary
                                  : AppTheme.textMuted,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 28),

                  // Open To section
                  const Text(
                    'OPEN TO',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () {
                      IntentPickerSheet.show(
                        context,
                        selected: _openTo,
                        onChanged: (intents) =>
                            setState(() => _openTo = intents),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VennColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: VennColors.green.withOpacity(0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_openTo.isEmpty)
                            const Text(
                              'Tap to choose what you are open to',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                              ),
                            )
                          else
                            IntentBadgeRow(intents: _openTo),
                          const SizedBox(height: 6),
                          Text(
                            'Tap to edit',
                            style: TextStyle(
                              color: VennColors.green.withOpacity(0.7),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),

                  VennButton(
                    label: 'Save changes',
                    loading: _loading,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.textMuted,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
