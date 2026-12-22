import 'package:flutter/material.dart';

/// Shared UI helpers for consistent game screens.
///
/// All games should use these primitives for a uniform look:
/// - [background] for the page background
/// - [appBar] for the top bar (includes standardized settings action)
/// - [glass] for card containers
/// - [primaryButton] / [secondaryButton] for actions
/// - [setupShell] for the mandatory initial settings screen
/// - [gameOverShell] for the end screen
class GameScaffold {
  const GameScaffold._();

  static const double maxWidth = 720;
  static const double buttonHeight = 54;
  static const double buttonRadius = 16;
  static const double cardRadius = 20;

  static BoxDecoration background(bool isLight) => BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.4),
          radius: 1.4,
          colors: isLight
              ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)]
              : [const Color(0xFF0F172A), const Color(0xFF030712)],
        ),
      );

  /// Standard app bar used by every game.
  ///
  /// [onSettings] shows the settings icon at top-right when provided.
  /// [actions] are inserted before the settings icon.
  static AppBar appBar({
    String? title,
    Widget? titleWidget,
    VoidCallback? onSettings,
    String? settingsTooltip,
    List<Widget> actions = const [],
    PreferredSizeWidget? bottom,
  }) {
    return AppBar(
      title: titleWidget ?? Text(title ?? ''),
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      actions: [
        ...actions,
        if (onSettings != null)
          IconButton(
            tooltip: settingsTooltip ?? 'Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: onSettings,
          ),
        const SizedBox(width: 4),
      ],
      bottom: bottom,
    );
  }

  /// Small score/status chip for the app bar actions area.
  static Widget scoreAction({
    required BuildContext context,
    required Color primary,
    required String text,
  }) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: primary.withOpacity(0.25)),
          ),
          child: Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(
              color: primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  static Widget glass({
    required bool isLight,
    required Color primary,
    required Widget child,
    EdgeInsets? padding,
    double radius = cardRadius,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.92) : const Color(0xFF1E293B).withOpacity(0.62),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [
          BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: child,
    );
  }

  static Widget primaryButton({
    required String label,
    required VoidCallback onPressed,
    required Color primary,
    IconData? icon,
    double height = buttonHeight,
  }) {
    final style = ElevatedButton.styleFrom(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: Size(double.infinity, height),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(buttonRadius)),
      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
    );
    final child = Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16));
    if (icon != null) {
      return SizedBox(
        width: double.infinity,
        height: height,
        child: ElevatedButton.icon(onPressed: onPressed, icon: Icon(icon), label: child, style: style),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(onPressed: onPressed, style: style, child: child),
    );
  }

  static Widget secondaryButton({
    required String label,
    required VoidCallback onPressed,
    required bool isLight,
    IconData? icon,
    double height = buttonHeight,
  }) {
    final fg = isLight ? Colors.black54 : Colors.white70;
    final side = BorderSide(color: isLight ? Colors.black26 : Colors.white24);
    final style = OutlinedButton.styleFrom(
      foregroundColor: fg,
      side: side,
      minimumSize: Size(double.infinity, height),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(buttonRadius)),
      textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
    );
    final child = Text(label);
    if (icon != null) {
      return SizedBox(
        width: double.infinity,
        height: height,
        child: OutlinedButton.icon(onPressed: onPressed, icon: Icon(icon), label: child, style: style),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(onPressed: onPressed, style: style, child: child),
    );
  }


  /// Full setup screen (scaffold + appBar + background + setupShell).
  /// Use this as the first screen of every game so settings are always shown before play.
  static Widget setupScaffold({
    required BuildContext context,
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required String title,
    required String description,
    required IconData icon,
    required List<Color> titleGradient,
    required String startLabel,
    required VoidCallback onStart,
    List<Widget> settings = const [],
    List<Widget> extra = const [],
    String? howToTitle,
    String? howToBody,
    double maxWidth = 560,
    String? settingsTooltip,
  }) {
    final l10nTitle = title;
    return Scaffold(
      appBar: appBar(title: l10nTitle, settingsTooltip: settingsTooltip),
      body: Container(
        decoration: background(isLight),
        child: SafeArea(
          child: constrained(
            maxWidth: maxWidth,
            child: setupShell(
              theme: theme,
              isLight: isLight,
              primary: primary,
              title: title,
              description: description,
              icon: icon,
              titleGradient: titleGradient,
              startLabel: startLabel,
              onStart: onStart,
              settings: settings,
              extra: extra,
              howToTitle: howToTitle,
              howToBody: howToBody,
            ),
          ),
        ),
      ),
    );
  }

  /// Simple gate state helper: build this when game hasn't started yet.
  /// Keeps per-game code small while enforcing "settings first".
  static Widget setupGate({
    required BuildContext context,
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required String title,
    required String description,
    required IconData icon,
    required List<Color> titleGradient,
    required String startLabel,
    required VoidCallback onStart,
    List<Widget> settings = const [],
    List<Widget> extra = const [],
    String? howToTitle,
    String? howToBody,
    double maxWidth = 560,
  }) {
    return setupScaffold(
      context: context,
      theme: theme,
      isLight: isLight,
      primary: primary,
      title: title,
      description: description,
      icon: icon,
      titleGradient: titleGradient,
      startLabel: startLabel,
      onStart: onStart,
      settings: settings,
      extra: extra,
      howToTitle: howToTitle,
      howToBody: howToBody,
      maxWidth: maxWidth,
    );
  }
  /// Standard setup/settings screen shown at the start of every game.
  static Widget setupShell({
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required String title,
    required String description,
    required IconData icon,
    required List<Color> titleGradient,
    required String startLabel,
    required VoidCallback onStart,
    required List<Widget> settings,
    List<Widget> extra = const [],
    String? howToTitle,
    String? howToBody,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          ShaderMask(
            shaderCallback: (b) => LinearGradient(colors: titleGradient).createShader(b),
            child: Text(
              title,
              style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          glass(
            isLight: isLight,
            primary: primary,
            child: settings.isEmpty
                ? Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isLight ? Colors.black87 : Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  )
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: settings),
          ),
          if (howToTitle != null && howToBody != null) ...[
            const SizedBox(height: 16),
            glass(
              isLight: isLight,
              primary: primary,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.lightbulb_outline, color: primary, size: 18),
                    const SizedBox(width: 8),
                    Text(howToTitle,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
                  ]),
                  const SizedBox(height: 10),
                  Text(howToBody,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: isLight ? Colors.black87 : Colors.white70, height: 1.5)),
                ],
              ),
            ),
          ],
          if (extra.isNotEmpty) ...[const SizedBox(height: 16), ...extra],
          const SizedBox(height: 24),
          primaryButton(label: startLabel, onPressed: onStart, primary: primary, icon: icon),
        ],
      ),
    );
  }

  static Widget gameOverShell({
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required IconData icon,
    required String gameOverLabel,
    required String scoreLabel,
    required String tryAgainLabel,
    required String backLabel,
    required VoidCallback onTryAgain,
    required VoidCallback onBack,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(icon, color: primary, size: 64),
          ),
          const SizedBox(height: 24),
          Text(gameOverLabel, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(scoreLabel, style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 32),
          primaryButton(label: tryAgainLabel, onPressed: onTryAgain, primary: primary, icon: Icons.refresh),
          const SizedBox(height: 12),
          TextButton(onPressed: onBack, child: Text(backLabel)),
        ],
      ),
    );
  }

  /// Constrains content to a readable max width.
  static Widget constrained({required Widget child, double maxWidth = GameScaffold.maxWidth}) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
