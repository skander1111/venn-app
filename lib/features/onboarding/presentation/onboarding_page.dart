import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../auth/presentation/auth_gate.dart';

/// First-launch intro: what Venn is (and what it refuses to be).
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  static Future<bool> shouldShow() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool('onboarding_v2_done') ?? false);
  }

  static Future<void> markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_v2_done', true);
  }

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const List<_Slide> _slides = [
    _Slide(
      emoji: '☀️',
      tint: VennColors.sunTint,
      title: 'Less scrolling.\nMore living.',
      body: 'Venn is the social app that wants you to close it. '
          'Find something real to do nearby, then put your phone away.',
    ),
    _Slide(
      emoji: '🙌',
      tint: VennColors.orangeTint,
      title: 'Small plans,\nreal people.',
      body: 'Football in the park. Coffee after class. A study session. '
          '2 to 8 people, one tap to say "I\'m in".',
    ),
    _Slide(
      emoji: '💬',
      tint: VennColors.skyTint,
      title: 'Chats that\nactually end.',
      body: "A plan's chat opens when you join and closes a day after "
          'the meetup. No endless group chats.',
    ),
    _Slide(
      emoji: '🌱',
      tint: VennColors.leafTint,
      title: 'Shy?\nSame.',
      body: 'Icebreakers and "what to say first" tips help you through '
          'the awkward part. Everyone feels it.',
    ),
    _Slide(
      emoji: '🚫',
      tint: VennColors.surfaceUp,
      title: 'No swiping.\nNo likes.',
      body: 'No feed, no follower counts, no rating people by their '
          'photos. Just plans and the people who show up.',
    ),
  ];

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await OnboardingPage.markDone();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      // AuthGate shows the login screen and, once signed in, routes to the
      // app (a bare LoginPage here left people stuck after signing in).
      MaterialPageRoute(builder: (_) => const AuthGate()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _currentPage == _slides.length - 1;
    return AnnotatedRegion(
      value: AppTheme.overlayStyle,
      child: Scaffold(
        backgroundColor: VennColors.cream,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
                child: Row(
                  children: [
                    Text('venn',
                        style: VennType.display(
                            size: 24, color: VennColors.orange)),
                    const Spacer(),
                    if (!last)
                      TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                            foregroundColor: VennColors.textMuted),
                        child: const Text('Skip'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemBuilder: (_, i) => _SlideView(slide: _slides[i]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Row(
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _currentPage ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _currentPage
                              ? VennColors.orange
                              : VennColors.borderLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _next,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              last ? VennColors.orange : VennColors.ink,
                          foregroundColor:
                              last ? VennColors.onAccent : VennColors.cream,
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                        ),
                        child: Text(
                          last ? "Let's go outside" : 'Next',
                          style: VennType.body(
                            size: 16,
                            weight: FontWeight.w700,
                            color: last
                                ? VennColors.onAccent
                                : VennColors.cream,
                          ),
                        ),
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

class _Slide {
  final String emoji;
  final Color tint;
  final String title;
  final String body;

  const _Slide({
    required this.emoji,
    required this.tint,
    required this.title,
    required this.body,
  });
}

class _SlideView extends StatelessWidget {
  final _Slide slide;

  const _SlideView({required this.slide});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          Container(
            width: 120,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: slide.tint,
              borderRadius: BorderRadius.circular(36),
            ),
            child: Text(slide.emoji, style: const TextStyle(fontSize: 58)),
          ),
          const SizedBox(height: 36),
          Text(slide.title,
              style: VennType.display(size: 44, height: 1.0)),
          const SizedBox(height: 16),
          Text(
            slide.body,
            style: VennType.body(
                size: 17, height: 1.45, color: VennColors.textSecondary),
          ),
          const Spacer(flex: 2),
        ],
      ),
    );
  }
}
