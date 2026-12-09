import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../chat/presentation/chats_list_page.dart';
import '../../groups/presentation/intent_survey_page.dart';
import '../../map/presentation/map_page.dart';
import '../../plans/presentation/plans_page.dart';
import '../../profile/presentation/profile_page.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/services/screen_time_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  late final ScreenTimeService _screenTime;

  static const _pages = [
    PlansPage(),
    MapPage(),
    ChatsListPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    _screenTime = ScreenTimeService(onLimitReached: _showPhoneDownNudge);
    _screenTime.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // One-time "what are you into?" survey — powers plan notifications.
      if (mounted) IntentSurveyPage.showIfNeeded(context);
    });
  }

  @override
  void dispose() {
    _screenTime.dispose();
    super.dispose();
  }

  void _showPhoneDownNudge() {
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: VennColors.cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
            24, 26, 24, MediaQuery.of(sheetContext).padding.bottom + 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('🌤️', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 10),
            Text('Phone down for a bit?',
                style: VennType.display(size: 28, height: 1.1)),
            const SizedBox(height: 8),
            Text(
              "You've spent 10 minutes on Venn today. That's enough "
              'screen — the good part happens out there. Join a plan, '
              'then close the app.',
              style: VennType.body(
                  size: 15, height: 1.45, color: VennColors.textSecondary),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  setState(() => _currentIndex = 0);
                },
                child: const Text('Show me plans near me'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: TextButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  SystemNavigator.pop();
                },
                style:
                    TextButton.styleFrom(foregroundColor: VennColors.ink),
                child: const Text('Close Venn and go outside'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final items = [
      (Icons.wb_sunny_outlined, Icons.wb_sunny_rounded, 'Plans'),
      (Icons.map_outlined, Icons.map_rounded, s.navMap),
      (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded,
          s.navChats),
      (Icons.person_outline_rounded, Icons.person_rounded, s.navProfile),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle,
      child: Scaffold(
        backgroundColor: VennColors.cream,
        body: IndexedStack(index: _currentIndex, children: _pages),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: VennColors.surface,
            border: Border(top: BorderSide(color: VennColors.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (var i = 0; i < items.length; i++)
                    _NavItem(
                      icon: items[i].$1,
                      activeIcon: items[i].$2,
                      label: items[i].$3,
                      active: i == _currentIndex,
                      onTap: () => setState(() => _currentIndex = i),
                    ),
                ],
              ),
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
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? VennColors.orangeTint : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? activeIcon : icon,
              size: 23,
              color: active ? VennColors.orange : VennColors.textMuted,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: VennType.body(
                size: 11,
                weight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? VennColors.orange : VennColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
