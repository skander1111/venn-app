import 'package:flutter/material.dart';
import 'venn_colors.dart';

/// Access with: context.vColors
/// Venn now has a single "Warm daylight" palette; the dark/day split is kept
/// only so older call sites that read `c.isDark` keep compiling.
extension VennColorsContext on BuildContext {
  _VColors get vColors => const _VColors._daylight();
}

class _VColors {
  final Color background;
  final Color surface;
  final Color surfaceUp;
  final Color surfaceHigh;
  final Color border;
  final Color borderLight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDim;
  final Color green;
  final Color blue;
  final bool isDark;

  const _VColors._daylight()
      : background = VennColors.background,
        surface = VennColors.surface,
        surfaceUp = VennColors.surfaceUp,
        surfaceHigh = VennColors.surfaceHigh,
        border = VennColors.border,
        borderLight = VennColors.borderLight,
        textPrimary = VennColors.textPrimary,
        textSecondary = VennColors.textSecondary,
        textMuted = VennColors.textMuted,
        textDim = VennColors.textDim,
        green = VennColors.orange,
        blue = VennColors.sky,
        isDark = false;
}
