import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:window_manager/window_manager.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';

import 'features/menu/presentation/menu_screen.dart';
import 'core/locale_provider.dart';
import 'core/settings_provider.dart';
import 'core/high_score_service.dart';
import 'core/soundfont_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fire-and-forget: scores are only needed when the scoreboard opens.
  // ignore: discarded_futures
  HighScoreService.instance.init();
  // Prewarm low-latency SFX players so button sounds are instant.
  // Fire-and-forget: must not block app startup.
  // ignore: discarded_futures
  SoundFontService.instance.prewarmSfx();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    const Size windowSize = Size(450, 850);
    WindowOptions windowOptions = const WindowOptions(
      size: windowSize,
      minimumSize: Size(400, 700),
      maximumSize: Size(600, 1000),
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.normal,
      title: 'Cognitive Garden Games', // TODO change this into localized
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.setSize(windowSize);
      await windowManager.setAspectRatio(450 / 850);
      await windowManager.show();
      await windowManager.focus();
    });
  }

  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  TextTheme _getTextTheme(String fontFamily, TextTheme baseTheme) {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final settings = ref.watch(settingsProvider);

    final isLight = settings.themeMode == ThemeMode.light;

    final baseTextTheme = ThemeData(brightness: isLight ? Brightness.light : Brightness.dark).textTheme;
    final baseSizeTheme = _getTextTheme(settings.fontFamily, baseTextTheme);
    final m = settings.fontSizeMultiplier;
    final customTextTheme = baseSizeTheme.copyWith(
      displayLarge: (baseSizeTheme.displayLarge ?? baseTextTheme.displayLarge)?.copyWith(fontSize: 48 * m, fontWeight: FontWeight.w900),
      displayMedium: (baseSizeTheme.displayMedium ?? baseTextTheme.displayMedium)?.copyWith(fontSize: 38 * m, fontWeight: FontWeight.w800),
      displaySmall: (baseSizeTheme.displaySmall ?? baseTextTheme.displaySmall)?.copyWith(fontSize: 32 * m, fontWeight: FontWeight.w800),
      headlineLarge: (baseSizeTheme.headlineLarge ?? baseTextTheme.headlineLarge)?.copyWith(fontSize: 28 * m, fontWeight: FontWeight.bold),
      headlineMedium: (baseSizeTheme.headlineMedium ?? baseTextTheme.headlineMedium)?.copyWith(fontSize: 24 * m, fontWeight: FontWeight.bold),
      titleLarge: (baseSizeTheme.titleLarge ?? baseTextTheme.titleLarge)?.copyWith(fontSize: 22 * m, fontWeight: FontWeight.bold),
      bodyLarge: (baseSizeTheme.bodyLarge ?? baseTextTheme.bodyLarge)?.copyWith(fontSize: 18 * m),
      bodyMedium: (baseSizeTheme.bodyMedium ?? baseTextTheme.bodyMedium)?.copyWith(fontSize: 16 * m),
    ).apply(
      bodyColor: isLight ? const Color(0xFF0F172A) : Colors.white,
      displayColor: isLight ? const Color(0xFF0F172A) : Colors.white,
    );

    final pageTransitions = PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    );

    return MaterialApp(
      title: 'Cognitive Garden Games', // TODO change to localized
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 320),
      themeAnimationCurve: Curves.easeOutCubic,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0284C7),
          primary: const Color(0xFF0284C7),
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        textTheme: customTextTheme,
        pageTransitionsTheme: pageTransitions,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF030712),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF38BDF8),
          primary: const Color(0xFF38BDF8),
          surface: const Color(0xFF0F172A),
          brightness: Brightness.dark,
        ),
        textTheme: customTextTheme,
        pageTransitionsTheme: pageTransitions,
      ),
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const MenuScreen(),
    );
  }
}
