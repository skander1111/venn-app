import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'dart:math' as math;
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_gate.dart';
import '../../onboarding/presentation/onboarding_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _logoCtrl;
  late final AnimationController _textCtrl;
  late final AnimationController _exitCtrl;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textOpacity;
  late final Animation<double> _exitOpacity;

  @override
  void initState() {
    super.initState();

    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _textCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _logoScale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _logoCtrl, curve: Curves.easeOutBack),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoCtrl,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _textCtrl, curve: Curves.easeOut),
    );
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitCtrl, curve: Curves.easeIn),
    );

    _runSequence();
  }

  Future<void> _runSequence() async {
    // Run animation and onboarding check in parallel
    final showOnboardingFuture = OnboardingPage.shouldShow();

    await Future.delayed(const Duration(milliseconds: 200));
    await _logoCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 150));
    await _textCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 900));
    await _exitCtrl.forward();

    if (!mounted) return;

    final showOnboarding = await showOnboardingFuture;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) =>
            showOnboarding ? const OnboardingPage() : const AuthGate(),
        transitionDuration: Duration.zero,
      ),
    );
  }

  @override
  void dispose() {
    _logoCtrl.dispose();
    _textCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _exitCtrl,
      builder: (context, child) {
        return Opacity(
          opacity: _exitOpacity.value,
          child: child,
        );
      },
      child: Scaffold(
        backgroundColor: context.vColors.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ── Venn logo ──────────────────────────────────────
              AnimatedBuilder(
                animation: _logoCtrl,
                builder: (context, _) {
                  return Opacity(
                    opacity: _logoOpacity.value,
                    child: Transform.scale(
                      scale: _logoScale.value,
                      child: const _VennLogo(size: 120),
                    ),
                  );
                },
              ),

              const SizedBox(height: 28),

              // ── App name ───────────────────────────────────────
              AnimatedBuilder(
                animation: _textCtrl,
                builder: (context, _) {
                  return Opacity(
                    opacity: _textOpacity.value,
                    child: const _VennWordmark(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Venn diagram logo (two overlapping circles) ───────────────────────────────

class _VennLogo extends StatelessWidget {
  final double size;
  const _VennLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.72,
      child: CustomPaint(painter: _VennPainter()),
    );
  }
}

class _VennPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height * 0.5;
    final cy = size.height * 0.5;
    final overlap = r * 0.45;

    final lx = size.width * 0.5 - overlap * 0.5;
    final rx = size.width * 0.5 + overlap * 0.5;

    // Outer glow
    final glowPaint = Paint()
      ..color = VennColors.green.withOpacity(0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);

    canvas.drawCircle(Offset(lx, cy), r + 6, glowPaint);
    canvas.drawCircle(Offset(rx, cy), r + 6, glowPaint);

    // Left circle
    final leftPaint = Paint()
      ..color = VennColors.green.withOpacity(0.55)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(lx, cy), r, leftPaint);

    // Right circle
    final rightPaint = Paint()
      ..color = VennColors.green.withOpacity(0.55)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(rx, cy), r, rightPaint);

    // Intersection highlight (brighter center)
    final path = _intersectionPath(lx, rx, cy, r);
    final interPaint = Paint()
      ..color = VennColors.green.withOpacity(0.55)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, interPaint);

    // Circle outlines
    final strokePaint = Paint()
      ..color = VennColors.green.withOpacity(0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(Offset(lx, cy), r, strokePaint);
    canvas.drawCircle(Offset(rx, cy), r, strokePaint);
  }

  Path _intersectionPath(double lx, double rx, double cy, double r) {
    // Approximate intersection as the lens shape between two circles
    final path = Path();
    const steps = 60;
    bool started = false;

    for (int i = 0; i <= steps; i++) {
      final angle = (i / steps) * 2 * math.pi;
      final px = lx + r * math.cos(angle);
      final py = cy + r * math.sin(angle);
      final distToRight = math.sqrt((px - rx) * (px - rx) + (py - cy) * (py - cy));
      if (distToRight <= r) {
        if (!started) {
          path.moveTo(px, py);
          started = true;
        } else {
          path.lineTo(px, py);
        }
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Wordmark ──────────────────────────────────────────────────────────────────

class _VennWordmark extends StatelessWidget {
  const _VennWordmark();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Builder(builder: (context) {
          final c = context.vColors;
          return Column(
            children: [
              Text(
                'venn',
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                  letterSpacing: 6,
                  shadows: [
                    Shadow(
                      color: c.green.withOpacity(0.35),
                      blurRadius: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'less scrolling. more living.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w300,
                  color: c.textMuted,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}
