import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';

class AmbientGlow extends StatelessWidget {
  final AlignmentGeometry alignment;
  final Color? color;
  final double size;
  final double opacity;

  const AmbientGlow({
    super.key,
    this.alignment = Alignment.topRight,
    this.color,
    this.size = 280,
    this.opacity = 0.06,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                (color ?? VennColors.green).withOpacity(opacity),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
