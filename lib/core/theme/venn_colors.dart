import 'package:flutter/material.dart';

/// "Warm daylight" — Venn's palette.
///
/// Venn is the app that gets you off your phone, so it should feel like a
/// sunny Saturday afternoon outside: warm cream paper, ink-black type, one
/// loud sunset-orange accent and a sky-blue second colour.
///
/// The old names (`green`, `teal`, `lime`, `gold` …) are kept so existing
/// widgets keep compiling: `green` is now the primary accent (sunset orange),
/// `teal` / `blue` is sky blue and `gold` / `lime` is sun yellow.
class VennColors {
  // ── Core brand ───────────────────────────────────────────────────────
  static const cream         = Color(0xFFFFF8EE);
  static const ink           = Color(0xFF141414);
  static const orange        = Color(0xFFFF5A36); // sunset orange
  static const orangeDeep    = Color(0xFFE8431F);
  static const orangeSoft    = Color(0xFFFF8A6B);
  static const orangeTint    = Color(0xFFFFE6DD);
  static const sky           = Color(0xFF3D7BFF); // sky blue
  static const skyTint       = Color(0xFFE4EDFF);
  static const sun           = Color(0xFFFFC233); // sun yellow
  static const sunTint       = Color(0xFFFFF2CC);
  static const leaf          = Color(0xFF22A563); // success / "going"
  static const leafTint      = Color(0xFFDDF5E8);

  /// Text / icons placed on a solid accent (orange, sky) background.
  static const onAccent      = Color(0xFFFFFFFF);

  // ── Backgrounds ──────────────────────────────────────────────────────
  static const background    = cream;
  static const backgroundMid = Color(0xFFFFF3E3);
  static const surface       = Color(0xFFFFFFFF);
  static const surfaceUp     = Color(0xFFFBF0E1);
  static const surfaceHigh   = Color(0xFFF3E3CD);

  // ── Borders ──────────────────────────────────────────────────────────
  static const border        = Color(0xFFEBDDCA);
  static const borderLight   = Color(0xFFDCC8AC);

  // ── Primary (name kept for compatibility) = sunset orange ────────────
  static const green         = orange;
  static const greenBright   = orangeSoft;
  static const greenDeep     = orangeDeep;
  static const greenDark     = orangeTint;
  static const greenGlow     = Color(0x26FF5A36);
  static const greenGlowSoft = Color(0x14FF5A36);

  // ── Secondary = sky blue ─────────────────────────────────────────────
  static const teal          = sky;
  static const tealGlow      = Color(0x203D7BFF);

  // ── Accent = sun yellow ──────────────────────────────────────────────
  static const lime          = sun;
  static const limeGlow      = Color(0x33FFC233);

  static const gold          = sun;
  static const goldSoft      = Color(0xFFFFD66E);
  static const goldDeep      = Color(0xFFE0A100);
  static const goldGlow      = Color(0x33FFC233);

  // ── Danger ───────────────────────────────────────────────────────────
  static const danger        = Color(0xFFE5484D);
  static const dangerSoft    = Color(0xFFF07A7E);

  // ── Text ─────────────────────────────────────────────────────────────
  static const textPrimary   = ink;
  static const textSecondary = Color(0xFF4A4540);
  static const textMuted     = Color(0xFF7A726A);
  static const textDim       = Color(0xFFA39A90);

  // Const ink tints (replacements for Colors.white70 etc. from the old
  // dark theme — usable inside `const` widgets).
  static const ink70         = Color(0xB3141414);
  static const ink60         = Color(0x99141414);
  static const ink54         = Color(0x8A141414);
  static const ink38         = Color(0x61141414);
  static const ink24         = Color(0x3D141414);
  static const ink12         = Color(0x1F141414);
  static const ink10         = Color(0x1A141414);

  // ── Gradients ────────────────────────────────────────────────────────
  static const primaryGradient = LinearGradient(
    colors: [orange, Color(0xFFFF7A45)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const deepGradient = LinearGradient(
    colors: [orangeDeep, orange],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const skyGradient = LinearGradient(
    colors: [sky, Color(0xFF6B9BFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const surfaceGradient = LinearGradient(
    colors: [surface, surfaceUp],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [cream, backgroundMid],
  );

  // ── Backwards-compat aliases (older code references these) ───────────
  static const greenSoft    = greenBright;
  static const blue         = sky;
  static const blueSoft     = sky;
  static const blueDeep     = Color(0xFF2A5FD6);
  static const blueGlow     = tealGlow;
  static const indigo       = sky;
  static const indigoSoft   = Color(0xFF6B9BFF);
  static const indigoGlow   = tealGlow;
  static const rose         = orange;
  static const roseSoft     = orangeSoft;

  static const indigoGradient = skyGradient;
  static const goldGradient   = LinearGradient(
    colors: [sun, goldDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
