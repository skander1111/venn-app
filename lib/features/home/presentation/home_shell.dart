import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../chat/presentation/chats_list_page.dart';
import '../../groups/presentation/groups_page.dart';
import '../../groups/presentation/intent_survey_page.dart';
import '../../map/presentation/map_page.dart';
import '../../nearby_chemistry/presentation/nearby_now_page.dart';
import '../../profile/presentation/profile_page.dart';
import '../../stories/presentation/stories_page.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_colors.dart';
import 'mood_hub_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 1;

  static const _pages = [
    MapPage(),
    NearbyNowPage(),
    StoriesPage(),
    ChatsListPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowIntentIntro();
    });
  }

  Future<void> _maybeShowIntentIntro() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(GroupsPage.intentIntroPrefsKey) != true) {
      if (!mounted) return;
      await GroupsPage.showIntentIntro(context);
      await prefs.setBool(GroupsPage.intentIntroPrefsKey, true);
    }

    // Right after the intro, run the category survey (also one-shot).
    // This kickstarts the subscription system so the bell badge starts
    // firing on day one instead of feeling cold.
    if (!mounted) return;
    await IntentSurveyPage.showIfNeeded(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.vColors;
    return Scaffold(
      backgroundColor: c.background,
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(
            top: BorderSide(
              color: c.green.withOpacity(0.15),
              width: 0.5,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: c.green.withOpacity(0.08),
              blurRadius: 30,
              offset: const Offset(0, -8),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(c.isDark ? 0.5 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 8,
            ),
            child: Builder(
              builder: (context) {
                final s = S.of(context);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NavItem(
                      icon: Icons.map_outlined,
                      activeIcon: Icons.map_rounded,
                      label: s.navMap,
                      index: 0,
                      currentIndex: _currentIndex,
                      onTap: () => setState(() => _currentIndex = 0),
                    ),
                    _NavItem(
                      icon: Icons.radar_outlined,
                      activeIcon: Icons.radar_rounded,
                      label: 'Nearby',
                      index: 1,
                      currentIndex: _currentIndex,
                      onTap: () => setState(() => _currentIndex = 1),
                    ),
                    _NavItem(
                      icon: Icons.auto_stories_outlined,
                      activeIcon: Icons.auto_stories_rounded,
                      label: s.navStories,
                      index: 2,
                      currentIndex: _currentIndex,
                      onTap: () => setState(() => _currentIndex = 2),
                    ),
                    _NavItem(
                      icon: Icons.chat_bubble_outline_rounded,
                      activeIcon: Icons.chat_bubble_rounded,
                      label: s.navChats,
                      index: 3,
                      currentIndex: _currentIndex,
                      onTap: () => setState(() => _currentIndex = 3),
                    ),
                    _NavItem(
                      icon: Icons.person_outline_rounded,
                      activeIcon: Icons.person_rounded,
                      label: s.navProfile,
                      index: 4,
                      currentIndex: _currentIndex,
                      onTap: () => setState(() => _currentIndex = 4),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
  final int currentIndex;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = index == currentIndex;
    final c = context.vColors;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          gradient: isActive
              ? LinearGradient(
                  colors: [
                    c.green.withOpacity(0.20),
                    c.green.withOpacity(0.08),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              size: 22,
              color: isActive ? c.green : c.textDim,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                color: isActive ? c.green : c.textDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
