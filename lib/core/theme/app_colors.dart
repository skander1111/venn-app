import 'package:flutter/material.dart';

/// Access with: context.vColors
/// Returns the correct color set based on the active theme (day/night).
extension VennColorsContext on BuildContext {
  _VColors get vColors {
    final isDark = Theme.of(this).brightness == Brightness.dark;
    return isDark ? _VColors._dark() : _VColors._day();
  }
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

  const _VColors({
    required this.background,
    required this.surface,
    required this.surfaceUp,
    required this.surfaceHigh,
    required this.border,
    required this.borderLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDim,
    required this.green,
    required this.blue,
    required this.isDark,
  });

  factory _VColors._dark() => const _VColors(
        background:    Color(0xFF080C16),
        surface:       Color(0xFF0E1525),
        surfaceUp:     Color(0xFF131C30),
        surfaceHigh:   Color(0xFF192540),
        border:        Color(0xFF1C2E50),
        borderLight:   Color(0xFF223860),
        textPrimary:   Color(0xFFE8F5E9),
        textSecondary: Color(0xFF81C784),
        textMuted:     Color(0xFF4CAF50),
        textDim:       Color(0xFF2E7D32),
        green:         Color(0xFF00E676),
        blue:          Color(0xFF00BFA5),
        isDark:        true,
      );

  factory _VColors._day() => const _VColors(
        background:    Color(0xFFF4F7FF),
        surface:       Color(0xFFFFFFFF),
        surfaceUp:     Color(0xFFE8EEFF),
        surfaceHigh:   Color(0xFFD6E0FA),
        border:        Color(0xFFBDCCED),
        borderLight:   Color(0xFF9DB4E0),
        textPrimary:   Color(0xFF1A2B4A),  // deep navy (was white)
        textSecondary: Color(0xFF2D4E8A),
        textMuted:     Color(0xFF5B7BB0),
        textDim:       Color(0xFF8FAAD4),
        green:         Color(0xFF00A86B),
        blue:          Color(0xFF1565C0),  // premium blue
        isDark:        false,
      );
}
