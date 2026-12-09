import 'package:flutter/material.dart';

class VennLogo extends StatelessWidget {
  final double height;
  final bool showText;

  const VennLogo({
    super.key,
    this.height = 48,
    this.showText = true,
  });

  @override
  Widget build(BuildContext context) {
    final circleSize = height * 0.72;
    final overlap = circleSize * 0.38;

    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: circleSize * 2 - overlap,
            height: circleSize,
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _GradientCircle(
                    size: circleSize,
                    colors: const [Color(0xFF003D1A), Color(0xFF00A152)],
                  ),
                ),
                Positioned(
                  left: circleSize - overlap,
                  child: _GradientCircle(
                    size: circleSize,
                    colors: const [Color(0xFF00E676), Color(0xFF69FF47)],
                  ),
                ),
              ],
            ),
          ),
          if (showText) ...[
            SizedBox(width: height * 0.18),
            Text(
              'Venn',
              style: TextStyle(
                color: Colors.white,
                fontSize: height * 0.62,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.8,
                height: 1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GradientCircle extends StatelessWidget {
  final double size;
  final List<Color> colors;

  const _GradientCircle({required this.size, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
    );
  }
}
