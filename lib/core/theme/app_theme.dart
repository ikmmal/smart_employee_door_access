import 'package:flutter/material.dart';

/// Unified design tokens for the app.
///
/// Palette follows the smart-security / fintech premium look:
///   Background:   #F5F7FB
///   Primary Blue: #1E3A8A
///   Accent Indigo:#6366F1
///   Success:      #22C55E
///   Error:        #EF4444
///   Text Primary: #111827
///   Text Secondary: #6B7280
class AppColors {
  AppColors._();

  // Brand
  static const Color primaryBlue = Color(0xFF1E3A8A);
  static const Color primaryBlueDark = Color(0xFF172554);
  static const Color primaryBlueLight = Color(0xFF6366F1);
  static const Color accentIndigo = Color(0xFF6366F1);
  static const Color accentViolet = Color(0xFF8B5CF6);

  // Neutral / surface
  static const Color background = Color(0xFFF5F7FB);
  // Legacy alias (kept to avoid breaking older imports)
  static const Color backgroundWhite = background;
  static const Color backgroundGrey = Color(0xFFEEF2F7);
  static const Color surfaceWhite = Colors.white;
  static const Color borderSoft = Color(0xFFE8ECF4);

  // Text
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textLight = Color(0xFF9CA3AF);

  // Semantic
  static const Color success = Color(0xFF22C55E);
  static const Color successLight = Color(0xFF4ADE80);
  static const Color error = Color(0xFFEF4444);
  static const Color errorLight = Color(0xFFF87171);
  static const Color warning = Color(0xFFF59E0B);

  // ------- Gradients -------

  /// Primary brand gradient #1E3A8A -> #6366F1
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBlue, accentIndigo],
  );

  /// Legacy alias
  static const LinearGradient cardGradient = primaryGradient;

  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF22C55E), Color(0xFF4ADE80)],
  );

  static const LinearGradient errorGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFEF4444), Color(0xFFF87171)],
  );

  /// Subtle page-level backdrop gradient
  static const LinearGradient pageBackdrop = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF5F7FB), Color(0xFFEEF2FF)],
  );
}

/// Typography tokens.
class AppText {
  AppText._();

  static const TextStyle h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    letterSpacing: -0.6,
    height: 1.1,
  );

  static const TextStyle h2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    letterSpacing: -0.3,
  );

  static const TextStyle title = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const TextStyle subtle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  static const TextStyle eyebrow = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
    letterSpacing: 1.4,
  );
}

/// Reusable shadow presets.
class AppShadows {
  AppShadows._();

  /// Standard soft card shadow
  static List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 22,
      offset: const Offset(0, 10),
    ),
    BoxShadow(
      color: AppColors.accentIndigo.withValues(alpha: 0.05),
      blurRadius: 30,
      offset: const Offset(0, 4),
    ),
  ];

  /// Deep brand glow used on gradient / hero cards
  static List<BoxShadow> deepBrandGlow = [
    BoxShadow(
      color: AppColors.primaryBlue.withValues(alpha: 0.40),
      blurRadius: 32,
      spreadRadius: 1,
      offset: const Offset(0, 18),
    ),
    BoxShadow(
      color: AppColors.accentIndigo.withValues(alpha: 0.36),
      blurRadius: 48,
      offset: const Offset(0, 28),
    ),
  ];

  /// Floating element / pill shadow
  static List<BoxShadow> floating = [
    BoxShadow(
      color: AppColors.accentIndigo.withValues(alpha: 0.35),
      blurRadius: 22,
      offset: const Offset(0, 10),
    ),
    BoxShadow(
      color: AppColors.primaryBlue.withValues(alpha: 0.22),
      blurRadius: 36,
      offset: const Offset(0, 18),
    ),
  ];

  static List<BoxShadow> glow(Color color,
      {double blur = 18, double spread = 1, Offset offset = const Offset(0, 6)}) {
    return [
      BoxShadow(
        color: color.withValues(alpha: 0.55),
        blurRadius: blur,
        spreadRadius: spread,
        offset: offset,
      ),
      BoxShadow(
        color: color.withValues(alpha: 0.25),
        blurRadius: blur * 1.7,
        offset: Offset(offset.dx, offset.dy + 6),
      ),
    ];
  }
}

/// App theme configuration.
class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryBlue,
        brightness: Brightness.light,
        primary: AppColors.primaryBlue,
        onPrimary: Colors.white,
        secondary: AppColors.accentIndigo,
        surface: AppColors.surfaceWhite,
        error: AppColors.error,
      ),
      scaffoldBackgroundColor: AppColors.background,

      appBarTheme: const AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),

      cardTheme: CardThemeData(
        elevation: 2,
        shadowColor: AppColors.primaryBlue.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.borderSoft),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.borderSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide:
              const BorderSide(color: AppColors.accentIndigo, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        hintStyle: const TextStyle(color: AppColors.textLight),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.borderSoft,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
