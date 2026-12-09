import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/intent_picker_sheet.dart';
import '../../auth/presentation/login_page.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  static Future<bool> shouldShow() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool('onboarding_done') ?? false);
  }

  static Future<void> markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
  }

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      emoji: '🗺️',
      title: 'See what\'s\nhappening nearby',
      subtitle:
          'Open the map and discover live stories at real places around you — gyms, cafés, clubs, parks.',
      gradientColors: [Color(0xFF00E676), Color(0xFF00BFA5)],
    ),
    _OnboardingSlide(
      emoji: '📸',
      title: 'Post where\nyou are',
      subtitle:
          'Share a story at any place. Choose who sees it — public, matches only, or friends. Add your intent so people know what you\'re up to.',
      gradientColors: [Color(0xFF69FF47), Color(0xFF00E676)],
    ),
    _OnboardingSlide(
      emoji: '💬',
      title: 'Reply and\nconnect instantly',
      subtitle:
          'See a story you like? Reply directly. The conversation opens in private chat. Real coordination, real moments.',
      gradientColors: [Color(0xFF00BFA5), Color(0xFF00E676)],
    ),
    _OnboardingSlide(
      emoji: '⭐',
      title: 'Build your\nreputation',
      subtitle:
          'Every real interaction shapes your public score. Tags like "Good vibe" and "Replies fast" follow your profile everywhere.',
      gradientColors: [Color(0xFFF4C430), Color(0xFF00E676)],
    ),
    _OnboardingSlide(
      emoji: '✨',
      title: 'Find the vibe,\nfind your people',
      subtitle:
          'Venn shows what is happening around you, who is there, and whether they are worth joining.',
      gradientColors: [Color(0xFF00E676), Color(0xFF69FF47)],
    ),
    _OnboardingSlide(
      emoji: '🎯',
      title: 'What are you\nhere for?',
      subtitle:
          'Dating, friends, activity partner — or all of it. You choose. You can change it anytime.',
      gradientColors: [Color(0xFF00E676), Color(0xFF00BFA5)],
    ),
  ];

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  void _skip() => _finish();

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await OnboardingPage.markDone();
    if (!mounted) return;

    // Show intent picker before going to login
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false,
      builder: (_) => IntentPickerSheet(
        selected: const [],
        onChanged: (_) {},
      ),
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Page view
          PageView.builder(
            controller: _pageController,
            itemCount: _slides.length,
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemBuilder: (context, index) {
              return _OnboardingSlideView(
                slide: _slides[index],
              );
            },
          ),

          // Skip button
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _currentPage < _slides.length - 1
                    ? GestureDetector(
                        onTap: _skip,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),

          // Bottom controls
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                child: Column(
                  children: [
                    // Page dots
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _slides.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: i == _currentPage ? 24 : 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i == _currentPage
                                ? Colors.white
                                : Colors.white.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Next / Get started button
                    GestureDetector(
                      onTap: _next,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: double.infinity,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _slides[_currentPage].gradientColors,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: _slides[_currentPage]
                                  .gradientColors[0]
                                  .withOpacity(0.35),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            _currentPage == _slides.length - 1
                                ? 'Get started'
                                : 'Next',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'By continuing you agree to our Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Slide view ────────────────────────────────────────────────────────────────

class _OnboardingSlideView extends StatelessWidget {
  final _OnboardingSlide slide;

  const _OnboardingSlideView({required this.slide});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 140),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Emoji in glow circle
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  slide.gradientColors[0].withOpacity(0.2),
                  slide.gradientColors[1].withOpacity(0.05),
                ],
              ),
              border: Border.all(
                color: slide.gradientColors[0].withOpacity(0.3),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Text(
                slide.emoji,
                style: const TextStyle(fontSize: 52),
              ),
            ),
          ),

          const SizedBox(height: 40),

          // Title with gradient
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: slide.gradientColors,
            ).createShader(bounds),
            child: Text(
              slide.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.cormorantGaramond(
                fontSize: 40,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                height: 1.15,
                letterSpacing: -0.5,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Subtitle
          Text(
            slide.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 16,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Slide data ────────────────────────────────────────────────────────────────

class _OnboardingSlide {
  final String emoji;
  final String title;
  final String subtitle;
  final List<Color> gradientColors;

  const _OnboardingSlide({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.gradientColors,
  });
}
