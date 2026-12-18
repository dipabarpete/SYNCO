import 'package:flutter/material.dart';

/// SYNCO Theme Color Palette
/// Warm cream background with soft pink glow, pink/orange/coral/olive/dark-green accents.
class AppColors {
  // Core Palette (from reference)
  static const Color creamWhite = Color(0xFFF3E8D8);
  static const Color blushPinkLight = Color(0xFFF7B8CC);
  static const Color blushPink = Color(0xFFF780AC);
  static const Color babyPink = Color(0xFFFCE4EC);
  static const Color babyPinkAccent = Color(0xFFF7B8CC);
  static const Color softLavender = Color(0xFFFCE4EC);
  static const Color lavenderAccent = Color(0xFFF7B8CC);
  static const Color lightLavenderBg = Color(0xFFF0F6EA);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color paleGreenCard = Color(0xFFF0F6EA);

  // Semantic & Card Accents
  static const Color accentPink = Color(0xFFF780AC);
  static const Color accentOrange = Color(0xFFF4A631);
  static const Color accentCoral = Color(0xFFEE5A40);
  static const Color accentOlive = Color(0xFFA89830);
  static const Color darkGreen = Color(0xFF3F5E0E);

  // Mapped Shared Tokens (keeps existing token names consistent across screens)
  static const Color softPurple = Color(0xFFF780AC);
  static const Color deepPurple = Color(0xFF3F5E0E);
  static const Color softPurpleLight = Color(0xFFF7B8CC);
  static const Color rosePink = Color(0xFFF780AC);
  static const Color deepRose = Color(0xFFEE5A40);
  static const Color peachCoral = Color(0xFFF4A631);
  static const Color mintGreen = Color(0xFFF0F6EA);
  static const Color skyBlue = Color(0xFFF7B8CC);
  static const Color pendingAmber = Color(0xFFF4A631);
  static const Color pendingAmberSoft = Color(0xFFFDF3DF);
  static const Color confirmedGreen = Color(0xFF3F5E0E);

  // Semantic Status Tokens (palette-aligned)
  static const Color success = Color(0xFF3F5E0E);
  static const Color successBg = Color(0xFFF0F6EA);
  static const Color warning = Color(0xFFF4A631);
  static const Color warningBg = Color(0xFFFDF3DF);
  static const Color error = Color(0xFFEE5A40);
  static const Color errorBg = Color(0xFFFFECEA);

  // Text & Neutrals (high-contrast dark text)
  static const Color textDark = Color(0xFF222222);
  static const Color textMedium = Color(0xFF4F4A42);
  static const Color textLight = Color(0xFF7A7368);
  static const Color lightGrey = Color(0xFFF7EFE4);
  static const Color borderGrey = Color(0xFFE4D6C3);
  static const Color shadowColor = Color(0x14222222);
  static const Color shadowColorDark = Color(0x40000000);

  // Dark Theme Palette
  static const Color darkBackground = Color(0xFF1F1B18);
  static const Color darkSurfaceCard = Color(0xFF2B2521);
  static const Color darkSurfaceAccent = Color(0xFF3A322C);
  static const Color darkTextPrimary = Color(0xFFF3E8D8);
  static const Color darkTextSecondary = Color(0xFFD2C4B0);

  // Health Data Indicator Colors
  static const Color weightColor = Color(0xFFF780AC);
  static const Color sleepColor = Color(0xFF3F5E0E);
  static const Color waterColor = Color(0xFF3F5E0E);
  static const Color acneColor = Color(0xFFEE5A40);
  static const Color stressColor = Color(0xFFF4A631);
  static const Color sugarColor = Color(0xFFA89830);
  static const Color stepsColor = Color(0xFF3F5E0E);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFF7B8CC), Color(0xFFF780AC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient healthCardGradient = LinearGradient(
    colors: [Color(0xFFF3E8D8), Color(0xFFF0F6EA)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient cycleGradient = LinearGradient(
    colors: [Color(0xFFF0F6EA), Color(0xFFFCE4EC)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient darkCardGradient = LinearGradient(
    colors: [Color(0xFF2B2521), Color(0xFF3A322C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// 8-point spacing scale used across SYNCO screens.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Standardized corner radii.
class AppRadii {
  static const double sm = 12;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
  static const double pill = 999;
}

/// Soft shadow presets for cards and interactive surfaces.
class AppShadows {
  static const List<BoxShadow> soft = [
    BoxShadow(
      color: AppColors.shadowColor,
      blurRadius: 14,
      offset: Offset(0, 5),
    ),
  ];

  static final List<BoxShadow> pinkTinted = [
    BoxShadow(
      color: AppColors.accentPink.withValues(alpha: 0.16),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}
