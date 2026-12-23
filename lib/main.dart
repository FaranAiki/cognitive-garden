import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';

import 'features/menu/presentation/menu_screen.dart';
import 'core/app_theme.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final settings = ref.watch(settingsProvider);

    return MaterialApp(
      title: 'Cognitive Garden Games', // TODO change to localized
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 320),
      themeAnimationCurve: Curves.easeOutCubic,
      theme: AppTheme.light(fontFamily: settings.fontFamily, fontSizeMultiplier: settings.fontSizeMultiplier),
      darkTheme: AppTheme.dark(fontFamily: settings.fontFamily, fontSizeMultiplier: settings.fontSizeMultiplier),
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
