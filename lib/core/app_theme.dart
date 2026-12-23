import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central place to tweak the app's look ("Cognitive Garden" theme).
class AppColors {
  const AppColors._();

  // Brand / seed
  static const Color seedLight = Color(0xFF2E7D5B); // garden green
  static const Color seedDark = Color(0xFF7ED9A6);
  static const Color primaryLight = Color(0xFF2E7D5B);
  static const Color primaryDark = Color(0xFF7ED9A6);

  // Background gradient
  static const List<Color> backgroundLight = [Color(0xFFF4FAF6), Color(0xFFDDEFE5)];
  static const List<Color> backgroundDark = [Color(0xFF0B1712), Color(0xFF050B09)];

  // Surfaces / text
  static const Color scaffoldLight = Color(0xFFF4FAF6);
  static const Color scaffoldDark = Color(0xFF0B1712);
  static const Color surfaceLight = Colors.white;
  static const Color surfaceDark = Color(0xFF14241D);
  static const Color cardDark = Color(0xFF1A2E25);
  static const Color textLight = Color(0xFF13261D);

  // Accent used for menu highlights (title gradient, chips, icons)
  static const Color accentLight = Color(0xFF2E7D5B);
  static const Color accentDark = Color(0xFF7ED9A6);
  static const Color accentSecondary = Color(0xFFA7DDB8);

  static List<Color> background(bool isLight) => isLight ? backgroundLight : backgroundDark;
  static Color primary(bool isLight) => isLight ? primaryLight : primaryDark;
  static Color accent(bool isLight) => isLight ? accentLight : accentDark;
  static Color onSurface(bool isLight) => isLight ? textLight : Colors.white;
  static Color card(bool isLight) => isLight ? Colors.white.withOpacity(0.92) : cardDark.withOpacity(0.62);
  static Color cardSolid(bool isLight) => isLight ? Colors.white.withOpacity(0.9) : cardDark.withOpacity(0.6);
}

class AppTheme {
  const AppTheme._();

  static final PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
    },
  );

  static TextTheme _getTextTheme(String fontFamily, TextTheme baseTheme) {
    switch (fontFamily) {
      case 'Roboto':
        return GoogleFonts.robotoTextTheme(baseTheme);
      case 'Poppins':
        return GoogleFonts.poppinsTextTheme(baseTheme);
      case 'Orbitron':
        return GoogleFonts.orbitronTextTheme(baseTheme);
      case 'Lato':
        return GoogleFonts.latoTextTheme(baseTheme);
      default:
        return GoogleFonts.interTextTheme(baseTheme);
    }
  }

  static TextTheme textTheme({required bool isLight, required String fontFamily, required double fontSizeMultiplier}) {
    final baseTextTheme = ThemeData(brightness: isLight ? Brightness.light : Brightness.dark).textTheme;
    final baseSizeTheme = _getTextTheme(fontFamily, baseTextTheme);
    final m = fontSizeMultiplier;
    return baseSizeTheme.copyWith(
      displayLarge: (baseSizeTheme.displayLarge ?? baseTextTheme.displayLarge)?.copyWith(fontSize: 48 * m, fontWeight: FontWeight.w900),
      displayMedium: (baseSizeTheme.displayMedium ?? baseTextTheme.displayMedium)?.copyWith(fontSize: 38 * m, fontWeight: FontWeight.w800),
      displaySmall: (baseSizeTheme.displaySmall ?? baseTextTheme.displaySmall)?.copyWith(fontSize: 32 * m, fontWeight: FontWeight.w800),
      headlineLarge: (baseSizeTheme.headlineLarge ?? baseTextTheme.headlineLarge)?.copyWith(fontSize: 28 * m, fontWeight: FontWeight.bold),
      headlineMedium: (baseSizeTheme.headlineMedium ?? baseTextTheme.headlineMedium)?.copyWith(fontSize: 24 * m, fontWeight: FontWeight.bold),
      titleLarge: (baseSizeTheme.titleLarge ?? baseTextTheme.titleLarge)?.copyWith(fontSize: 22 * m, fontWeight: FontWeight.bold),
      bodyLarge: (baseSizeTheme.bodyLarge ?? baseTextTheme.bodyLarge)?.copyWith(fontSize: 18 * m),
      bodyMedium: (baseSizeTheme.bodyMedium ?? baseTextTheme.bodyMedium)?.copyWith(fontSize: 16 * m),
    ).apply(
      bodyColor: AppColors.onSurface(isLight),
      displayColor: AppColors.onSurface(isLight),
    );
  }

  static const AppBarTheme _appBarTheme = AppBarTheme(
    backgroundColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    surfaceTintColor: Colors.transparent,
  );

  static ThemeData light({required String fontFamily, required double fontSizeMultiplier}) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.scaffoldLight,
      appBarTheme: _appBarTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.seedLight,
        primary: AppColors.primaryLight,
        surface: AppColors.surfaceLight,
        brightness: Brightness.light,
      ),
      textTheme: textTheme(isLight: true, fontFamily: fontFamily, fontSizeMultiplier: fontSizeMultiplier),
      pageTransitionsTheme: _pageTransitions,
    );
  }

  static ThemeData dark({required String fontFamily, required double fontSizeMultiplier}) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.scaffoldDark,
      appBarTheme: _appBarTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.seedDark,
        primary: AppColors.primaryDark,
        surface: AppColors.surfaceDark,
        brightness: Brightness.dark,
      ),
      textTheme: textTheme(isLight: false, fontFamily: fontFamily, fontSizeMultiplier: fontSizeMultiplier),
      pageTransitionsTheme: _pageTransitions,
    );
  }
}
