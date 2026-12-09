import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/events_service.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/intent_subscription_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../events/presentation/event_detail_page.dart';
import 'create_group_page.dart';
import 'group_chat_page.dart';
import 'intent_inbox_page.dart';
import 'intent_subscriptions_page.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});

  /// Shared prefs key — read by HomeShell on first launch and by GroupsPage
  /// itself, so the intro fires exactly once across either entry point.
  static const intentIntroPrefsKey = 'venn_seen_intent_intro_v1';

  /// Show the one-time pivot intro sheet. Caller is responsible for the
  /// "have I shown this already?" check via [intentIntroPrefsKey].
  static Future<void> showIntentIntro(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: VennColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _IntentIntroSheet(),
    );
  }

  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _groupService = GroupService();
  final _myUid =
      FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _canAccess = true;
  // Currently selected category id (null = All). Drives the chip strip.
  String? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _checkAccess();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowIntentIntro();
    });
  }

  Future<void> _maybeShowIntentIntro() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(GroupsPage.intentIntroPrefsKey) == true) return;
    if (!mounted) return;

    await GroupsPage.showIntentIntro(context);
    await prefs.setBool(GroupsPage.intentIntroPrefsKey, true);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkAccess() async {
    final canAccess = await _groupService.canAccessGroups();
    if (mounted) setState(() => _canAccess = canAccess);
  }

  @override
  Widget build(BuildContext context) {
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
                    AppTheme.green.withOpacity(0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      24, 20, 16, 0),
                  child: Row(
                    children: [
                      Text(
                        'Groups',
                        style:
                            GoogleFonts.cormorantGaramond(
                          fontSize: 36,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const Spacer(),
                      // Inbox bell — matched intentions land here
                      InboxBellButton(myUid: _myUid),
                      const SizedBox(width: 8),
                      // Subscription manager
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const IntentSubscriptionsPage(),
                          ),
                        ),
                        child: Container(
                          height: 36,
                          width: 36,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: const Color(0xFF1E3A50)),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: AppTheme.textMuted,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _canAccess
                            ? () =>
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const CreateGroupPage(),
                                  ),
                                )
                            : null,
                        child: Container(
                          height: 36,
                          padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 14),
                          decoration: BoxDecoration(
                            gradient: _canAccess
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF06D6A0),
                                      Color(0xFF4CC9F0),
                                    ],
                                  )
                                : null,
                            color: _canAccess
                                ? null
                                : AppTheme.surface,
                            borderRadius:
                                BorderRadius.circular(10),
                            border: _canAccess
                                ? null
                                : Border.all(
                                    color: const Color(
                                        0xFF1E3A50)),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.add_rounded,
                                color: _canAccess
                                    ? Colors.white
                                    : AppTheme.textMuted,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Create',
                                style: TextStyle(
                                  color: _canAccess
                                      ? Colors.white
                                      : AppTheme.textMuted,
                                  fontSize: 13,
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                if (!_canAccess)
                  _LockedBanner()
                else ...[
                  // Tab bar
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius:
                            BorderRadius.circular(12),
                        border: Border.all(
                            color:
                                const Color(0xFF1E3A50)),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicator: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF06D6A0),
                              Color(0xFF4CC9F0),
                            ],
                          ),
                          borderRadius:
                              BorderRadius.circular(10),
                        ),
                        indicatorSize:
                            TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelColor: Colors.white,
                        unselectedLabelColor:
                            AppTheme.textMuted,
                        labelStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        tabs: const [
                          Tab(text: 'Nearby'),
                          Tab(text: 'My Groups'),
                          Tab(text: 'Events'),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Category filter strip — drives Discover tab
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16),
                      itemCount:
                          kIntentCategories.length + 1,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          final isSelected =
                              _selectedCategoryId == null;
                          return GestureDetector(
                            onTap: () => setState(() =>
                                _selectedCategoryId = null),
                            child: _ActivityChip(
                              label: 'All',
                              emoji: '✨',
                              isSelected: isSelected,
                            ),
                          );
                        }
                        final cat =
                            kIntentCategories[index - 1];
                        final isSelected =
                            _selectedCategoryId == cat.id;
                        return GestureDetector(
                          onTap: () => setState(() =>
                              _selectedCategoryId = cat.id),
                          child: _ActivityChip(
                            label: cat.label,
                            emoji: cat.emoji,
                            isSelected: isSelected,
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _DiscoverGroupsTab(
                          myUid: _myUid,
                          groupService: _groupService,
                          categoryId: _selectedCategoryId,
                        ),
                        _MyGroupsTab(
                          myUid: _myUid,
                          groupService: _groupService,
                        ),
                        const _EventsTab(),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Locked banner ─────────────────────────────────────────────────────────────

// ── First-time intent intro sheet ────────────────────────────────────────────

class _IntentIntroSheet extends StatelessWidget {
  const _IntentIntroSheet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: VennColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Text('🎯', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 14),
          Text(
            'Groups is now Intentions',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Post what you are looking for — a co-founder, a study partner, '
            'people for football, a coffee crew — and connect with anyone '
            'nearby who wants the same thing.',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 13,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 22),
          _IntroBullet(
            emoji: '🚀',
            title: 'Post an intention',
            subtitle: 'Pick a category, add a one-line ask. Done.',
          ),
          _IntroBullet(
            emoji: '🔔',
            title: 'Get pinged when matches appear',
            subtitle: 'Subscribe to categories you care about.',
          ),
          _IntroBullet(
            emoji: '📍',
            title: 'Filter by your city',
            subtitle: 'Long-press the city pill to switch to "Anywhere".',
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [VennColors.greenDeep, VennColors.green],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Text(
                  'Got it',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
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

class _IntroBullet extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;

  const _IntroBullet({
    required this.emoji,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    height: 1.4,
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

class _LockedBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.red.withOpacity(0.3),
                  ),
                ),
                child: const Center(
                  child: Text('🔒',
                      style: TextStyle(fontSize: 36)),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Groups locked',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'You need at least 3.0 ⭐ to access groups.\n\nGet better ratings through respectful chats, story replies, and genuine interactions.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF1E3A50),
                  ),
                ),
                child: const Column(
                  children: [
                    Text(
                      'How to improve:',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '→ Have respectful conversations\n→ Reply genuinely to stories\n→ Be active and positive',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Activity chip ──────────────────────────────────────────────────────────────

class _ActivityChip extends StatelessWidget {
  final String label;
  final String emoji;
  final bool isSelected;

  const _ActivityChip({
    required this.label,
    required this.emoji,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(
          horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.green.withOpacity(0.15)
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected
              ? AppTheme.green.withOpacity(0.5)
              : const Color(0xFF1E3A50),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji,
              style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isSelected
                  ? Colors.white
                  : AppTheme.textMuted,
              fontWeight: isSelected
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Discover groups tab ────────────────────────────────────────────────────────

class _DiscoverGroupsTab extends StatefulWidget {
  final String myUid;
  final GroupService groupService;
  final String? categoryId;

  const _DiscoverGroupsTab({
    required this.myUid,
    required this.groupService,
    required this.categoryId,
  });

  @override
  State<_DiscoverGroupsTab> createState() =>
      _DiscoverGroupsTabState();
}

class _DiscoverGroupsTabState extends State<_DiscoverGroupsTab> {
  final _locationService = LocationService();
  final _searchController = TextEditingController();
  bool _cityOnly = true;
  String? _myCity;
  String _myCityNormalized = '';
  Position? _myPos;
  String _search = '';
  // newest = createdAt desc; closest = distance asc; expiring = expiresAt asc
  String _sort = 'newest';

  @override
  void initState() {
    super.initState();
    _detectLocation();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _detectLocation() async {
    try {
      final pos = await _locationService.getCurrentPosition();
      if (!mounted) return;
      setState(() => _myPos = pos);
      // Auto-fill city from GPS if the user hasn't set one yet.
      if (pos != null && _myCity == null) {
        final city = await _locationService.getCityFor(
          pos.latitude,
          pos.longitude,
        );
        if (city != null && mounted && _myCity == null) {
          _setCity(city);
        }
      }
    } catch (_) {}
  }

  void _setCity(String city) {
    setState(() {
      _myCity = city;
      _myCityNormalized = city.trim().toLowerCase();
    });
  }

  Future<void> _editCity() async {
    final controller = TextEditingController(text: _myCity ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: VennColors.surface,
        title: const Text('Set your city',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'e.g. Dortmund',
            hintStyle: TextStyle(color: AppTheme.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save',
                style: TextStyle(color: VennColors.green)),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) _setCity(result);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search bar + city toggle row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: VennColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search,
                          color: AppTheme.textMuted, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: 'Search intentions…',
                            hintStyle: TextStyle(
                                color: AppTheme.textMuted, fontSize: 12),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onChanged: (v) =>
                              setState(() => _search = v),
                        ),
                      ),
                      if (_search.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                          child: const Icon(Icons.close,
                              color: AppTheme.textMuted, size: 16),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _editCity,
                onLongPress: () =>
                    setState(() => _cityOnly = !_cityOnly),
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _cityOnly
                        ? AppTheme.green.withOpacity(0.12)
                        : VennColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _cityOnly
                          ? AppTheme.green.withOpacity(0.5)
                          : VennColors.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _cityOnly
                            ? Icons.location_city
                            : Icons.public,
                        color: _cityOnly
                            ? AppTheme.green
                            : AppTheme.textMuted,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _cityOnly
                            ? (_myCity ?? 'Set city')
                            : 'Anywhere',
                        style: TextStyle(
                          color: _cityOnly
                              ? AppTheme.green
                              : AppTheme.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SortMenu(
                value: _sort,
                onChanged: (v) => setState(() => _sort = v),
              ),
            ],
          ),
        ),

        Expanded(
          child: StreamBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
            stream: widget.groupService.streamGroupsByIntent(
              categoryId: widget.categoryId,
              cityNormalized: _myCityNormalized,
              cityOnly: _cityOnly && _myCityNormalized.isNotEmpty,
              searchText: _search,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState ==
                      ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.green,
                    strokeWidth: 2,
                  ),
                );
              }

              var groups = snapshot.data ?? [];

              // Sort
              if (_sort == 'closest' && _myPos != null) {
                groups = [...groups]..sort((a, b) {
                  final da = GroupService.distanceFor(
                          group: a.data() ?? {}, from: _myPos) ??
                      double.infinity;
                  final db = GroupService.distanceFor(
                          group: b.data() ?? {}, from: _myPos) ??
                      double.infinity;
                  return da.compareTo(db);
                });
              } else if (_sort == 'newest') {
                groups = [...groups]..sort((a, b) {
                  final ta = (a.data()?['createdAt'] as Timestamp?)
                      ?.toDate()
                      .millisecondsSinceEpoch ??
                      0;
                  final tb = (b.data()?['createdAt'] as Timestamp?)
                      ?.toDate()
                      .millisecondsSinceEpoch ??
                      0;
                  return tb.compareTo(ta);
                });
              }
              // 'expiring' → already sorted by query

              if (groups.isEmpty) {
                return _EmptyState(
                  cityOnly: _cityOnly,
                  hasSearch: _search.isNotEmpty,
                );
              }

              // Trending = top 3 by member count, only when not searching/
              // filtering. Otherwise it would be confusing to show a "top"
              // row that contradicts the filter.
              final showTrending = _search.isEmpty;
              final trending = showTrending
                  ? ([...groups]..sort((a, b) {
                      final ma = (a.data()?['memberIds'] as List?)?.length ?? 0;
                      final mb = (b.data()?['memberIds'] as List?)?.length ?? 0;
                      return mb.compareTo(ma);
                    })).take(3).toList()
                  : const <DocumentSnapshot<Map<String, dynamic>>>[];

              return ListView.separated(
                padding:
                    const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: groups.length + (trending.isNotEmpty ? 1 : 0),
                separatorBuilder: (_, __) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (trending.isNotEmpty && index == 0) {
                    return _TrendingRow(
                      docs: trending,
                      cityLabel: _cityOnly && (_myCity?.isNotEmpty ?? false)
                          ? _myCity!
                          : null,
                    );
                  }
                  final adjusted = trending.isNotEmpty ? index - 1 : index;
                  final doc = groups[adjusted];
                  final data = doc.data() ?? <String, dynamic>{};
                  return _GroupCard(
                    groupId: doc.id,
                    data: data,
                    myUid: widget.myUid,
                    groupService: widget.groupService,
                    distanceMeters: GroupService.distanceFor(
                      group: data,
                      from: _myPos,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SortMenu extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _SortMenu({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      onSelected: onChanged,
      color: VennColors.surface,
      offset: const Offset(0, 40),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'newest', child: Text('Newest')),
        PopupMenuItem(value: 'closest', child: Text('Closest')),
        PopupMenuItem(value: 'expiring', child: Text('Ending soon')),
      ],
      child: Container(
        height: 38,
        width: 38,
        decoration: BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: VennColors.border),
        ),
        child: const Icon(Icons.sort,
            color: AppTheme.textMuted, size: 18),
      ),
    );
  }
}

// ── Trending row — top intentions in your city ───────────────────────────────

class _TrendingRow extends StatelessWidget {
  final List<DocumentSnapshot<Map<String, dynamic>>> docs;
  final String? cityLabel;

  const _TrendingRow({required this.docs, required this.cityLabel});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
            child: Row(
              children: [
                const Text('🔥', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 6),
                Text(
                  cityLabel == null
                      ? 'TRENDING NOW'
                      : 'TRENDING IN ${cityLabel!.toUpperCase()}',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 122,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final doc = docs[i];
                final data = doc.data() ?? const {};
                return _TrendingCard(groupId: doc.id, data: data);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendingCard extends StatelessWidget {
  final String groupId;
  final Map<String, dynamic> data;

  const _TrendingCard({required this.groupId, required this.data});

  @override
  Widget build(BuildContext context) {
    final name = (data['name'] ?? 'Group').toString();
    final intent = (data['intent'] ?? '').toString();
    final categoryId = (data['categoryId'] ?? '').toString();
    final cat = intentCategoryById(categoryId);
    final emoji = cat?.emoji ?? (data['activityEmoji'] ?? '🎯').toString();
    final members = (data['memberIds'] as List?)?.length ?? 0;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => GroupChatPage(
              groupId: groupId,
              groupName: name,
            ),
          ),
        );
      },
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppTheme.green.withOpacity(0.10),
              VennColors.surface,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppTheme.green.withOpacity(0.35),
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
                      color: AppTheme.green,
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
              intent.isNotEmpty ? intent : name,
              style: const TextStyle(
                color: Colors.white,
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
                const Icon(Icons.local_fire_department,
                    color: AppTheme.green, size: 12),
                const SizedBox(width: 4),
                Text(
                  '$members ${members == 1 ? "member" : "members"}',
                  style: const TextStyle(
                    color: AppTheme.green,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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

class _EmptyState extends StatelessWidget {
  final bool cityOnly;
  final bool hasSearch;

  const _EmptyState({required this.cityOnly, required this.hasSearch});

  @override
  Widget build(BuildContext context) {
    final emoji = hasSearch ? '🔎' : '👥';
    final title = hasSearch
        ? 'No matches'
        : cityOnly
            ? 'No intentions in your city yet'
            : 'No intentions yet';
    final hint = hasSearch
        ? 'Try a different search or clear filters.'
        : cityOnly
            ? 'Try widening to "Anywhere" — long-press the city pill.'
            : 'Be the first to post one.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── My groups tab ──────────────────────────────────────────────────────────────

class _MyGroupsTab extends StatelessWidget {
  final String myUid;
  final GroupService groupService;

  const _MyGroupsTab({
    required this.myUid,
    required this.groupService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: groupService.streamMyGroups(),
      builder: (context, snapshot) {
        final groups = snapshot.data?.docs ?? [];

        if (groups.isEmpty) {
          return const Center(
            child: Text(
              'You have not joined any groups yet.',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 14,
              ),
            ),
          );
        }

        return ListView.separated(
          padding:
              const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: groups.length,
          separatorBuilder: (_, __) =>
              const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final doc = groups[index];
            return _GroupCard(
              groupId: doc.id,
              data: doc.data(),
              myUid: myUid,
              groupService: groupService,
              isMember: true,
            );
          },
        );
      },
    );
  }
}

// ── Group card ─────────────────────────────────────────────────────────────────

class _GroupCard extends StatelessWidget {
  final String groupId;
  final Map<String, dynamic> data;
  final String myUid;
  final GroupService groupService;
  final bool isMember;
  final double? distanceMeters;

  const _GroupCard({
    required this.groupId,
    required this.data,
    required this.myUid,
    required this.groupService,
    this.isMember = false,
    this.distanceMeters,
  });

  @override
  Widget build(BuildContext context) {
    final name = (data['name'] ?? 'Group').toString();
    final activityEmoji =
        (data['activityEmoji'] ?? '👥').toString();
    final activityType =
        (data['activityType'] ?? '').toString();
    final groupTypeStr =
        (data['groupType'] ?? 'open').toString();
    final groupType =
        GroupTypeExtension.fromString(groupTypeStr);
    final minRating =
        (data['minRating'] as num?)?.toDouble() ?? 0.0;
    final memberIds =
        List<String>.from(data['memberIds'] ?? []);
    final isLive = data['isLive'] as bool? ?? false;
    final approvalRequired =
        data['approvalRequired'] as bool? ?? false;
    final expiresAt =
        data['expiresAt'] as Timestamp?;
    final hoursLeft = expiresAt == null
        ? 0
        : expiresAt
            .toDate()
            .difference(DateTime.now())
            .inHours;
    final description =
        (data['description'] ?? '').toString();
    final intent = (data['intent'] ?? '').toString();
    final city = (data['city'] ?? '').toString();
    final eventStartAt = data['eventStartAt'] as Timestamp?;
    final eventInPast = eventStartAt != null &&
        eventStartAt.toDate().isBefore(DateTime.now());

    return Opacity(
      opacity: eventInPast ? 0.55 : 1.0,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => GroupChatPage(
                groupId: groupId,
                groupName: name,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isLive
                  ? AppTheme.green.withOpacity(0.5)
                  : const Color(0xFF1E3A50),
            ),
            boxShadow: isLive
                ? [
                    BoxShadow(
                      color: AppTheme.green.withOpacity(0.1),
                      blurRadius: 16,
                    )
                  ]
                : null,
          ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Activity emoji
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color:
                        AppTheme.green.withOpacity(0.1),
                    borderRadius:
                        BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(
                      activityEmoji,
                      style:
                          const TextStyle(fontSize: 24),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight:
                                    FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (isLive)
                            Container(
                              padding:
                                  const EdgeInsets
                                      .symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.green
                                    .withOpacity(0.15),
                                borderRadius:
                                    BorderRadius.circular(
                                        8),
                                border: Border.all(
                                  color: AppTheme.green
                                      .withOpacity(0.5),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize:
                                    MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons
                                        .circle_rounded,
                                    color:
                                        AppTheme.green,
                                    size: 6,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Live',
                                    style: TextStyle(
                                      color:
                                          AppTheme.green,
                                      fontSize: 11,
                                      fontWeight:
                                          FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      // Tags row
                      Wrap(
                        spacing: 6,
                        children: [
                          _MiniTag(
                            text:
                                '${groupType.emoji} ${groupType.label}',
                            color: groupType ==
                                    GroupType.open
                                ? AppTheme.green
                                : const Color(
                                    0xFFF4C430),
                          ),
                          if (activityType.isNotEmpty)
                            _MiniTag(
                              text: activityType,
                              color: AppTheme.blue,
                            ),
                          if (minRating > 0)
                            _MiniTag(
                              text:
                                  '⭐ ${minRating.toStringAsFixed(1)}+',
                              color:
                                  const Color(0xFFF4C430),
                            ),
                          if (approvalRequired)
                            _MiniTag(
                              text: 'Approval required',
                              color: AppTheme.textMuted,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Intent — the headline of what they're looking for
            if (intent.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.green.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.green.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const Text('🎯', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        intent,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                  height: 1.4,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            // City / distance / event time row
            if (city.isNotEmpty ||
                distanceMeters != null ||
                eventStartAt != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (city.isNotEmpty)
                    _InlinePill(
                      icon: Icons.location_city,
                      text: city,
                    ),
                  if (distanceMeters != null)
                    _InlinePill(
                      icon: Icons.near_me,
                      text: _formatDistance(distanceMeters!),
                    ),
                  if (eventStartAt != null)
                    _InlinePill(
                      icon: Icons.schedule,
                      text: _formatEventTime(eventStartAt.toDate()),
                      color: AppTheme.green,
                    ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            // Footer
            Row(
              children: [
                const Icon(
                  Icons.people_outline_rounded,
                  color: AppTheme.textMuted,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  '${memberIds.length} member${memberIds.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(
                  Icons.timer_outlined,
                  color: AppTheme.textMuted,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  '${hoursLeft}h left',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),

                // Join button
                if (!isMember)
                  GestureDetector(
                    onTap: () async {
                      HapticFeedback.lightImpact();
                      final result = await groupService
                          .canJoinGroup(
                        groupId: groupId,
                        groupData: data,
                      );

                      if (!context.mounted) return;

                      if (result ==
                          GroupJoinResult.canJoin) {
                        await groupService
                            .joinGroup(groupId);
                        if (!context.mounted) return;
                        // Offer auto-subscribe if they don't already have
                        // a subscription for this category × city.
                        await _maybeOfferSubscribe(
                          context: context,
                          categoryId: (data['categoryId'] ?? '').toString(),
                          city: (data['city'] ?? '').toString(),
                        );
                        if (!context.mounted) return;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                GroupChatPage(
                              groupId: groupId,
                              groupName: name,
                            ),
                          ),
                        );
                      } else if (result ==
                          GroupJoinResult
                              .requiresApproval) {
                        await groupService
                            .requestToJoin(groupId);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                            .showSnackBar(
                          SnackBar(
                            content: const Text(
                                'Join request sent'),
                            backgroundColor:
                                AppTheme.surface,
                            behavior:
                                SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(
                                      12),
                            ),
                          ),
                        );
                      } else {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                            .showSnackBar(
                          SnackBar(
                            content:
                                Text(result.message),
                            backgroundColor:
                                Colors.red.withOpacity(
                                    0.8),
                          ),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF06D6A0),
                            Color(0xFF4CC9F0),
                          ],
                        ),
                        borderRadius:
                            BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Join',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          AppTheme.green.withOpacity(0.1),
                      borderRadius:
                          BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.green
                            .withOpacity(0.3),
                      ),
                    ),
                    child: const Text(
                      'Open',
                      style: TextStyle(
                        color: AppTheme.green,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// After joining a group, ask the user once whether they want to be pinged
/// when more intentions in the same category appear in the same city.
/// Skips silently if they already have a matching subscription, or if the
/// group has no category (legacy).
Future<void> _maybeOfferSubscribe({
  required BuildContext context,
  required String categoryId,
  required String city,
}) async {
  if (categoryId.isEmpty) return;

  final subService = IntentSubscriptionService();
  final cityArg = city.isEmpty ? null : city;
  final already = await subService.isSubscribed(
    categoryId: categoryId,
    city: cityArg,
  );
  if (already) return;
  if (!context.mounted) return;

  final cat = intentCategoryById(categoryId);
  if (cat == null) return;

  final cityLabel = city.isEmpty ? 'anywhere' : 'in $city';
  final accepted = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: VennColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: VennColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Text(cat.emoji, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Get pinged for more ${cat.label} $cityLabel?',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'We will drop a notification in your inbox each time someone '
              'posts a new ${cat.label.toLowerCase()} intention $cityLabel.',
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(sheetCtx).pop(false),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: VennColors.surfaceUp,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VennColors.border),
                      ),
                      child: const Center(
                        child: Text(
                          'Not now',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.of(sheetCtx).pop(true),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [VennColors.greenDeep, VennColors.green],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Text(
                          'Yes, ping me',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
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
    ),
  );

  if (accepted == true) {
    await subService.subscribe(categoryId: categoryId, city: cityArg);
  }
}

String _formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()}m';
  return '${(meters / 1000).toStringAsFixed(1)}km';
}

String _formatEventTime(DateTime dt) {
  final now = DateTime.now();
  final diff = dt.difference(now);
  final isToday = dt.year == now.year &&
      dt.month == now.month &&
      dt.day == now.day;
  final isTomorrow = dt.year == now.year &&
      dt.month == now.month &&
      dt.day == now.day + 1;
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');

  if (diff.isNegative) {
    final ago = now.difference(dt);
    if (ago.inMinutes < 60) return 'Started ${ago.inMinutes}m ago';
    if (ago.inHours < 24) return 'Started ${ago.inHours}h ago';
    return 'Started ${ago.inDays}d ago';
  }
  if (diff.inMinutes < 60) return 'In ${diff.inMinutes}m';
  if (isToday) return 'Today $hh:$mm';
  if (isTomorrow) return 'Tomorrow $hh:$mm';
  return '${dt.day}/${dt.month} $hh:$mm';
}

class _InlinePill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;

  const _InlinePill({
    required this.icon,
    required this.text,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: c, size: 11),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: c,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniTag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border:
            Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Events tab (outer container with inner sub-tabs + category filter) ─────────

class _EventsTab extends StatefulWidget {
  const _EventsTab();

  @override
  State<_EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<_EventsTab>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController _innerTabController;
  String? _categoryFilter;

  static const _categories = [
    {'label': 'All',            'emoji': '✨'},
    {'label': 'Music',          'emoji': '🎵'},
    {'label': 'Sports',         'emoji': '⚽'},
    {'label': 'Arts & Theatre', 'emoji': '🎭'},
    {'label': 'Festival',       'emoji': '🎪'},
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _innerTabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _innerTabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        // Inner nav: Nearby | City | Global
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: VennColors.surfaceUp,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF1A2E1E)),
            ),
            child: TabBar(
              controller: _innerTabController,
              indicator: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF006D3A), Color(0xFF00A152)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: Colors.white,
              unselectedLabelColor: AppTheme.textMuted,
              labelStyle: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'Nearby'),
                Tab(text: 'City'),
                Tab(text: 'Global'),
              ],
            ),
          ),
        ),

        // Category filter strip
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final cat = _categories[i];
              final label = cat['label']!;
              final isAll = i == 0;
              final isSelected =
                  isAll ? _categoryFilter == null : _categoryFilter == label;
              return GestureDetector(
                onTap: () => setState(
                    () => _categoryFilter = isAll ? null : label),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.green.withOpacity(0.15)
                        : AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.green.withOpacity(0.5)
                          : const Color(0xFF1E3A50),
                    ),
                  ),
                  child: Text(
                    '${cat['emoji']} $label',
                    style: TextStyle(
                      fontSize: 11,
                      color: isSelected ? Colors.white : AppTheme.textMuted,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.normal,
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 10),

        // Sub-tab content
        Expanded(
          child: TabBarView(
            controller: _innerTabController,
            children: [
              _NearbyEventsSection(categoryFilter: _categoryFilter),
              _CityEventsSection(categoryFilter: _categoryFilter),
              _GlobalEventsSection(categoryFilter: _categoryFilter),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Nearby events section (GPS auto-load) ─────────────────────────────────────

class _NearbyEventsSection extends StatefulWidget {
  final String? categoryFilter;
  const _NearbyEventsSection({this.categoryFilter});

  @override
  State<_NearbyEventsSection> createState() => _NearbyEventsSectionState();
}

class _NearbyEventsSectionState extends State<_NearbyEventsSection>
    with AutomaticKeepAliveClientMixin {
  final _svc = EventsService();
  List<VennEvent> _all = [];
  bool _loading = true;
  String _city = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low,
          timeLimit: const Duration(seconds: 8));
      final events =
          await _svc.searchNearby(lat: pos.latitude, lng: pos.longitude);
      if (events.isNotEmpty) _city = events.first.city;
      if (mounted) setState(() { _all = events; _loading = false; });
    } catch (e) {
      debugPrint('[Nearby] GPS/search error: $e');
      final cached = await _svc.getCachedEvents();
      if (mounted) setState(() { _all = cached; _loading = false; });
    }
  }

  List<VennEvent> get _filtered => widget.categoryFilter == null
      ? _all
      : _all.where((e) => e.category == widget.categoryFilter).toList();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(
              color: AppTheme.green, strokeWidth: 2));
    }
    final events = _filtered;
    if (events.isEmpty) {
      return _EventsNoResults(
        message: _city.isNotEmpty
            ? 'No events found near $_city'
            : 'Could not find your location',
        onRetry: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: AppTheme.green,
      backgroundColor: AppTheme.surface,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: events.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) => _EventListCard(event: events[i]),
      ),
    );
  }
}

// ── City events section (search by city or keyword) ───────────────────────────

class _CityEventsSection extends StatefulWidget {
  final String? categoryFilter;
  const _CityEventsSection({this.categoryFilter});

  @override
  State<_CityEventsSection> createState() => _CityEventsSectionState();
}

class _CityEventsSectionState extends State<_CityEventsSection>
    with AutomaticKeepAliveClientMixin {
  final _svc = EventsService();
  final _ctrl = TextEditingController();
  List<VennEvent> _all = [];
  bool _loading = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String city) async {
    if (city.trim().isEmpty) return;
    setState(() => _loading = true);
    final events = await _svc.searchByCity(city: city.trim());
    if (mounted) setState(() { _all = events; _loading = false; });
  }

  List<VennEvent> get _filtered => widget.categoryFilter == null
      ? _all
      : _all.where((e) => e.category == widget.categoryFilter).toList();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final events = _filtered;
    return Column(
      children: [
        // City search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF1E3A50)),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const Icon(Icons.location_city_rounded,
                          color: AppTheme.textMuted, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: 'City or event name...',
                            hintStyle: TextStyle(
                                color: AppTheme.textMuted, fontSize: 13),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: _search,
                          textInputAction: TextInputAction.search,
                        ),
                      ),
                      if (_ctrl.text.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _ctrl.clear();
                            setState(() => _all = []);
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Icon(Icons.close_rounded,
                                color: AppTheme.textMuted, size: 15),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _search(_ctrl.text),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF06D6A0), Color(0xFF4CC9F0)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.search_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                      color: AppTheme.green, strokeWidth: 2))
              : events.isEmpty
                  ? _CityQuickPicks(onPick: (city) {
                      _ctrl.text = city;
                      _search(city);
                    })
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: events.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) =>
                          _EventListCard(event: events[i]),
                    ),
        ),
      ],
    );
  }
}

// ── Global events section (keyword worldwide) ─────────────────────────────────

class _GlobalEventsSection extends StatefulWidget {
  final String? categoryFilter;
  const _GlobalEventsSection({this.categoryFilter});

  @override
  State<_GlobalEventsSection> createState() => _GlobalEventsSectionState();
}

class _GlobalEventsSectionState extends State<_GlobalEventsSection>
    with AutomaticKeepAliveClientMixin {
  final _svc = EventsService();
  final _ctrl = TextEditingController();
  List<VennEvent> _all = [];
  bool _loading = false;
  int _page = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String keyword, {bool reset = true}) async {
    if (keyword.trim().isEmpty) return;
    if (reset) _page = 0;
    setState(() => _loading = true);
    final events = await _svc.searchGlobal(keyword: keyword.trim(), page: _page);
    if (mounted) {
      setState(() {
        _all = reset ? events : [..._all, ...events];
        _loading = false;
      });
    }
  }

  List<VennEvent> get _filtered => widget.categoryFilter == null
      ? _all
      : _all.where((e) => e.category == widget.categoryFilter).toList();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final events = _filtered;
    return Column(
      children: [
        // Keyword search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF1E3A50)),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const Icon(Icons.public_rounded,
                          color: AppTheme.textMuted, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: 'Search worldwide...',
                            hintStyle: TextStyle(
                                color: AppTheme.textMuted, fontSize: 13),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: _search,
                          textInputAction: TextInputAction.search,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _search(_ctrl.text),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF06D6A0), Color(0xFF4CC9F0)]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.search_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: _loading && events.isEmpty
              ? const Center(
                  child: CircularProgressIndicator(
                      color: AppTheme.green, strokeWidth: 2))
              : events.isEmpty
                  ? _GlobalQuickSearches(onSearch: (q) {
                      _ctrl.text = q;
                      _search(q);
                    })
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: events.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) =>
                          _EventListCard(event: events[i]),
                    ),
        ),
      ],
    );
  }
}

// ── Event list card (upgraded with quick interest row) ────────────────────────

class _EventListCard extends StatelessWidget {
  final VennEvent event;

  const _EventListCard({required this.event});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => EventDetailPage(event: event)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF1E3A50)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image / fallback header ───────────────────────────
            if (event.imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20)),
                child: Stack(
                  children: [
                    Image.network(
                      event.imageUrl,
                      height: 140,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _EventImageFallback(emoji: event.emoji),
                    ),
                    // Gradient overlay
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.55),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Date badge (bottom-left)
                    Positioned(
                      bottom: 10,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppTheme.green.withOpacity(0.5)),
                        ),
                        child: Text(
                          event.dateLabel,
                          style: const TextStyle(
                            color: AppTheme.green,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    // Category badge (top-right)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${event.emoji} ${event.category}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              _EventImageFallback(emoji: event.emoji, radius: 20),

            // ── Content ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded,
                          color: AppTheme.textMuted, size: 12),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          '${event.venueName} · ${event.city}',
                          style: const TextStyle(
                              color: AppTheme.textMuted, fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Live social proof + group status
                  StreamBuilder<Map<String, dynamic>?>(
                    stream: EventsService().streamEvent(event.id),
                    builder: (context, snap) {
                      final data = snap.data;
                      final interested =
                          (data?['interestedCount'] as num?)?.toInt() ??
                              event.interestedCount;
                      final going = (data?['goingCount'] as num?)?.toInt() ??
                          event.goingCount;
                      final hasGroup = data?['vennGroupId'] != null;
                      final total = interested + going;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (interested > 0)
                                _CountChip(
                                  count: interested,
                                  label: 'curious',
                                  icon: Icons.favorite_border_rounded,
                                  color: const Color(0xFF4A9EFF),
                                ),
                              if (interested > 0 && going > 0)
                                const SizedBox(width: 6),
                              if (going > 0)
                                _CountChip(
                                  count: going,
                                  label: 'going',
                                  icon: Icons.check_circle_outline_rounded,
                                  color: Color(0xFF00C57C),
                                ),
                              const Spacer(),
                              if (hasGroup)
                                _GroupActiveBadge()
                              else if (total > 0 && total < 3)
                                _GroupProgressMini(total: total),
                            ],
                          ),

                          const SizedBox(height: 10),

                          // Quick interest buttons
                          _QuickInterestRow(eventId: event.id),
                        ],
                      );
                    },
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

// ── Count chip (social proof pill on card) ────────────────────────────────────

class _CountChip extends StatelessWidget {
  final int count;
  final String label;
  final IconData icon;
  final Color color;

  const _CountChip({
    required this.count,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            '$count $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Quick interest row (inline on card) ───────────────────────────────────────

class _QuickInterestRow extends StatefulWidget {
  final String eventId;
  const _QuickInterestRow({required this.eventId});

  @override
  State<_QuickInterestRow> createState() => _QuickInterestRowState();
}

class _QuickInterestRowState extends State<_QuickInterestRow> {
  final _svc = EventsService();
  EventInterest _current = EventInterest.none;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _svc.getMyInterest(widget.eventId).then((v) {
      if (mounted) setState(() => _current = v);
    });
  }

  Future<void> _toggle(EventInterest target) async {
    if (_busy) return;
    HapticFeedback.lightImpact();
    final next = _current == target ? EventInterest.none : target;
    setState(() { _current = next; _busy = true; });
    await _svc.markInterest(eventId: widget.eventId, interest: next);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _QuickBtn(
          icon: _current == EventInterest.interested
              ? Icons.star_rounded
              : Icons.star_outline_rounded,
          label: 'Interested',
          active: _current == EventInterest.interested,
          activeColor: AppTheme.green,
          onTap: () => _toggle(EventInterest.interested),
        ),
        const SizedBox(width: 6),
        _QuickBtn(
          icon: Icons.check_circle_rounded,
          label: "Going",
          active: _current == EventInterest.going,
          activeColor: AppTheme.green,
          onTap: () => _toggle(EventInterest.going),
        ),
        const SizedBox(width: 6),
        _QuickBtn(
          icon: Icons.not_interested_rounded,
          label: 'Skip',
          active: _current == EventInterest.notInterested,
          activeColor: AppTheme.textMuted,
          onTap: () => _toggle(EventInterest.notInterested),
        ),
      ],
    );
  }
}

class _QuickBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  const _QuickBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 32,
          decoration: BoxDecoration(
            color: active
                ? activeColor.withOpacity(0.15)
                : VennColors.surfaceUp,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active
                  ? activeColor.withOpacity(0.5)
                  : const Color(0xFF1A2E1E),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  color: active ? activeColor : AppTheme.textMuted, size: 12),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: active ? activeColor : AppTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Group active badge ────────────────────────────────────────────────────────

class _GroupActiveBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.green.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.green.withOpacity(0.4)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.people_rounded, color: AppTheme.green, size: 10),
          SizedBox(width: 4),
          Text('Group active',
              style: TextStyle(
                  color: AppTheme.green,
                  fontSize: 9,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ── Group progress mini ───────────────────────────────────────────────────────

class _GroupProgressMini extends StatelessWidget {
  final int total;
  const _GroupProgressMini({required this.total});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(
          3,
          (i) => Container(
            width: 7,
            height: 7,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < total
                  ? AppTheme.green
                  : AppTheme.green.withOpacity(0.2),
            ),
          ),
        ),
        Text(
          '${3 - total} to group',
          style: TextStyle(
              color: AppTheme.green.withOpacity(0.8),
              fontSize: 9,
              fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

// ── Image fallback ────────────────────────────────────────────────────────────

class _EventImageFallback extends StatelessWidget {
  final String emoji;
  final double radius;

  const _EventImageFallback({required this.emoji, this.radius = 0});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: VennColors.surfaceUp,
        borderRadius: radius > 0
            ? BorderRadius.vertical(top: Radius.circular(radius))
            : null,
      ),
      child: Center(
        child: Text(emoji, style: const TextStyle(fontSize: 36)),
      ),
    );
  }
}

// ── No results ────────────────────────────────────────────────────────────────

class _EventsNoResults extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const _EventsNoResults({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('📭', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          Text(message,
              style: const TextStyle(
                  color: AppTheme.textMuted, fontSize: 13)),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 9),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppTheme.green.withOpacity(0.3)),
                ),
                child: const Text('Retry',
                    style: TextStyle(
                        color: AppTheme.green,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── City quick picks ──────────────────────────────────────────────────────────

class _CityQuickPicks extends StatelessWidget {
  final Function(String) onPick;
  const _CityQuickPicks({required this.onPick});

  static const _cities = [
    'London', 'Paris', 'NYC', 'Dubai',
    'Berlin', 'Tokyo', 'Madrid', 'Amsterdam',
  ];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏙️', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 14),
            const Text('Search by city',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text(
              'Find concerts, sports events, festivals\nand more in any city.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppTheme.textMuted, fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _cities
                  .map((city) => GestureDetector(
                        onTap: () => onPick(city),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 7),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: AppTheme.green.withOpacity(0.3)),
                          ),
                          child: Text(city,
                              style: const TextStyle(
                                  color: AppTheme.green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Global quick searches ─────────────────────────────────────────────────────

class _GlobalQuickSearches extends StatelessWidget {
  final Function(String) onSearch;
  const _GlobalQuickSearches({required this.onSearch});

  static const _queries = [
    'Concerts', 'Football', 'EDM', 'Festival',
    'Comedy', 'NBA', 'UFC', 'Theatre',
  ];

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🌍', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 14),
            const Text('Search events worldwide',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text(
              'Browse concerts, sports, festivals\nand conferences anywhere in the world.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppTheme.textMuted, fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _queries
                  .map((q) => GestureDetector(
                        onTap: () => onSearch(q),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 7),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: AppTheme.green.withOpacity(0.3)),
                          ),
                          child: Text(q,
                              style: const TextStyle(
                                  color: AppTheme.green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
