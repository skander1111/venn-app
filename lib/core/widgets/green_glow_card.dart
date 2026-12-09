import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';

class GreenGlowCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final bool active;
  final bool intense;

  const GreenGlowCard({
    super.key,
    required this.child,
    this.padding,
    this.active = false,
    this.intense = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VennColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active
              ? VennColors.green.withOpacity(intense ? 0.6 : 0.3)
              : VennColors.border,
          width: active ? 1.5 : 1,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: VennColors.green.withOpacity(intense ? 0.2 : 0.08),
                  blurRadius: intense ? 24 : 14,
                  spreadRadius: intense ? 2 : 0,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}
