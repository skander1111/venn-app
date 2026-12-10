import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';

enum VennBgStyle {
  /// Drifting aurora orbs + floating particles — used on Login / Register
  aurora,

  /// Radar rings + sweep arm + particles — used on Mood Hub
  radar,
}

// ── Public widget ──────────────────────────────────────────────────────────────

class VennParticleBg extends StatefulWidget {
  final VennBgStyle style;
  const VennParticleBg({super.key, this.style = VennBgStyle.aurora});

  @override
  State<VennParticleBg> createState() => _VennParticleBgState();
}

class _VennParticleBgState extends State<VennParticleBg>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    final rng = math.Random(42);
    _particles = List.generate(42, (_) => _Particle(
      x: rng.nextDouble(),
      y: rng.nextDouble(),
      speed: 0.012 + rng.nextDouble() * 0.038,
      size: 0.7 + rng.nextDouble() * 2.0,
      opacity: 0.12 + rng.nextDouble() * 0.42,
    ));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => SizedBox.expand(
        child: CustomPaint(
          painter: _BgPainter(
            t: _ctrl.value,
            style: widget.style,
            particles: _particles,
          ),
        ),
      ),
    );
  }
}

// ── Particle data ──────────────────────────────────────────────────────────────

class _Particle {
  final double x;
  final double y;
  final double speed;
  final double size;
  final double opacity;

  const _Particle({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.opacity,
  });
}

// ── CustomPainter ──────────────────────────────────────────────────────────────

class _BgPainter extends CustomPainter {
  final double t;
  final VennBgStyle style;
  final List<_Particle> particles;

  const _BgPainter({
    required this.t,
    required this.style,
    required this.particles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _drawGlowOrbs(canvas, size);
    _drawDotGrid(canvas, size);
    _drawParticles(canvas, size);
    if (style == VennBgStyle.radar) {
      _drawRadarRings(canvas, size);
      _drawRadarSweep(canvas, size);
    }
    _drawHorizontalSheen(canvas, size);
    _drawVignette(canvas, size);
  }

  // ── Animated glow orbs (slow-drift aurora) ─────────────────────────────────

  void _drawGlowOrbs(Canvas canvas, Size size) {
    final a = t * math.pi * 2;

    // Top-left electric green
    _paintOrb(
      canvas,
      Offset(
        size.width * 0.12 + math.cos(a * 0.28) * 55,
        size.height * 0.10 + math.sin(a * 0.18) * 45,
      ),
      size.width * 0.55,
      VennColors.green,
      0.12,
    );

    // Center-right teal
    _paintOrb(
      canvas,
      Offset(
        size.width * 0.88 + math.cos(a * 0.19 + 1.1) * 50,
        size.height * 0.38 + math.sin(a * 0.27 + 0.6) * 65,
      ),
      size.width * 0.48,
      VennColors.sun,
      0.08,
    );

    // Bottom deep green
    _paintOrb(
      canvas,
      Offset(
        size.width * 0.28 + math.cos(a * 0.14 + 2.2) * 40,
        size.height * 0.90 + math.sin(a * 0.22 + 1.4) * 30,
      ),
      size.width * 0.52,
      VennColors.greenDeep,
      0.10,
    );

    // Extra: small bright accent top-right
    _paintOrb(
      canvas,
      Offset(
        size.width * 0.80 + math.cos(a * 0.35 + 3.0) * 30,
        size.height * 0.08 + math.sin(a * 0.30 + 2.0) * 25,
      ),
      size.width * 0.22,
      VennColors.greenBright,
      0.06,
    );
  }

  void _paintOrb(
      Canvas canvas, Offset center, double radius, Color color, double opacity) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color.withOpacity(opacity), color.withOpacity(0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  // ── Dot grid ───────────────────────────────────────────────────────────────

  void _drawDotGrid(Canvas canvas, Size size) {
    const spacing = 30.0;
    final paint = Paint()
      ..color = VennColors.green.withOpacity(0.030)
      ..style = PaintingStyle.fill;

    for (double x = spacing / 2; x < size.width; x += spacing) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, paint);
      }
    }
  }

  // ── Floating particles ─────────────────────────────────────────────────────

  void _drawParticles(Canvas canvas, Size size) {
    for (final p in particles) {
      // Particles drift upward and wrap
      final currentY = ((p.y - t * p.speed) % 1.0 + 1.0) % 1.0;
      final px = p.x * size.width;
      final py = currentY * size.height;

      // Fade near top and bottom so wrapping is invisible
      final edgeFade =
          math.min(currentY * 6, 1.0) * math.min((1 - currentY) * 6, 1.0);

      final paint = Paint()
        ..color = VennColors.green.withOpacity(p.opacity * edgeFade)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(px, py), p.size, paint);
    }
  }

  // ── Radar rings (expand + fade from center) ────────────────────────────────

  void _drawRadarRings(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.40;
    final maxR = size.shortestSide * 0.70;
    const ringCount = 6;

    for (int i = 0; i < ringCount; i++) {
      final phase = (t + i / ringCount) % 1.0;
      final radius = maxR * phase;
      final opacity = (1.0 - phase) * 0.14;

      final paint = Paint()
        ..color = VennColors.green.withOpacity(opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(Offset(cx, cy), radius, paint);
    }

    // Static base rings for depth
    for (final scale in [0.22, 0.44, 0.66, 0.88]) {
      final paint = Paint()
        ..color = VennColors.green.withOpacity(0.030)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      canvas.drawCircle(Offset(cx, cy), maxR * scale, paint);
    }

    // Cross-hair lines
    final linePaint = Paint()
      ..color = VennColors.green.withOpacity(0.025)
      ..strokeWidth = 0.8;
    canvas.drawLine(
        Offset(cx - maxR, cy), Offset(cx + maxR, cy), linePaint);
    canvas.drawLine(
        Offset(cx, cy - maxR), Offset(cx, cy + maxR), linePaint);
  }

  // ── Rotating radar sweep wedge ─────────────────────────────────────────────

  void _drawRadarSweep(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.40;
    final maxR = size.shortestSide * 0.70;
    final angle = t * math.pi * 2 - math.pi / 2;
    const wedge = math.pi / 5.5; // ~33°

    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: maxR);
    final paint = Paint()
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: angle,
        endAngle: angle + wedge,
        colors: [
          VennColors.green.withOpacity(0.0),
          VennColors.green.withOpacity(0.10),
        ],
      ).createShader(rect)
      ..style = PaintingStyle.fill;

    canvas.drawArc(rect, angle, wedge, true, paint);

    // Leading edge bright line
    final linePaint = Paint()
      ..color = VennColors.green.withOpacity(0.35)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(cx, cy),
      Offset(
        cx + math.cos(angle + wedge) * maxR,
        cy + math.sin(angle + wedge) * maxR,
      ),
      linePaint,
    );
  }

  // ── Subtle horizontal sheen (premium glass effect) ─────────────────────────

  void _drawHorizontalSheen(Canvas canvas, Size size) {
    // A faint bright horizontal band that slowly moves down the screen
    final sheenY = ((t * 1.4) % 1.0) * size.height;
    const sheenHeight = 60.0;

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          VennColors.greenBright.withOpacity(0.025),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(
          0, sheenY - sheenHeight / 2, size.width, sheenHeight));

    canvas.drawRect(
      Rect.fromLTWH(0, sheenY - sheenHeight / 2, size.width, sheenHeight),
      paint,
    );
  }

  // ── Radial vignette to keep edges dark ────────────────────────────────────

  void _drawVignette(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.longestSide * 0.75;
    final paint = Paint()
      ..shader = RadialGradient(
        // Fade from *transparent cream* (not transparent black, which
        // turns grey on a light background).
        colors: [
          VennColors.background.withOpacity(0),
          VennColors.background.withOpacity(0.60),
        ],
        stops: const [0.45, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(_BgPainter old) => old.t != t;
}
