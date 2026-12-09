import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/match_service.dart';
import '../../../core/services/chat_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/rate_user_sheet.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../chat/presentation/chat_page.dart';
import '../../profile/presentation/public_profile_page.dart';

class MatchesPage extends StatefulWidget {
  const MatchesPage({super.key});

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _matchService = MatchService();
  final _chatService = ChatService();
  final _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Text(
                    'Matches',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 36,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF2A2A45)),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicator: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      labelColor: Colors.white,
                      unselectedLabelColor: AppTheme.textMuted,
                      labelStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      tabs: const [
                        Tab(text: 'My Matches'),
                        Tab(text: 'Discover'),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _MyMatchesTab(
                        myUid: _myUid,
                        matchService: _matchService,
                        chatService: _chatService,
                      ),
                      _DiscoverTab(
                        myUid: _myUid,
                        matchService: _matchService,
                      ),
                    ],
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

// ── My Matches Tab ────────────────────────────────────────────────────────────

class _MyMatchesTab extends StatelessWidget {
  final String myUid;
  final MatchService matchService;
  final ChatService chatService;

  const _MyMatchesTab({
    required this.myUid,
    required this.matchService,
    required this.chatService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>> >(
      stream: matchService.streamMyMatches(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: AppTheme.rose,
              strokeWidth: 2,
            ),
          );
        }

        final matches = snapshot.data?.docs ?? [];

        if (matches.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF2A2A45)),
                  ),
                  child: const Icon(
                    Icons.favorite_border_rounded,
                    color: AppTheme.textMuted,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'No matches yet',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Start liking people nearby\nto get matches.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            Expanded(
              child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          itemCount: matches.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final doc = matches[index];
            final data = doc.data();
            final names = Map<String, dynamic>.from(
                data['participantNames'] ?? {});
            final seen = List<String>.from(data['seen'] ?? []);
            final isNew = !seen.contains(myUid);

            String otherName = 'Match';
            String otherUid = '';
            for (final entry in names.entries) {
              if (entry.key != myUid) {
                otherUid = entry.key;
                otherName = entry.value.toString();
              }
            }

            return GestureDetector(
              onTap: () async {
                HapticFeedback.lightImpact();
                await matchService.markMatchSeen(doc.id);
                if (!context.mounted) return;
                final chatId = await chatService.createOrOpenChat(
                  otherUserId: otherUid,
                  otherUserName: otherName,
                  firstMessage: '',
                );
                if (!context.mounted) return;
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatPage(
                      chatId: chatId,
                      otherUserName: otherName,
                      otherUserId: otherUid,
                    ),
                  ),
                );
              },
              onLongPress: () {
                HapticFeedback.mediumImpact();
                RateUserSheet.show(
                  context,
                  targetUid: otherUid,
                  targetName: otherName,
                  ratingContext: 'match',
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isNew
                        ? AppTheme.rose.withOpacity(0.4)
                        : const Color(0xFF2A2A45),
                  ),
                  boxShadow: isNew
                      ? [
                          BoxShadow(
                            color: AppTheme.rose.withOpacity(0.1),
                            blurRadius: 12,
                          )
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    // ── Avatar ─────────────────────────────────
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PublicProfilePage(
                            uid: otherUid,
                            name: otherName,
                          ),
                        ));
                      },
                      child: VennAvatar(
                        name: otherName,
                        size: 50,
                        showOnlineDot: isNew,
                        isOnline: isNew,
                      ),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            otherName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isNew ? 'New match! Say hello 👋' : 'Tap to chat',
                            style: TextStyle(
                              fontSize: 12,
                              color: isNew
                                  ? AppTheme.rose
                                  : AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (isNew)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFE8426A),
                              Color(0xFF9B1D6A),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'New',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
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
        ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'Long press a match to rate them',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Discover Tab ──────────────────────────────────────────────────────────────

class _DiscoverTab extends StatelessWidget {
  final String myUid;
  final MatchService matchService;

  const _DiscoverTab({
    required this.myUid,
    required this.matchService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>> >(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('isVisible', isEqualTo: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: AppTheme.rose,
              strokeWidth: 2,
            ),
          );
        }

        final users = (snapshot.data?.docs ?? [])
            .where((doc) => doc.id != myUid)
            .toList();

        if (users.isEmpty) {
          return const Center(
            child: Text(
              'No one nearby right now.',
              style: TextStyle(color: AppTheme.textMuted),
            ),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: users.length,
          itemBuilder: (context, index) {
            final doc = users[index];
            final data = doc.data();
            final name = (data['name'] ?? 'User').toString();
            final age = (data['age'] ?? '').toString();
            final bio = (data['bio'] ?? '').toString();
            final photoUrl = (data['photoUrl'] ?? '').toString();

            return GestureDetector(
              onTap: () async {
                HapticFeedback.mediumImpact();
                final isMatch = await matchService.likeUser(
                  otherUserId: doc.id,
                  otherUserName: name,
                );
                if (!context.mounted) return;
                if (isMatch) {
                  showDialog(
                    context: context,
                    builder: (_) => Dialog(
                      backgroundColor: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppTheme.rose.withOpacity(0.4),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.favorite_rounded,
                              color: AppTheme.rose,
                              size: 48,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              "It's a Match!",
                              style: GoogleFonts.cormorantGaramond(
                                fontSize: 30,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'You and $name liked each other.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 24),
                            GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                width: double.infinity,
                                height: 46,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFE8426A),
                                      Color(0xFF9B1D6A),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Center(
                                  child: Text(
                                    'Awesome!',
                                    style: TextStyle(
                                      color: Colors.white,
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
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF2A2A45)),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Avatar ───────────────────────────────────
                    VennAvatar(
                      name: name,
                      photoUrl: photoUrl,
                      size: 52,
                    ),

                    const SizedBox(height: 12),

                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    if (age.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        age,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.rose,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Expanded(
                      child: Text(
                        bio.isEmpty ? 'No bio yet.' : bio,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                          height: 1.4,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE8426A), Color(0xFF9B1D6A)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.favorite_rounded,
                              color: Colors.white, size: 14),
                          SizedBox(width: 5),
                          Text(
                            'Like',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}