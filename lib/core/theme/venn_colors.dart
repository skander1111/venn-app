import 'package:flutter/material.dart';

/// "Forest at dusk" — warm dark palette.
///
/// Identity: still green-led, but **sage / moss / eucalyptus** instead of
/// neon. Backgrounds are warm charcoal-greens (no cold blue-black). Accent
/// is a warm aged-gold instead of toxic lime. Reads as calm + human + grown-up
/// across the diverse intent categories (study, garden, gym, food, music…).
class VennColors {
  // ── Backgrounds (warm charcoal, never blue-black) ────────────────────
  static const background    = Color(0xFF0F1310);
  static const backgroundMid = Color(0xFF131814);
  static const surface       = Color(0xFF1A201B);
  static const surfaceUp     = Color(0xFF232A24);
  static const surfaceHigh   = Color(0xFF2D362F);

  // ── Borders (warm green-tinted) ──────────────────────────────────────
  static const border        = Color(0xFF2C342E);
  static const borderLight   = Color(0xFF3A453C);

  // ── Primary — Sage (was electric neon) ───────────────────────────────
  static const green         = Color(0xFF7FB37C); // sage
  static const greenBright   = Color(0xFFA4D49E); // soft moss
  static const greenDeep     = Color(0xFF4A7C4D); // forest
  static const greenDark     = Color(0xFF1F3220);
  static const greenGlow     = Color(0x257FB37C);
  static const greenGlowSoft = Color(0x127FB37C);

  // ── Secondary — muted Teal ───────────────────────────────────────────
  static const teal          = Color(0xFF5C9C99);
  static const tealGlow      = Color(0x205C9C99);

  // ── Accent — warm aged Gold (replaces toxic lime) ────────────────────
  static const lime          = Color(0xFFC8A165); // warm gold-tan
  static const limeGlow      = Color(0x20C8A165);

  // ── Gold — reputation (slightly warmer) ──────────────────────────────
  static const gold          = Color(0xFFD4A661);
  static const goldSoft      = Color(0xFFE1B97D);
  static const goldGlow      = Color(0x20D4A661);

  // ── Danger — terracotta instead of fire-engine red ───────────────────
  static const danger        = Color(0xFFD96552);
  static const dangerSoft    = Color(0xFFE08775);

  // ── Text (warm cream / muted sage) ───────────────────────────────────
  static const textPrimary   = Color(0xFFEDE8DD);
  static const textSecondary = Color(0xFFA8B5A6);
  static const textMuted     = Color(0xFF6F8472);
  static const textDim       = Color(0xFF4A5C4D);

  // ── Gradients ────────────────────────────────────────────────────────
  static const primaryGradient = LinearGradient(
    colors: [green, greenBright],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const deepGradient = LinearGradient(
    colors: [greenDeep, green],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const surfaceGradient = LinearGradient(
    colors: [surface, surfaceUp],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0F1310),
      Color(0xFF161D17),
      Color(0xFF0F1310),
    ],
  );

  // ── Backwards-compat aliases (older code references these) ───────────
  static const greenSoft    = greenBright;
  static const blue         = teal;
  static const blueSoft     = teal;
  static const blueDeep     = greenDeep;
  static const blueGlow     = tealGlow;
  static const indigo       = greenDeep;
  static const indigoSoft   = green;
  static const indigoGlow   = greenGlow;
  static const rose         = green;
  static const roseSoft     = greenBright;

  // ── Legacy gradient aliases ─────────────────────────────────────────
  static const indigoGradient  = deepGradient;
  static const goldGradient    = LinearGradient(
    colors: [gold, Color(0xFFB8893E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
