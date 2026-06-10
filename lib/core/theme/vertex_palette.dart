import 'package:flutter/material.dart';

/// Premium "Vertex" visual language used by all post-login screens.
///
/// This palette intentionally lives outside of [AppColors] so that the
/// shared app theme (used by dialogs, snackbars, etc.) can remain unchanged.
/// Every post-login screen references these tokens directly.
class VertexPalette {
  VertexPalette._();

  // Surfaces
  static const Color darkNavy = Color(0xFF071225);
  static const Color deepNavy = Color(0xFF040816);
  static const Color cardBase = Color(0xFF0E1730);

  // Neon brand accents
  static const Color primaryBlue = Color(0xFF18C8FF);
  static const Color secondaryViolet = Color(0xFF7B61FF);
  static const Color accentMagenta = Color(0xFFFF2D9A);

  // Text
  static const Color textPrimary = Color(0xFFF3F6FF);
  static const Color textSecondary = Color(0xFFB6BED6);
  static const Color textFaint = Color(0xFF7A84A8);

  // Semantic (tuned for dark backgrounds)
  static const Color success = Color(0xFF22E7A2);
  static const Color warning = Color(0xFFFFB547);
  static const Color danger = Color(0xFFFF5C7C);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBlue, secondaryViolet, accentMagenta],
    stops: [0.0, 0.55, 1.0],
  );

  static final LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Colors.white.withValues(alpha: 0.08),
      Colors.white.withValues(alpha: 0.03),
    ],
  );

  static final LinearGradient cardGlowBorder = LinearGradient(
    colors: [
      primaryBlue.withValues(alpha: 0.55),
      secondaryViolet.withValues(alpha: 0.40),
      accentMagenta.withValues(alpha: 0.55),
    ],
  );

  /// Standard dark glass card decoration.
  static BoxDecoration glassCard({
    double radius = 22,
    Color? glowColor,
    double glowAlpha = 0.14,
  }) {
    final g = glowColor ?? primaryBlue;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: glassGradient,
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.10),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: g.withValues(alpha: glowAlpha),
          blurRadius: 34,
          spreadRadius: -6,
          offset: const Offset(0, 18),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.30),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  static const TextStyle eyebrow = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w800,
    color: textFaint,
    letterSpacing: 1.4,
  );

  static const TextStyle h1 = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w900,
    color: textPrimary,
    letterSpacing: -0.4,
    height: 1.1,
  );

  static const TextStyle h2 = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    color: textPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle title = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: textPrimary,
    letterSpacing: -0.1,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    color: textSecondary,
    height: 1.4,
  );

  static const TextStyle subtle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    color: textFaint,
    height: 1.35,
  );
}
