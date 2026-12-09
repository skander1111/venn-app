import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/chat_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/venn_avatar.dart';
import 'chat_page.dart';
import '../../profile/presentation/public_profile_page.dart';

class ChatsListPage extends StatelessWidget {
  const ChatsListPage({super.key});

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final now = DateTime.now();
    final date = timestamp.toDate();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Text(
                    'Messages',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 36,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>> >(
                    stream: chatService.streamMyChats(),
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

                      final docs = snapshot.data?.docs.toList() ?? [];

                      docs.sort((a, b) {
                        final aTime =
                            a.data()['lastMessageAt'] as Timestamp?;
                        final bTime =
                            b.data()['lastMessageAt'] as Timestamp?;
                        if (aTime == null && bTime == null) return 0;
                        if (aTime == null) return 1;
                        if (bTime == null) return -1;
                        return bTime.toDate().compareTo(aTime.toDate());
                      });

                      if (docs.isEmpty) {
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
                                  border: Border.all(
                                      color: const Color(0xFF2A2A45)),
                                ),
                                child: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: AppTheme.textMuted,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'No messages yet',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Match with someone to\nstart a conversation.',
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

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: docs.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final doc = docs[index];
                          final data = doc.data();

                          final participantNames =
                              Map<String, dynamic>.from(
                                  data['participantNames'] ?? {});
                          final participants = List<String>.from(
                              data['participants'] ?? []);

                          String otherUserName = 'Chat';
                          String otherUid = '';

                          for (final uid in participants) {
                            if (uid != myUid) {
                              otherUid = uid;
                              otherUserName =
                                  (participantNames[uid] ?? 'Chat')
                                      .toString();
                            }
                          }

                          final lastMsg =
                              (data['lastMessage'] ?? '').toString();
                          final timeStr = _formatTime(
                              data['lastMessageAt'] as Timestamp?);
                          final readBy =
                              List<String>.from(data['readBy'] ?? []);
                          final hasUnread = myUid != null &&
                              !readBy.contains(myUid) &&
                              lastMsg.isNotEmpty;

                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ChatPage(
                                    chatId: doc.id,
                                    otherUserName: otherUserName,
                                    otherUserId: otherUid,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: hasUnread
                                      ? AppTheme.rose.withOpacity(0.3)
                                      : const Color(0xFF2A2A45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  // ── Avatar ───────────────────────
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => PublicProfilePage(
                                            uid: otherUid,
                                            name: otherUserName,
                                          ),
                                        ),
                                      );
                                    },
                                    child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                                      future: FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(otherUid)
                                          .get(),
                                      builder: (context, snap) {
                                        final photos = List<String>.from(
                                          snap.data?.data()?['photoUrls'] ?? [],
                                        );
                                        final photoUrl = photos.isNotEmpty ? photos.first : null;
                                        return VennAvatar(
                                          name: otherUserName,
                                          photoUrl: photoUrl,
                                          size: 50,
                                          showOnlineDot: true,
                                          isOnline: true,
                                        );
                                      },
                                    ),
                                  ),

                                  const SizedBox(width: 14),

                                  // ── Name + last message ──────────
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          otherUserName,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: hasUnread
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          lastMsg.isEmpty
                                              ? 'Say hello 👋'
                                              : lastMsg,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: hasUnread
                                                ? Colors.white
                                                    .withOpacity(0.8)
                                                : AppTheme.textMuted,
                                            fontWeight: hasUnread
                                                ? FontWeight.w500
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(width: 10),

                                  // ── Time + unread dot ────────────
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        timeStr,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: hasUnread
                                              ? AppTheme.rose
                                              : AppTheme.textMuted,
                                          fontWeight: hasUnread
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      if (hasUnread)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: AppTheme.rose,
                                          ),
                                        )
                                      else
                                        const SizedBox(
                                            width: 8, height: 8),
                                    ],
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