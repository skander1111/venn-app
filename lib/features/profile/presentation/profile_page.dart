import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../plans/presentation/create_plan_page.dart';
import '../../groups/presentation/group_chat_page.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../../core/widgets/reputation_badge.dart';
import '../../../core/widgets/reputation_context_card.dart';
import '../../../core/widgets/reputation_tags_row.dart';
import '../../settings/presentation/delete_account_page.dart';
import '../../settings/presentation/discovery_mode_page.dart';
import '../../settings/presentation/language_page.dart';
import '../../settings/presentation/legal_page.dart';
import 'edit_profile_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _profileService = ProfileService();
  final _picker = ImagePicker();
  bool _uploadingPhoto = false;

  Future<void> _pickAndUploadPhoto() async {
    // Not available on web/Chrome
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo upload requires the Android app.'),
        ),
      );
      return;
    }

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 800,
    );
    if (picked == null) return;

    setState(() => _uploadingPhoto = true);
    try {
      await _profileService.uploadProfilePhoto(File(picked.path));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Photo updated ✓'),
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
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _profileService.streamMyProfile(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppTheme.rose,
                strokeWidth: 2,
              ),
            );
          }

          final data = snapshot.data?.data() ?? {};
          final name = (data['name'] ?? '').toString();
          final age = (data['age'] ?? '').toString();
          final bio = (data['bio'] ?? '').toString();
          final photoUrl = (data['photoUrl'] ?? '').toString();
          final rawPhotoUrls = List<String>.from(data['photoUrls'] ?? []);
          final photoUrls = rawPhotoUrls.where((u) => u.isNotEmpty).take(3).toList();
          if (photoUrls.isEmpty && photoUrl.isNotEmpty) photoUrls.add(photoUrl);
          final isVisible = data['isVisible'] as bool? ?? true;
          final discoveryMode = (data['discoveryMode'] ?? 'both').toString();
          final s = S.of(context);

          return Stack(
            children: [
              // Ambient glow
              Positioned(
                top: -60,
                right: -60,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppTheme.rose.withOpacity(0.07),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row
                      Row(
                        children: [
                          Text(
                            s.sectionProfile,
                            style: GoogleFonts.bricolageGrotesque(
                              fontSize: 36,
                              fontWeight: FontWeight.w600,
                              color: VennColors.textPrimary,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const Spacer(),
                          // Edit button
                          GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const EditProfilePage(),
                              ),
                            ),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: VennColors.border),
                              ),
                              child: const Icon(
                                Icons.edit_outlined,
                                color: VennColors.textPrimary,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Sign out button
                          GestureDetector(
                            onTap: _signOut,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: VennColors.border),
                              ),
                              child: const Icon(
                                Icons.logout_rounded,
                                color: AppTheme.textMuted,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // Stacked photos (Tinder style) or avatar
                      if (photoUrls.isNotEmpty) ...[
                        ...photoUrls.asMap().entries.map((e) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: e.key < photoUrls.length - 1 ? 10 : 0,
                            ),
                            child: AspectRatio(
                              aspectRatio: 4 / 5,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CachedNetworkImage(
                                      imageUrl: e.value,
                                      fit: BoxFit.cover,
                                      placeholder: (_, __) =>
                                          Container(color: AppTheme.surface),
                                    ),
                                    if (e.key == 0) ...[
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          height: 140,
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.bottomCenter,
                                              end: Alignment.topCenter,
                                              colors: [
                                                Color(0xB3141414),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 16,
                                        left: 16,
                                        right: 16,
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                name.isNotEmpty
                                                    ? name
                                                    : 'Your Name',
                                                style: GoogleFonts
                                                    .bricolageGrotesque(
                                                  fontSize: 32,
                                                  fontWeight: FontWeight.w600,
                                                  color: VennColors.onAccent,
                                                ),
                                              ),
                                            ),
                                            if (age.isNotEmpty)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.rose
                                                      .withOpacity(0.9),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  age,
                                                  style: const TextStyle(
                                                    color: VennColors.onAccent,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      // Upload button overlay
                                      Positioned(
                                        top: 12,
                                        right: 12,
                                        child: GestureDetector(
                                          onTap: _pickAndUploadPhoto,
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [
                                                  VennColors.orange,
                                                  VennColors.orangeDeep,
                                                ],
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: _uploadingPhoto
                                                ? const Padding(
                                                    padding: EdgeInsets.all(8),
                                                    child:
                                                        CircularProgressIndicator(
                                                      color: VennColors.onAccent,
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons.camera_alt_rounded,
                                                    color: VennColors.textPrimary,
                                                    size: 16,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (photoUrls.length > 1)
                                      Positioned(
                                        top: 10,
                                        left: 10,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '${e.key + 1} / ${photoUrls.length}',
                                            style: const TextStyle(
                                              color: VennColors.onAccent,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 20),
                      ] else ...[
                        Center(
                          child: GestureDetector(
                            onTap: _pickAndUploadPhoto,
                            child: Stack(
                              children: [
                                VennAvatar(
                                  name: name,
                                  photoUrl: photoUrl,
                                  size: 90,
                                  showOnlineDot: true,
                                  isOnline: isVisible,
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          VennColors.orange,
                                          VennColors.orangeDeep,
                                        ],
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppTheme.background,
                                        width: 2,
                                      ),
                                    ),
                                    child: _uploadingPhoto
                                        ? const Padding(
                                            padding: EdgeInsets.all(6),
                                            child: CircularProgressIndicator(
                                              color: VennColors.textPrimary,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.camera_alt_rounded,
                                            color: VennColors.textPrimary,
                                            size: 14,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Name section (only shown when no photos — name is in overlay when photos exist)
                      if (photoUrls.isEmpty) ...[
                        Center(
                          child: Column(
                            children: [
                              Text(
                                name.isNotEmpty ? name : 'Your Name',
                                style: GoogleFonts.bricolageGrotesque(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w600,
                                  color: VennColors.textPrimary,
                                ),
                              ),
                              if (age.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  age,
                                  style: const TextStyle(
                                    color: AppTheme.rose,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                              if (bio.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  bio,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                      ] else
                        const SizedBox(height: 8),

                      const SizedBox(height: 20),

                      // ── Reputation section ──────────────────────────────────────
                      Text(
                        s.sectionReputation,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: VennColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ReputationBadge(
                                  score: (data['reputationScore'] as num?)
                                          ?.toDouble() ?? 0.0,
                                  count: (data['reputationCount'] as num?)
                                          ?.toInt() ?? 0,
                                ),
                                const Spacer(),
                                Text(
                                  '${(data['reputationCount'] as num?)?.toInt() ?? 0} ratings',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ReputationTagsRow(
                              tags: Map<String, int>.from(
                                (data['reputationTags'] as Map<String, dynamic>?)
                                    ?.map((k, v) => MapEntry(k, (v as num).toInt())) ?? {},
                              ),
                              maxTags: 6,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Context micro-scores
                      Builder(builder: (context) {
                        final card = ReputationContextCard.buildIfNeeded(
                          data: data,
                        );
                        if (card == null) return const SizedBox.shrink();
                        return card;
                      }),

                      const SizedBox(height: 24),

                      // My open intentions
                      const _MyIntentionsSection(),

                      const SizedBox(height: 32),

                      // Hide reputation toggle (free for everyone)
                      ...[
                        const SizedBox(height: 8),
                        _SettingsTile(
                          icon: Icons.shield_rounded,
                          iconColor: VennColors.green,
                          title: s.hideReputation,
                          subtitle: s.hideReputationSub,
                          trailing: Switch(
                            value: data['hideReputation'] as bool? ?? false,
                            activeColor: VennColors.green,
                            onChanged: (val) {
                              HapticFeedback.lightImpact();
                              FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(FirebaseAuth.instance.currentUser?.uid)
                                  .update({'hideReputation': val});
                            },
                          ),
                          onTap: () {
                            final current =
                                data['hideReputation'] as bool? ?? false;
                            HapticFeedback.lightImpact();
                            FirebaseFirestore.instance
                                .collection('users')
                                .doc(FirebaseAuth.instance.currentUser?.uid)
                                .update({'hideReputation': !current});
                          },
                        ),
                      ],

                      const SizedBox(height: 32),

                      // Settings section
                      Text(
                        s.sectionSettings,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Visibility toggle
                      _SettingsTile(
                        icon: isVisible
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        iconColor: isVisible
                            ? VennColors.leaf
                            : AppTheme.textMuted,
                        title: isVisible ? s.visibleToOthers : s.invisible,
                        subtitle: isVisible ? s.visibleSub : s.invisibleSub,
                        trailing: Switch(
                          value: isVisible,
                          activeColor: AppTheme.rose,
                          onChanged: (val) {
                            HapticFeedback.lightImpact();
                            _profileService.updateVisibility(val);
                          },
                        ),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _profileService.updateVisibility(!isVisible);
                        },
                      ),

                      const SizedBox(height: 8),

                      // Discovery mode
                      _SettingsTile(
                        icon: Icons.radar_rounded,
                        iconColor: AppTheme.rose,
                        title: s.discoveryMode,
                        subtitle: s.discoveryModeLabel(discoveryMode),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.textMuted,
                          size: 20,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DiscoveryModePage(),
                          ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      Text(
                        s.sectionAccount,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Language
                      _SettingsTile(
                        icon: Icons.language_rounded,
                        iconColor: AppTheme.green,
                        title: s.language,
                        subtitle: s.languageSub,
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.textMuted,
                          size: 20,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LanguagePage(),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Privacy Policy
                      _SettingsTile(
                        icon: Icons.privacy_tip_outlined,
                        iconColor: AppTheme.blue,
                        title: s.privacyPolicy,
                        subtitle: s.privacyPolicySub,
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.textMuted,
                          size: 20,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const LegalPage(type: LegalPageType.privacy),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Terms of Service
                      _SettingsTile(
                        icon: Icons.description_outlined,
                        iconColor: AppTheme.blue,
                        title: s.terms,
                        subtitle: s.termsSub,
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.textMuted,
                          size: 20,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const LegalPage(type: LegalPageType.terms),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Sign out
                      _SettingsTile(
                        icon: Icons.logout_rounded,
                        iconColor: AppTheme.textMuted,
                        title: s.signOut,
                        subtitle: s.signOutSub,
                        trailing: const SizedBox.shrink(),
                        onTap: _signOut,
                      ),

                      const SizedBox(height: 8),

                      // Delete account
                      _SettingsTile(
                        icon: Icons.delete_forever_rounded,
                        iconColor: Colors.red,
                        title: s.deleteAccount,
                        subtitle: s.deleteAccountSub,
                        trailing: const SizedBox.shrink(),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DeleteAccountPage(),
                          ),
                        ),
                      ),
                    ],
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

// ── Settings tile ─────────────────────────────────────────────────────────────

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VennColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: VennColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

// ── My open intentions ──────────────────────────────────────────────────────

class _MyIntentionsSection extends StatelessWidget {
  const _MyIntentionsSection();

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) return const SizedBox.shrink();

    final groupService = GroupService();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'MY PLANS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const CreatePlanPage(),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.add, color: VennColors.green, size: 14),
                  SizedBox(width: 4),
                  Text(
                    'New',
                    style: TextStyle(
                      color: VennColors.green,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
          stream: groupService.streamMyPlans(),
          builder: (context, snap) {
            final groups = snap.data ?? const [];
            if (groups.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: VennColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VennColors.border),
                ),
                child: const Text(
                  'No plans yet. Tap "New" to start one.',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              );
            }
            return SizedBox(
              height: 110,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: groups.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final doc = groups[i];
                  final data = doc.data() ?? const <String, dynamic>{};
                  return _MyIntentionCard(
                    groupId: doc.id,
                    data: data,
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _MyIntentionCard extends StatelessWidget {
  final String groupId;
  final Map<String, dynamic> data;

  const _MyIntentionCard({required this.groupId, required this.data});

  @override
  Widget build(BuildContext context) {
    final name = (data['name'] ?? 'Group').toString();
    final intent = (data['intent'] ?? '').toString();
    final categoryId = (data['categoryId'] ?? '').toString();
    final city = (data['city'] ?? '').toString();
    final cat = intentCategoryById(categoryId);
    final emoji = cat?.emoji ?? (data['activityEmoji'] ?? '🎯').toString();
    final memberCount =
        (data['memberIds'] as List<dynamic>?)?.length ?? 0;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => GroupChatPage(
            groupId: groupId,
            groupName: name,
          ),
        ),
      ),
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: VennColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    cat?.label ?? '',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              intent.isEmpty ? name : intent,
              style: const TextStyle(
                color: VennColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              children: [
                if (city.isNotEmpty) ...[
                  const Icon(Icons.location_city,
                      color: AppTheme.textMuted, size: 11),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      city,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                const Icon(Icons.people_outline,
                    color: AppTheme.textMuted, size: 11),
                const SizedBox(width: 3),
                Text(
                  '$memberCount',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

