import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/intent_recommendation_service.dart';
import '../../../core/services/intent_subscription_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import 'group_chat_page.dart';
import 'intent_subscriptions_page.dart';

/// Inbox of "this matches an intention you subscribed to" notifications.
///
/// Each doc lives at `users/{uid}/intentInbox/{groupId}` and is written
/// by the `notifyMatchingSubscribers` Cloud Function whenever a new group
/// is created in a category × city the user has subscribed to.
class IntentInboxPage extends StatelessWidget {
  const IntentInboxPage({super.key});

  String get _myUid => FirebaseAuth.instance.currentUser?.uid ?? '';

  Stream<QuerySnapshot<Map<String, dynamic>>> _stream() {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_myUid)
        .collection('intentInbox')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
  }

  Future<void> _markRead(String docId) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(_myUid)
        .collection('intentInbox')
        .doc(docId)
        .update({'read': true});
  }

  Future<void> _clearAll() async {
    final coll = FirebaseFirestore.instance
        .collection('users')
        .doc(_myUid)
        .collection('intentInbox');
    final snap = await coll.get();
    final batch = FirebaseFirestore.instance.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: VennColors.textPrimary,
                      size: 20,
                    ),
                  ),
                  Text(
                    'Matches for you',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      HapticFeedback.lightImpact();
                      await _clearAll();
                    },
                    child: const Text(
                      'Clear all',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _stream(),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.green,
                        strokeWidth: 2,
                      ),
                    );
                  }
                  final docs = snap.data?.docs ?? [];
                  // Empty inbox + no recommendations → show the quick-subscribe
                  // empty state. With recommendations, we still show them above
                  // the empty state so the page never feels dead.
                  if (docs.isEmpty) {
                    return _ForYouOrEmpty();
                  }
                  return CustomScrollView(
                    slivers: [
                      const SliverToBoxAdapter(child: _ForYouSection()),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        sliver: SliverList.separated(
                          itemCount: docs.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final doc = docs[i];
                            final data = doc.data();
                            return _InboxCard(
                              data: data,
                              onTap: () async {
                                await _markRead(doc.id);
                                if (!context.mounted) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => GroupChatPage(
                                      groupId: doc.id,
                                      groupName:
                                          (data['groupName'] ?? 'Group')
                                              .toString(),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

}

/// Shown when the inbox has no items. Wraps the recommendations row above
/// the existing quick-subscribe empty state, so the page never feels dead.
class _ForYouOrEmpty extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          const _ForYouSection(),
          const _EmptyInbox(),
        ],
      ),
    );
  }
}

class _EmptyInbox extends StatefulWidget {
  const _EmptyInbox();

  @override
  State<_EmptyInbox> createState() => _EmptyInboxState();
}

class _EmptyInboxState extends State<_EmptyInbox> {
  final _subService = IntentSubscriptionService();

  // Curated quick-subscribes — the categories most users will value first.
  static const _quickPicks = [
    'startup',
    'tech',
    'sports',
    'fitness',
    'study',
    'food',
  ];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔔', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 14),
            const Text(
              'Nothing here yet',
              style: TextStyle(
                color: VennColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap a category below to start getting pinged when '
              'someone posts an intention you care about.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 24),
            StreamBuilder<List<IntentSubscription>>(
              stream: _subService.streamMine(),
              builder: (context, snap) {
                final subs = snap.data ?? const [];
                final subbedCats = subs.map((s) => s.categoryId).toSet();

                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: _quickPicks.map((id) {
                    final cat = intentCategoryById(id);
                    if (cat == null) return const SizedBox.shrink();
                    final subbed = subbedCats.contains(id);
                    return GestureDetector(
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        if (subbed) {
                          // Best-effort: unsubscribe from any matching sub
                          // for this category (city or _any).
                          for (final s in subs.where(
                              (s) => s.categoryId == id)) {
                            await _subService.unsubscribe(
                              categoryId: id,
                              city: s.city,
                            );
                          }
                        } else {
                          // Subscribe "anywhere" for the quick pick.
                          await _subService.subscribe(categoryId: id);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: subbed
                              ? AppTheme.green.withOpacity(0.14)
                              : VennColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: subbed
                                ? AppTheme.green
                                : VennColors.border,
                            width: subbed ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(cat.emoji,
                                style: const TextStyle(fontSize: 14)),
                            const SizedBox(width: 6),
                            Text(
                              cat.label,
                              style: TextStyle(
                                color: subbed
                                    ? AppTheme.green
                                    : VennColors.onAccent,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              subbed
                                  ? Icons.check_circle
                                  : Icons.add_circle_outline,
                              size: 14,
                              color: subbed
                                  ? AppTheme.green
                                  : AppTheme.textMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 18),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const IntentSubscriptionsPage(),
                ),
              ),
              child: const Text(
                'Manage all subscriptions',
                style: TextStyle(color: AppTheme.green, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InboxCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  const _InboxCard({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final read = data['read'] as bool? ?? false;
    final groupName = (data['groupName'] ?? 'Group').toString();
    final intent = (data['intent'] ?? '').toString();
    final categoryId = (data['categoryId'] ?? '').toString();
    final city = (data['city'] ?? '').toString();
    final cat = intentCategoryById(categoryId);
    final emoji = cat?.emoji ?? '🎯';
    final catLabel = cat?.label ?? '';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: read
              ? VennColors.surface
              : AppTheme.green.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: read
                ? VennColors.border
                : AppTheme.green.withOpacity(0.5),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          groupName,
                          style: const TextStyle(
                            color: VennColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!read)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.green,
                          ),
                        ),
                    ],
                  ),
                  if (intent.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      intent,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    [if (catLabel.isNotEmpty) catLabel, if (city.isNotEmpty) city]
                        .join(' · '),
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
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
  }
}

/// Header bell button with an unread-count badge. Drop into any AppBar.
class _InboxBellButton extends StatelessWidget {
  final String myUid;

  const _InboxBellButton({required this.myUid});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(myUid)
          .collection('intentInbox')
          .where('read', isEqualTo: false)
          .limit(20)
          .snapshots(),
      builder: (context, snap) {
        final unread = snap.data?.docs.length ?? 0;
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const IntentInboxPage()),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 36,
                width: 36,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: VennColors.border),
                ),
                child: const Icon(
                  Icons.notifications_outlined,
                  color: AppTheme.textMuted,
                  size: 18,
                ),
              ),
              if (unread > 0)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.green,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.background,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: VennColors.onAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// Re-exported for use in groups_page.dart header
class InboxBellButton extends StatelessWidget {
  final String myUid;
  const InboxBellButton({super.key, required this.myUid});

  @override
  Widget build(BuildContext context) => _InboxBellButton(myUid: myUid);
}

// ── For You section ──────────────────────────────────────────────────────────

class _ForYouSection extends StatelessWidget {
  const _ForYouSection();

  @override
  Widget build(BuildContext context) {
    final service = IntentRecommendationService();
    return StreamBuilder<List<IntentRecommendation>>(
      stream: service.stream(limit: 8),
      builder: (context, snap) {
        final recs = snap.data ?? const [];
        if (recs.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    const Text('✨', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 6),
                    Text(
                      'FOR YOU',
                      style: TextStyle(
                        color: VennColors.green,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 138,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: recs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, i) =>
                      _ForYouCard(rec: recs[i]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ForYouCard extends StatelessWidget {
  final IntentRecommendation rec;
  const _ForYouCard({required this.rec});

  @override
  Widget build(BuildContext context) {
    final cat = intentCategoryById(rec.categoryId);
    final emoji = cat?.emoji ?? '🎯';
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => GroupChatPage(
              groupId: rec.groupId,
              groupName: rec.name,
            ),
          ),
        );
      },
      child: Container(
        width: 230,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              VennColors.green.withOpacity(0.10),
              VennColors.surface,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: VennColors.green.withOpacity(0.35),
          ),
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
                      color: VennColors.green,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              rec.intent.isNotEmpty ? rec.intent : rec.name,
              style: const TextStyle(
                color: VennColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              children: [
                if (rec.city.isNotEmpty) ...[
                  const Icon(Icons.location_city,
                      color: AppTheme.textMuted, size: 11),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      rec.city,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                const Icon(Icons.people_outline,
                    color: AppTheme.textMuted, size: 11),
                const SizedBox(width: 3),
                Text(
                  '${rec.memberCount}',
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
