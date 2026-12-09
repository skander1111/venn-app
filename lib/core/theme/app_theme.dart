import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'venn_colors.dart';

/// Venn typography: big, bold, friendly headings (Bricolage Grotesque) and a
/// clean body face (DM Sans).
class VennType {
  static TextStyle display({
    double size = 28,
    FontWeight weight = FontWeight.w800,
    Color color = VennColors.ink,
    double? height,
    double letterSpacing = -0.6,
  }) =>
      GoogleFonts.bricolageGrotesque(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  static TextStyle body({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    Color color = VennColors.ink,
    double? height,
  }) =>
      GoogleFonts.dmSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );
}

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

  static const blue          = VennColors.sky;
  static const blueSoft      = VennColors.sky;
  static const blueGlow      = VennColors.tealGlow;

  static const indigo        = VennColors.sky;
  static const indigoSoft    = VennColors.indigoSoft;
  static const indigoGlow    = VennColors.tealGlow;

  static const gold          = VennColors.gold;
  static const goldGlow      = VennColors.goldGlow;

  static const danger        = VennColors.danger;
  static const textPrimary   = VennColors.textPrimary;
  static const textSecondary = VennColors.textSecondary;
  static const textMuted     = VennColors.textMuted;
  static const textDim       = VennColors.textDim;

  // ── Backwards compat ───────────────────────────
  static const rose          = VennColors.orange;
  static const roseSoft      = VennColors.orangeSoft;

  static const overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: VennColors.surface,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  // ── Theme ──────────────────────────────────────
  static ThemeData get theme {
    final base = ThemeData.light(useMaterial3: true);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.light(
        primary:   VennColors.orange,
        onPrimary: VennColors.onAccent,
        secondary: VennColors.sky,
        onSecondary: VennColors.onAccent,
        tertiary:  VennColors.sun,
        surface:   VennColors.surface,
        onSurface: VennColors.ink,
        error:     VennColors.danger,
      ),
      textTheme: GoogleFonts.dmSansTextTheme(base.textTheme).apply(
        bodyColor:    VennColors.ink,
        displayColor: VennColors.ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyle,
        iconTheme: const IconThemeData(color: VennColors.ink),
        titleTextStyle: VennType.display(size: 22),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: VennColors.surface,
        selectedItemColor: VennColors.orange,
        unselectedItemColor: VennColors.textDim,
        elevation: 0,
      ),
      dividerColor: VennColors.border,
      cardColor: VennColors.surface,
      iconTheme: const IconThemeData(color: VennColors.ink),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: VennColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: VennColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: VennColors.orange,
          foregroundColor: VennColors.onAccent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: VennColors.orange),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: VennColors.orange,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: VennColors.surface,
        hintStyle: const TextStyle(color: VennColors.textDim),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: VennColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: VennColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: VennColors.orange, width: 1.5),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor:   VennColors.orange,
        inactiveTrackColor: VennColors.border,
        thumbColor:         VennColors.orange,
        overlayColor:       VennColors.greenGlow,
        trackHeight: 4,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 9),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return VennColors.onAccent;
          }
          return VennColors.textDim;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return VennColors.orange;
          return VennColors.surfaceHigh;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return VennColors.orange;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(VennColors.onAccent),
        side: const BorderSide(color: VennColors.borderLight, width: 1.5),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: VennColors.ink,
        contentTextStyle: const TextStyle(color: VennColors.cream),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Backwards compat alias ─────────────────────
  static ThemeData get darkTheme => theme;
}
