import 'package:flutter/material.dart';

/// Base settings shared by every game.
///
/// Uses the Prototype pattern via [clone] so a game can snapshot/reset
/// its settings from a canonical default instance.
class GameSettings {
  const GameSettings({
    this.timerEnabled = false,
    this.timerSeconds = 60,
  });

  final bool timerEnabled;
  final int timerSeconds;

  GameSettings copyWith({
    bool? timerEnabled,
    int? timerSeconds,
  }) {
    return GameSettings(
      timerEnabled: timerEnabled ?? this.timerEnabled,
      timerSeconds: timerSeconds ?? this.timerSeconds,
    );
  }

  /// Prototype clone.
  GameSettings clone() => copyWith();

  static const int minTimerSeconds = 10;
  static const int maxTimerSeconds = 300;
}

/// Standard slider/option helpers for game setup screens.
class GameSettingsWidgets {
  const GameSettingsWidgets._();

  static Widget sectionLabel(ThemeData theme, Color primary, String text, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: primary),
            const SizedBox(width: 8),
          ],
          Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  static Widget switchTile({
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isLight ? Colors.black.withOpacity(0.03) : Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primary.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitle != null)
                  Text(subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isLight ? Colors.black54 : Colors.white60,
                        fontSize: 12,
                      )),
              ],
            ),
          ),
          Switch.adaptive(value: value, activeColor: primary, onChanged: onChanged),
        ],
      ),
    );
  }

  static Widget sliderTile({
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required String label,
    required double value,
    required double min,
    required double max,
    int? divisions,
    String? displayValue,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(label,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                displayValue ?? value.round().toString(),
                style: TextStyle(color: primary, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: primary,
          label: displayValue ?? value.round().toString(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  /// Standardized segmented choice row.
  static Widget choiceRow<T>({
    required ThemeData theme,
    required bool isLight,
    required Color primary,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required ValueChanged<T> onChanged,
  }) {
    return Row(
      children: [
        for (int i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(values[i]),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                decoration: BoxDecoration(
                  gradient: values[i] == selected
                      ? LinearGradient(colors: [primary, primary.withOpacity(0.65)])
                      : null,
                  color: values[i] == selected
                      ? null
                      : (isLight ? Colors.black.withOpacity(0.05) : Colors.white10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: values[i] == selected ? Colors.transparent : primary.withOpacity(0.2),
                  ),
                ),
                child: Center(
                  child: Text(
                    label(values[i]),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: values[i] == selected
                          ? Colors.white
                          : (isLight ? Colors.black87 : Colors.white70),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Standard timer block (toggle + seconds slider) used inside setup screens.
class GameTimerSettings extends StatelessWidget {
  const GameTimerSettings({
    super.key,
    required this.theme,
    required this.isLight,
    required this.primary,
    required this.enabled,
    required this.seconds,
    required this.onEnabledChanged,
    required this.onSecondsChanged,
    required this.timerLabel,
    required this.timerHint,
    required this.secondsLabel,
  });

  final ThemeData theme;
  final bool isLight;
  final Color primary;
  final bool enabled;
  final int seconds;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<int> onSecondsChanged;
  final String timerLabel;
  final String timerHint;
  final String secondsLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GameSettingsWidgets.switchTile(
          theme: theme,
          isLight: isLight,
          primary: primary,
          title: timerLabel,
          subtitle: timerHint,
          value: enabled,
          onChanged: onEnabledChanged,
        ),
        if (enabled) ...[
          const SizedBox(height: 10),
          GameSettingsWidgets.sliderTile(
            theme: theme,
            isLight: isLight,
            primary: primary,
            label: secondsLabel,
            value: seconds.toDouble(),
            min: GameSettings.minTimerSeconds.toDouble(),
            max: GameSettings.maxTimerSeconds.toDouble(),
            divisions: 29,
            displayValue: '${seconds}s',
            onChanged: (v) => onSecondsChanged(v.round()),
          ),
        ],
      ],
    );
  }
}
