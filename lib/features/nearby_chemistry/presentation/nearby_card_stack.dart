import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/ble_proximity_service.dart';
import '../../../core/services/nearby_chemistry_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/venn_avatar.dart';
import 'chemistry_chat_page.dart';
import 'chemistry_tools_sheet.dart';
import 'invite_sheet.dart';

class NearbyCardStack extends StatefulWidget {
  final List<VennDevice> devices;
  final NearbyChemistryService chemService;
  final String myUid;
  final int initialIndex;

  const NearbyCardStack({
    super.key,
    required this.devices,
    required this.chemService,
    required this.myUid,
    this.initialIndex = 0,
  });

  @override
  State<NearbyCardStack> createState() => _NearbyCardStackState();
}

class _NearbyCardStackState extends State<NearbyCardStack> {
  late int _currentIndex;
  late final PageController _pageController;
  final Map<String, Map<String, dynamic>> _profileCache = {};
  final Set<String> _likedUids = {};
  final Set<String> _invitedUids = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.devices.isEmpty ? 0 : widget.devices.length - 1,
    );
    _pageController = PageController(initialPage: _currentIndex);
    _loadProfiles();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadProfiles() async {
    for (final device in widget.devices) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(device.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() => _profileCache[device.uid] = doc.data()!);
      }
    }
  }

  Future<void> _anonymousLike(String uid) async {
    HapticFeedback.mediumImpact();
    setState(() => _likedUids.add(uid));

    final isMutual = await widget.chemService.sendAnonymousLike(uid);

    if (!mounted) return;

    if (isMutual) {
      _showMutualMatch(uid);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              '💚 Anonymous like sent — if they like you back you will both know'),
          backgroundColor: VennColors.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  void _showMutualMatch(String uid) {
    final name = _profileCache[uid]?['name'] ?? 'Someone';
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _MutualMatchSheet(
        name: name,
        uid: uid,
        chemService: widget.chemService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.devices.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        Text(
          '${widget.devices.length} ${widget.devices.length == 1 ? 'person' : 'people'} nearby',
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
        ),

        const SizedBox(height: 16),

        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: widget.devices.length,
            onPageChanged: (i) => setState(() => _currentIndex = i),
            itemBuilder: (context, index) {
              final device = widget.devices[index];
              final profile = _profileCache[device.uid];
              final liked = _likedUids.contains(device.uid);
              final invited = _invitedUids.contains(device.uid);

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _NearbyCard(
                  device: device,
                  profile: profile,
                  liked: liked,
                  invited: invited,
                  chemService: widget.chemService,
                  onLike: () => _anonymousLike(device.uid),
                  onInvite: () {
                    setState(() => _invitedUids.add(device.uid));
                    InviteSheet.show(
                      context,
                      targetUid: device.uid,
                      targetName: profile?['name'] ?? device.name,
                      chemService: widget.chemService,
                    );
                  },
                ),
              );
            },
          ),
        ),

        if (widget.devices.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.devices.length, (i) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: i == _currentIndex ? 20 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: i == _currentIndex
                        ? VennColors.green
                        : VennColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

// ── Nearby card ───────────────────────────────────────────────────────────────

class _NearbyCard extends StatelessWidget {
  final VennDevice device;
  final Map<String, dynamic>? profile;
  final bool liked;
  final bool invited;
  final VoidCallback onLike;
  final VoidCallback onInvite;
  final NearbyChemistryService chemService;

  const _NearbyCard({
    required this.device,
    required this.profile,
    required this.liked,
    required this.invited,
    required this.onLike,
    required this.onInvite,
    required this.chemService,
  });

  @override
  Widget build(BuildContext context) {
    final name = profile?['name'] ?? device.name;
    final age = profile?['age'] as String? ?? '';
    final bio = profile?['bio'] as String? ?? '';
    final photoUrl = profile?['photoUrl'] as String? ?? '';
    final score =
        (profile?['reputationScore'] as num?)?.toDouble() ?? 0.0;
    final tags = Map<String, int>.from(
      (profile?['reputationTags'] as Map<String, dynamic>?)
              ?.map((k, v) => MapEntry(k, (v as num).toInt())) ??
          {},
    );

    final topTags = tags.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final isVeryClose = device.isVeryClose;

    return Container(
      decoration: BoxDecoration(
        color: VennColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isVeryClose
              ? VennColors.green.withOpacity(0.5)
              : VennColors.border,
          width: isVeryClose ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isVeryClose
                ? VennColors.green.withOpacity(0.15)
                : Colors.black.withOpacity(0.3),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Avatar with proximity ring
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: isVeryClose
                            ? [
                                VennColors.greenDeep,
                                VennColors.green,
                                VennColors.greenBright,
                              ]
                            : [
                                VennColors.border,
                                VennColors.borderLight,
                              ],
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: VennColors.surface,
                      ),
                      child: VennAvatar(
                        name: name,
                        photoUrl:
                            photoUrl.isNotEmpty ? photoUrl : null,
                        size: 100,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    age.isNotEmpty ? '$name, $age' : name,
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),

                  const SizedBox(height: 6),

                  if (score > 0)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFF4C430),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          score.toStringAsFixed(1),
                          style: const TextStyle(
                            color: Color(0xFFF4C430),
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),

                  const SizedBox(height: 10),

                  if (topTags.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: topTags
                          .take(3)
                          .map((e) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: VennColors.green
                                      .withOpacity(0.1),
                                  borderRadius:
                                      BorderRadius.circular(20),
                                  border: Border.all(
                                    color: VennColors.green
                                        .withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  e.key,
                                  style: const TextStyle(
                                    color: VennColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),

                  const SizedBox(height: 10),

                  if (bio.isNotEmpty)
                    Text(
                      bio,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),

                  const Spacer(),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isVeryClose
                          ? VennColors.green.withOpacity(0.12)
                          : VennColors.teal.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isVeryClose
                            ? VennColors.green.withOpacity(0.4)
                            : VennColors.teal.withOpacity(0.3),
                      ),
                    ),
                    child: Text(
                      device.proximityLabel,
                      style: TextStyle(
                        color: isVeryClose
                            ? VennColors.green
                            : VennColors.teal,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Action buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: VennColors.surfaceUp,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
              border: Border(
                top: BorderSide(color: VennColors.border, width: 0.5),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    // Like
                    Expanded(
                      child: GestureDetector(
                        onTap: liked ? null : onLike,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 52,
                          decoration: BoxDecoration(
                            color: liked
                                ? VennColors.green.withOpacity(0.15)
                                : VennColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: liked
                                  ? VennColors.green.withOpacity(0.5)
                                  : VennColors.border,
                              width: liked ? 1.5 : 1,
                            ),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(liked ? '💚' : '🤍',
                                    style: const TextStyle(fontSize: 18)),
                                Text(
                                  liked ? 'Liked' : 'Like',
                                  style: TextStyle(
                                    color: liked
                                        ? VennColors.green
                                        : AppTheme.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Message
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          final chatId =
                              await chemService.acceptInvite(device.uid);
                          if (!context.mounted) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChemistryChatPage(
                                chatId: chatId ?? '${device.uid}_chat',
                                otherUid: device.uid,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: VennColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: VennColors.border),
                          ),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('💬',
                                    style: TextStyle(fontSize: 18)),
                                Text(
                                  'Message',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    // Games
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          ChemistryToolsSheet.show(
                            context,
                            chemService: chemService,
                            otherName: profile?['name'] ?? device.name,
                            onSendMessage: (msg) async {
                              await chemService.acceptInvite(device.uid);
                            },
                          );
                        },
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: VennColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: VennColors.border),
                          ),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('🎮',
                                    style: TextStyle(fontSize: 18)),
                                Text(
                                  'Games',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Invite
                    Expanded(
                      child: GestureDetector(
                        onTap: invited ? null : onInvite,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: invited
                                ? null
                                : const LinearGradient(
                                    colors: [
                                      VennColors.greenDeep,
                                      VennColors.green,
                                    ],
                                  ),
                            color: invited ? VennColors.surface : null,
                            borderRadius: BorderRadius.circular(16),
                            border: invited
                                ? Border.all(color: VennColors.border)
                                : null,
                            boxShadow: invited
                                ? null
                                : [
                                    BoxShadow(
                                      color: VennColors.green
                                          .withOpacity(0.3),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  invited ? '✅' : '👋',
                                  style: const TextStyle(fontSize: 18),
                                ),
                                Text(
                                  invited ? 'Invited' : 'Invite',
                                  style: TextStyle(
                                    color: invited
                                        ? AppTheme.textMuted
                                        : Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Mutual match sheet ────────────────────────────────────────────────────────

class _MutualMatchSheet extends StatelessWidget {
  final String name;
  final String uid;
  final NearbyChemistryService chemService;

  const _MutualMatchSheet({
    required this.name,
    required this.uid,
    required this.chemService,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0A1A0D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('💚', style: TextStyle(fontSize: 64)),

          const SizedBox(height: 20),

          Text(
            'Mutual match!',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 32,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'You and $name both liked each other.\nSay something.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 14,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 28),

          GestureDetector(
            onTap: () async {
              final chatId = await chemService.acceptInvite(uid);
              if (!context.mounted) return;
              Navigator.of(context).pop();
              if (chatId != null) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChemistryChatPage(
                      chatId: chatId,
                      otherUid: uid,
                    ),
                  ),
                );
              }
            },
            child: Container(
              width: double.infinity,
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    VennColors.greenDeep,
                    VennColors.green,
                    VennColors.greenBright,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: VennColors.green.withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Center(
                child: Text(
                  '✨ Open Chemistry Chat',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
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
