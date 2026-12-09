import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'venn_colors.dart';

class AppTheme {
  // ── Shortcuts ──────────────────────────────────
  static const background    = VennColors.background;
  static const surface       = VennColors.surface;
  static const surfaceUp     = VennColors.surfaceUp;
  static const surfaceHigh   = VennColors.surfaceHigh;
  static const border        = VennColors.border;
  static const borderLight   = VennColors.borderLight;

  static const green         = VennColors.green;
  static const greenBright   = VennColors.greenBright;
  static const greenSoft     = VennColors.greenBright;
  static const greenDeep     = VennColors.greenDeep;
  static const greenGlow     = VennColors.greenGlow;

  static const blue          = VennColors.teal;
  static const blueSoft      = VennColors.teal;
  static const blueGlow      = VennColors.tealGlow;

  static const indigo        = VennColors.greenDeep;
  static const indigoSoft    = VennColors.green;
  static const indigoGlow    = VennColors.greenGlow;

  static const gold          = VennColors.gold;
  static const goldGlow      = VennColors.goldGlow;

  static const danger        = VennColors.danger;
  static const textPrimary   = VennColors.textPrimary;
  static const textSecondary = VennColors.textSecondary;
  static const textMuted     = VennColors.textMuted;
  static const textDim       = VennColors.textDim;

  // ── Backwards compat ───────────────────────────
  static const rose          = VennColors.green;
  static const roseSoft      = VennColors.greenBright;

  // ── Theme ──────────────────────────────────────
  static ThemeData get theme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary:   VennColors.green,
        secondary: VennColors.teal,
        tertiary:  VennColors.lime,
        surface:   VennColors.surface,
        error:     VennColors.danger,
      ),
      textTheme: GoogleFonts.dmSansTextTheme(
        ThemeData.dark().textTheme.apply(
          bodyColor:    VennColors.textPrimary,
          displayColor: VennColors.textPrimary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
        iconTheme: IconThemeData(color: VennColors.textPrimary),
        titleTextStyle: TextStyle(
          color: VennColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: VennColors.surface,
        selectedItemColor: VennColors.green,
        unselectedItemColor: VennColors.textDim,
        elevation: 0,
      ),
      dividerColor: VennColors.border,
      cardColor: VennColors.surface,
      iconTheme: const IconThemeData(color: VennColors.textPrimary),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: VennColors.surface,
        hintStyle: const TextStyle(color: VennColors.textDim),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VennColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VennColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: VennColors.green.withOpacity(0.7),
            width: 1.5,
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor:   VennColors.green,
        inactiveTrackColor: VennColors.border,
        thumbColor:         VennColors.green,
        overlayColor:       VennColors.greenGlow,
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return VennColors.green;
          return VennColors.textDim;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return VennColors.green.withOpacity(0.3);
          }
          return VennColors.border;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return VennColors.green;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: VennColors.border, width: 1.5),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: VennColors.surfaceUp,
        contentTextStyle: const TextStyle(color: VennColors.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Backwards compat alias ─────────────────────
  static ThemeData get darkTheme => theme;
}
