import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/chat_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/venn_avatar.dart';
import '../../../core/services/group_service.dart';
import '../../plans/presentation/plan_widgets.dart';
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
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Text('Chats', style: VennType.display(size: 34)),
                ),

                const SizedBox(height: 14),

                // Plan chats (they close a day after the plan)
                const _MyPlansStrip(),

                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 6, 24, 8),
                  child: Text(
                    'DIRECT MESSAGES',
                    style: VennType.body(
                      size: 12,
                      weight: FontWeight.w700,
                      color: VennColors.textMuted,
                    ).copyWith(letterSpacing: 0.8),
                  ),
                ),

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
                                      color: VennColors.border),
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
                                  color: VennColors.textPrimary,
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
                                      : VennColors.border,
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
                                            color: VennColors.textPrimary,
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
                                                ? VennColors.textPrimary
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

/// Horizontal strip of the plans I'm in — the main chats in Venn.
class _MyPlansStrip extends StatelessWidget {
  const _MyPlansStrip();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
      stream: GroupService().streamMyPlans(),
      builder: (context, snap) {
        final plans = snap.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'YOUR PLANS',
                style: VennType.body(
                  size: 12,
                  weight: FontWeight.w700,
                  color: VennColors.textMuted,
                ).copyWith(letterSpacing: 0.8),
              ),
            ),
            if (plans.isEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: VennColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: VennColors.border),
                ),
                child: Text(
                  "You're not in any plans yet. Join one from the Plans tab "
                  '— its chat shows up here.',
                  style: VennType.body(
                      size: 13.5, height: 1.4, color: VennColors.textSecondary),
                ),
              )
            else
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  itemCount: plans.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final data = plans[i].data() ?? const <String, dynamic>{};
                    final title = (data['name'] ?? 'Plan').toString();
                    final last = (data['lastMessage'] ?? '').toString();
                    return GestureDetector(
                      onTap: () => openPlanChat(context, plans[i].id, title),
                      child: Container(
                        width: 210,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: VennColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: VennColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text((data['activityEmoji'] ?? '✨').toString(),
                                    style: const TextStyle(fontSize: 20)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: VennType.display(size: 15),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              planTimeLabel(GroupService.planStart(data)),
                              style: VennType.body(
                                  size: 12,
                                  weight: FontWeight.w700,
                                  color: VennColors.orange),
                            ),
                            const Spacer(),
                            Text(
                              last.isEmpty ? 'Say hi to the group 👋' : last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VennType.body(
                                  size: 12.5, color: VennColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
