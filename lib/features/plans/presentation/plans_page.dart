import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import 'create_plan_page.dart';
import 'plan_widgets.dart';

/// Home: small real-life plans near you. No feed, no likes, no swiping —
/// just "here's what's on, who's going, are you in?".
class PlansPage extends StatefulWidget {
  const PlansPage({super.key});

  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  final _groupService = GroupService();
  String? _categoryId;
  late Stream<List<DocumentSnapshot<Map<String, dynamic>>>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = _groupService.streamPlans();
  }

  void _setCategory(String? id) {
    setState(() {
      _categoryId = id;
      _stream = _groupService.streamPlans(categoryId: id);
    });
  }

  Future<void> _startPlan() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CreatePlanPage(initialCategoryId: _categoryId),
      ),
    );
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final firstName = (FirebaseAuth.instance.currentUser?.displayName ?? '')
        .split(' ')
        .first;

    return Scaffold(
      backgroundColor: VennColors.cream,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startPlan,
        backgroundColor: VennColors.ink,
        foregroundColor: VennColors.cream,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.add_rounded),
        label: Text('Start a plan',
            style: VennType.body(
                size: 15, weight: FontWeight.w700, color: VennColors.cream)),
      ),
      body: StreamBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
        stream: _stream,
        builder: (context, snap) {
          final docs = snap.data ?? const [];
          final sections = <String, List<DocumentSnapshot<Map<String, dynamic>>>>{};
          for (final d in docs) {
            final key = planSection(GroupService.planStart(d.data() ?? {}));
            sections.putIfAbsent(key, () => []).add(d);
          }
          const order = ['Today', 'Tomorrow', 'This week', 'Later'];

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('venn',
                                style: VennType.display(
                                    size: 22, color: VennColors.orange)),
                            const Spacer(),
                            Text(
                              firstName.isEmpty
                                  ? _greeting
                                  : '$_greeting, $firstName',
                              style: VennType.body(
                                  size: 13.5, color: VennColors.textMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Get off your phone.\nHere\'s what\'s on.',
                          style: VennType.display(size: 34, height: 1.05),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Small plans with real people near you. Join one, '
                          'or start your own in 20 seconds.',
                          style: VennType.body(
                              size: 15,
                              height: 1.4,
                              color: VennColors.textSecondary),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    children: [
                      _CategoryChip(
                        label: 'All',
                        emoji: '✨',
                        active: _categoryId == null,
                        onTap: () => _setCategory(null),
                      ),
                      for (final c in kIntentCategories)
                        _CategoryChip(
                          label: c.label,
                          emoji: c.emoji,
                          active: _categoryId == c.id,
                          onTap: () => _setCategory(c.id),
                        ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              if (snap.connectionState == ConnectionState.waiting &&
                  docs.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snap.hasError)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(
                    title: "Couldn't load plans",
                    body: 'Check your connection and try again.',
                    onStart: null,
                  ),
                )
              else if (docs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(
                    title: _categoryId == null
                        ? 'Nothing planned yet'
                        : 'No ${intentCategoryById(_categoryId!)?.label.toLowerCase() ?? ''} plans yet',
                    body: 'Be the one who starts it. Most people are just '
                        'waiting for someone to ask.',
                    onStart: _startPlan,
                  ),
                )
              else
                for (final key in order)
                  if (sections[key] != null) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
                        child: Row(
                          children: [
                            Text(key, style: VennType.display(size: 22)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: VennColors.surfaceUp,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('${sections[key]!.length}',
                                  style: VennType.body(
                                      size: 12.5,
                                      weight: FontWeight.w700,
                                      color: VennColors.textSecondary)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      sliver: SliverList.separated(
                        itemCount: sections[key]!.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (_, i) =>
                            PlanCard(doc: sections[key]![i]),
                      ),
                    ),
                  ],
              const SliverToBoxAdapter(child: SizedBox(height: 110)),
            ],
          );
        },
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final String emoji;
  final bool active;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.emoji,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? VennColors.orange : VennColors.surface,
            borderRadius: BorderRadius.circular(21),
            border: Border.all(
              color: active ? VennColors.orange : VennColors.border,
            ),
          ),
          child: Text(
            '$emoji  $label',
            style: VennType.body(
              size: 14,
              weight: FontWeight.w600,
              color: active ? VennColors.onAccent : VennColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback? onStart;

  const _EmptyState({
    required this.title,
    required this.body,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: VennColors.sunTint,
              shape: BoxShape.circle,
            ),
            child: const Text('☀️', style: TextStyle(fontSize: 38)),
          ),
          const SizedBox(height: 18),
          Text(title,
              textAlign: TextAlign.center,
              style: VennType.display(size: 24)),
          const SizedBox(height: 8),
          Text(body,
              textAlign: TextAlign.center,
              style: VennType.body(
                  size: 15, height: 1.4, color: VennColors.textSecondary)),
          if (onStart != null) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Start a plan'),
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
