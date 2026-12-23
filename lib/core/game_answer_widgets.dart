import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'package:flutter/services.dart';

/// A single selectable answer option.
class ChoiceOption<T> {
  const ChoiceOption({
    required this.value,
    required this.label,
    this.sublabel,
    this.icon,
    this.color,
    this.semanticLabel,
  });

  final T value;
  final String label;
  final String? sublabel;
  final IconData? icon;

  /// Optional fixed color for the option (e.g. Stroop color choices).
  final Color? color;

  /// Accessibility/tooltip label. Falls back to [label].
  final String? semanticLabel;
}

/// Feedback state for a choice option.
enum ChoiceVisualState { idle, selected, correct, wrong, revealedCorrect, disabled }

/// Shared multiple-choice answer grid/list used by quiz-style games.
///
/// Games provide options + state; this widget handles consistent styling,
/// selection, and correct/wrong feedback.
class GameChoiceGrid<T> extends StatelessWidget {
  const GameChoiceGrid({
    super.key,
    required this.options,
    required this.onSelected,
    this.selectedValue,
    this.correctValue,
    this.showFeedback = false,
    this.columns = 2,
    this.childAspectRatio = 2.4,
    this.spacing = 12,
    this.runSpacing = 12,
    this.isLight = true,
    this.primary,
    this.disabled = false,
    this.shrinkWrap = true,
    this.physics = const NeverScrollableScrollPhysics(),
    this.itemBuilder,
  });

  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onSelected;
  final T? selectedValue;
  final T? correctValue;
  final bool showFeedback;
  final int columns;
  final double childAspectRatio;
  final double spacing;
  final double runSpacing;
  final bool isLight;
  final Color? primary;
  final bool disabled;

  /// When false, the grid expands (use inside Expanded/Flexible).
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  /// Optional custom tile builder for special cases.
  final Widget Function(BuildContext context, ChoiceOption<T> option, ChoiceVisualState state)? itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = primary ?? theme.colorScheme.primary;
    return GridView.builder(
      shrinkWrap: shrinkWrap,
      physics: physics,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: spacing,
        mainAxisSpacing: runSpacing,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: options.length,
      itemBuilder: (context, index) {
        final option = options[index];
        final state = _stateFor(option);
        if (itemBuilder != null) {
          return GestureDetector(
            onTap: _canTap(state) ? () => onSelected(option.value) : null,
            child: itemBuilder!(context, option, state),
          );
        }
        return _DefaultChoiceTile<T>(
          option: option,
          state: state,
          isLight: isLight,
          primary: accent,
          onTap: _canTap(state) ? () => onSelected(option.value) : null,
        );
      },
    );
  }

  ChoiceVisualState _stateFor(ChoiceOption<T> option) {
    final isSelected = selectedValue != null && option.value == selectedValue;
    final isCorrect = correctValue != null && option.value == correctValue;
    if (showFeedback) {
      if (isCorrect) return ChoiceVisualState.correct;
      if (isSelected && !isCorrect) return ChoiceVisualState.wrong;
      if (isCorrect) return ChoiceVisualState.revealedCorrect;
      return ChoiceVisualState.disabled;
    }
    if (disabled) return ChoiceVisualState.disabled;
    if (isSelected) return ChoiceVisualState.selected;
    return ChoiceVisualState.idle;
  }

  bool _canTap(ChoiceVisualState state) {
    return !disabled && !showFeedback && state != ChoiceVisualState.disabled;
  }
}

class _DefaultChoiceTile<T> extends StatelessWidget {
  const _DefaultChoiceTile({
    required this.option,
    required this.state,
    required this.isLight,
    required this.primary,
    required this.onTap,
  });

  final ChoiceOption<T> option;
  final ChoiceVisualState state;
  final bool isLight;
  final Color primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = _style();
    final hasFixedColor = option.color != null;
    final bg = hasFixedColor ? option.color! : style.background;
    final border = hasFixedColor
        ? (state == ChoiceVisualState.correct
            ? Colors.greenAccent
            : state == ChoiceVisualState.wrong
                ? Colors.redAccent
                : Colors.white.withOpacity(0.35))
        : style.border;
    final fg = hasFixedColor
        ? (option.color!.computeLuminance() > 0.5 ? Colors.black : Colors.white)
        : style.foreground;

    return Semantics(
      button: true,
      label: option.semanticLabel ?? option.label,
      selected: state == ChoiceVisualState.selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border, width: hasFixedColor ? 2 : 1.5),
              boxShadow: style.glow || hasFixedColor
                  ? [BoxShadow(color: border.withOpacity(0.28), blurRadius: 10, offset: const Offset(0, 3))]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (option.icon != null) ...[
                  Icon(option.icon, color: fg, size: 20),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        option.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                      if (option.sublabel != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          option.sublabel!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: fg.withOpacity(0.75)),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!hasFixedColor && state == ChoiceVisualState.correct) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.check_circle, color: Colors.greenAccent, size: 18),
                ] else if (!hasFixedColor && state == ChoiceVisualState.wrong) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.cancel, color: Colors.redAccent, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  _ChoiceStyle _style() {
    final baseBg = isLight ? Colors.white.withOpacity(0.9) : Colors.white.withOpacity(0.06);
    final baseBorder = primary.withOpacity(0.25);
    final baseFg = isLight ? Colors.black87 : Colors.white;

    switch (state) {
      case ChoiceVisualState.idle:
        return _ChoiceStyle(background: baseBg, border: baseBorder, foreground: baseFg);
      case ChoiceVisualState.selected:
        return _ChoiceStyle(background: primary.withOpacity(0.18), border: primary, foreground: baseFg, glow: true);
      case ChoiceVisualState.correct:
        return _ChoiceStyle(
          background: Colors.greenAccent.withOpacity(isLight ? 0.18 : 0.16),
          border: Colors.greenAccent,
          foreground: isLight ? const Color(0xFF166534) : Colors.greenAccent,
          glow: true,
        );
      case ChoiceVisualState.wrong:
        return _ChoiceStyle(
          background: Colors.redAccent.withOpacity(isLight ? 0.14 : 0.16),
          border: Colors.redAccent,
          foreground: isLight ? const Color(0xFF991B1B) : Colors.redAccent,
        );
      case ChoiceVisualState.revealedCorrect:
        return _ChoiceStyle(
          background: Colors.greenAccent.withOpacity(0.10),
          border: Colors.greenAccent.withOpacity(0.8),
          foreground: isLight ? const Color(0xFF166534) : Colors.greenAccent,
        );
      case ChoiceVisualState.disabled:
        return _ChoiceStyle(
          background: isLight ? Colors.black.withOpacity(0.03) : Colors.white.withOpacity(0.03),
          border: (isLight ? Colors.black : Colors.white).withOpacity(0.10),
          foreground: (isLight ? Colors.black : Colors.white).withOpacity(0.45),
        );
    }
  }
}

class _ChoiceStyle {
  const _ChoiceStyle({required this.background, required this.border, required this.foreground, this.glow = false});
  final Color background;
  final Color border;
  final Color foreground;
  final bool glow;
}

/// A compact row of choice buttons (useful for binary/small option sets).
class GameChoiceRow<T> extends StatelessWidget {
  const GameChoiceRow({
    super.key,
    required this.options,
    required this.onSelected,
    this.selectedValue,
    this.correctValue,
    this.showFeedback = false,
    this.isLight = true,
    this.primary,
    this.disabled = false,
    this.height = 56,
  });

  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onSelected;
  final T? selectedValue;
  final T? correctValue;
  final bool showFeedback;
  final bool isLight;
  final Color? primary;
  final bool disabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = primary ?? theme.colorScheme.primary;
    return Row(
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: height,
              child: _buildButton(context, options[i], accent),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildButton(BuildContext context, ChoiceOption<T> option, Color accent) {
    final isSelected = selectedValue != null && option.value == selectedValue;
    final isCorrect = correctValue != null && option.value == correctValue;
    final showAsCorrect = showFeedback && isCorrect;
    final showAsWrong = showFeedback && isSelected && !isCorrect;
    final bg = showAsCorrect
        ? Colors.green.withOpacity(0.18)
        : showAsWrong
            ? Colors.red.withOpacity(0.18)
            : (option.color ?? (isLight ? Colors.white : AppColors.cardDark));
    final border = showAsCorrect
        ? Colors.greenAccent
        : showAsWrong
            ? Colors.redAccent
            : (option.color ?? accent).withOpacity(option.color != null ? 0.0 : 0.35);
    final fg = option.color != null
        ? (option.color!.computeLuminance() > 0.5 ? Colors.black : Colors.white)
        : (showAsCorrect
            ? (isLight ? const Color(0xFF166534) : Colors.greenAccent)
            : showAsWrong
                ? (isLight ? const Color(0xFF991B1B) : Colors.redAccent)
                : (isLight ? Colors.black87 : Colors.white));

    final canTap = !disabled && !showFeedback;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: canTap ? () => onSelected(option.value) : null,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1.5),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (option.icon != null) ...[
                Icon(option.icon, color: fg, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared short-answer input (text/number) with a submit button.
class GameShortAnswer extends StatelessWidget {
  const GameShortAnswer({
    super.key,
    required this.controller,
    required this.onSubmit,
    this.submitLabel = '',
    this.hintText,
    this.enabled = true,
    this.isLight = true,
    this.primary,
    this.keyboardType = TextInputType.text,
    this.autofocus = true,
    this.textAlign = TextAlign.center,
    this.style,
    this.onChanged,
    this.suffix,
    this.inputFormatters,
    this.focusNode,
    this.showSubmitButton = true,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final String submitLabel;
  final String? hintText;
  final bool enabled;
  final bool isLight;
  final Color? primary;
  final TextInputType keyboardType;
  final bool autofocus;
  final TextAlign textAlign;
  final TextStyle? style;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;
  final bool showSubmitButton;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = primary ?? theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          autofocus: autofocus,
          keyboardType: keyboardType,
          textAlign: textAlign,
          style: style ?? theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            hintText: hintText,
            suffixIcon: suffix,
            filled: true,
            fillColor: isLight ? Colors.white : AppColors.cardDark.withOpacity(0.6),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent.withOpacity(0.3))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent.withOpacity(0.3))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent, width: 2)),
            disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accent.withOpacity(0.15))),
          ),
          onChanged: onChanged,
          onSubmitted: (_) {
            if (enabled) onSubmit();
          },
        ),
        if (showSubmitButton) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: enabled ? onSubmit : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: accent.withOpacity(0.35),
                disabledForegroundColor: Colors.white70,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(submitLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ],
    );
  }
}

/// Shared numeric numpad for games that need digit input without the system keyboard.
///
/// Keys are: 1-9, [minus?]/empty, 0, backspace. A submit button is shown below.
class GameNumpad extends StatelessWidget {
  const GameNumpad({
    super.key,
    required this.onKeyTap,
    required this.onSubmit,
    required this.submitLabel,
    this.isLight = true,
    this.primary,
    this.enabled = true,
    this.showMinus = false,
    this.showDecimal = false,
    this.submitColor,
  });

  final ValueChanged<String> onKeyTap;
  final VoidCallback onSubmit;
  final String submitLabel;
  final bool isLight;
  final Color? primary;
  final bool enabled;
  final bool showMinus;
  final bool showDecimal;
  final Color? submitColor;

  @override
  Widget build(BuildContext context) {
    final accent = primary ?? Theme.of(context).colorScheme.primary;
    final bottomLeft = showMinus ? '-' : (showDecimal ? '.' : '');
    final keys = <List<String>>[
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [bottomLeft, '0', '⌫'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in keys)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  SizedBox(
                    width: 72,
                    height: 56,
                    child: _NumpadKey(
                      label: row[i],
                      isLight: isLight,
                      primary: accent,
                      enabled: enabled && row[i].isNotEmpty,
                      onTap: () => onKeyTap(row[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 4),
        SizedBox(
          width: 236,
          height: 52,
          child: ElevatedButton(
            onPressed: enabled ? onSubmit : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: submitColor ?? Colors.green,
              foregroundColor: Colors.white,
              disabledBackgroundColor: (submitColor ?? Colors.green).withOpacity(0.35),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(submitLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
      ],
    );
  }
}

class _NumpadKey extends StatelessWidget {
  const _NumpadKey({
    required this.label,
    required this.isLight,
    required this.primary,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool isLight;
  final Color primary;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) {
      return const SizedBox.shrink();
    }
    final isBackspace = label == '⌫';
    final bg = isLight ? Colors.white : AppColors.cardDark.withOpacity(0.7);
    final fg = isBackspace ? Colors.redAccent : (isLight ? Colors.black87 : Colors.white);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: enabled ? bg : bg.withOpacity(0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary.withOpacity(enabled ? 0.25 : 0.1)),
          ),
          alignment: Alignment.center,
          child: isBackspace
              ? Icon(Icons.backspace_outlined, color: enabled ? fg : fg.withOpacity(0.4), size: 22)
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: enabled ? fg : fg.withOpacity(0.4),
                  ),
                ),
        ),
      ),
    );
  }
}
