import 'package:flutter/material.dart';

/// Shared UI helpers for consistent game screens.
class GameScaffold {
  const GameScaffold._();

  static BoxDecoration background(bool isLight) => BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.4),
          radius: 1.4,
          colors: isLight
              ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)]
              : [const Color(0xFF0F172A), const Color(0xFF030712)],
        ),
      );

  static Widget glass({
    required bool isLight,
    required Color primary,
    required Widget child,
    EdgeInsets? padding,
    double radius = 20,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [
          BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: child,
    );
  }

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
          glass(isLight: isLight, primary: primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: settings)),
          if (extra.isNotEmpty) ...[const SizedBox(height: 20), ...extra],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: onStart,
              icon: Icon(icon),
              label: Text(startLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
          ),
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
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: onTryAgain,
              icon: const Icon(Icons.refresh),
              label: Text(tryAgainLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: onBack, child: Text(backLabel)),
        ],
      ),
    );
  }
}
