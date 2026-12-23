import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_answer_widgets.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class DigitSpanScreen extends StatefulWidget {
  const DigitSpanScreen({super.key});

  @override
  State<DigitSpanScreen> createState() => _DigitSpanScreenState();
}

enum _Phase { setup, showing, input, feedback, gameOver }

class _DigitSpanScreenState extends State<DigitSpanScreen> {
  _Phase phase = _Phase.setup;
  bool backward = false;
  int length = 3;
  int score = 0;
  int lives = 3;
  int round = 0;
  List<int> sequence = [];
  int showIndex = -1;
  String input = '';
  String feedback = '';
  bool lastCorrect = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      length = 3;
      score = 0;
      lives = 3;
      round = 0;
      phase = _Phase.showing;
    });
    _nextRound();
  }

  void _nextRound() {
    final rng = Random();
    sequence = List.generate(length, (_) => rng.nextInt(10));
    // Avoid leading 0 looking odd? keep as is.
    setState(() {
      round++;
      input = '';
      feedback = '';
      showIndex = -1;
      phase = _Phase.showing;
    });
    _timer?.cancel();
    int i = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 900), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (i < sequence.length) {
        setState(() => showIndex = i);
        i++;
      } else {
        t.cancel();
        setState(() {
          showIndex = -1;
          phase = _Phase.input;
        });
      }
    });
  }

  void _submit() {
    if (phase != _Phase.input) return;
    final expected = backward ? sequence.reversed.join() : sequence.join();
    final ok = input == expected;
    setState(() {
      lastCorrect = ok;
      if (ok) {
        score += length * 10;
        length++;
      } else {
        lives--;
      }
      feedback = ok ? '' : expected;
      phase = _Phase.feedback;
    });
    Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('digit_span', score);
        setState(() => phase = _Phase.gameOver);
      } else {
        _nextRound();
      }
    });
  }

  void _onNumpadKey(String k) {
    if (phase != _Phase.input) return;
    setState(() {
      if (k == '⌫' || k == 'del') {
        if (input.isNotEmpty) input = input.substring(0, input.length - 1);
      } else if (k == 'ok') {
        _submit();
      } else {
        if (input.length < sequence.length) input += k;
      }
    });
  }

  BoxDecoration _bg(bool isLight) => BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.4),
          radius: 1.4,
          colors: isLight
              ? [AppColors.scaffoldLight, const Color(0xFFDDEFE5)]
              : [AppColors.surfaceDark, AppColors.scaffoldDark],
        ),
      );

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.9) : AppColors.cardDark.withOpacity(0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.digitSpan),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (phase != _Phase.setup)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(l10n.scoreLabel(score),
                    style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              ),
            ),
        ],
      ),
      body: Container(
        decoration: _bg(isLight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: phase == _Phase.setup
                ? _buildSetup(l10n, theme, isLight, primary)
                : phase == _Phase.gameOver
                    ? _buildGameOver(l10n, theme, isLight, primary)
                    : _buildPlay(l10n, theme, isLight, primary),
          ),
        ),
      ),
    );
  }

  Widget _buildSetup(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return GameScaffold.setupShell(
      theme: theme,
      isLight: isLight,
      primary: primary,
      title: l10n.digitSpan,
      description: l10n.digitSpanDesc,
      icon: Icons.pin,
      titleGradient: const [Color(0xFF7ED9A6), Color(0xFF8FCFA8)],
      startLabel: l10n.startGame,
      onStart: _start,
      settings: [
        GameSettingsWidgets.sectionLabel(theme, primary, l10n.digitSpanMode, icon: Icons.swap_horiz),
        const SizedBox(height: 8),
        GameSettingsWidgets.choiceRow<bool>(
          theme: theme, isLight: isLight, primary: primary,
          values: const [false, true],
          selected: backward,
          label: (v) => v ? l10n.digitSpanBackward : l10n.digitSpanForward,
          onChanged: (v) => setState(() => backward = v),
        ),
      ],
    );
  }

  Widget _modeChip(String label, bool selected, Color primary, bool isLight, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            gradient: selected ? LinearGradient(colors: [primary, primary.withOpacity(0.6)]) : null,
            color: selected ? null : (isLight ? Colors.black.withOpacity(0.05) : Colors.white10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? primary : Colors.transparent, width: 1.5),
          ),
          child: Center(
            child: Text(label,
                style: TextStyle(fontWeight: FontWeight.bold, color: selected ? Colors.white : (isLight ? Colors.black87 : Colors.white70))),
          ),
        ),
      ),
    );
  }

  Widget _buildPlay(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final showing = phase == _Phase.showing;
    final inputPhase = phase == _Phase.input;
    final feedbackPhase = phase == _Phase.feedback;
    final display = showing && showIndex >= 0 ? sequence[showIndex].toString() : (showing ? '•' : (input.isEmpty ? '_' : input));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                child: Text(l10n.digitSpanSequence(length),
                    style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _glass(
            isLight: isLight,
            primary: primary,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            child: Column(
              children: [
                Text(
                  showing
                      ? l10n.wordMemoryMemorizeHint
                      : (feedbackPhase
                          ? (lastCorrect ? l10n.correct : l10n.wrong)
                          : (backward ? l10n.digitSpanEnterReverse : l10n.digitSpanEnterDigits)),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: feedbackPhase ? (lastCorrect ? Colors.greenAccent : Colors.redAccent) : (isLight ? Colors.black87 : Colors.white),
                  ),
                ),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    display,
                    key: ValueKey('$showIndex-$input-$showing-$feedbackPhase'),
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: primary,
                      letterSpacing: showing ? 0 : 6,
                      fontSize: showing ? 72 : 42,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (showing)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    children: List.generate(sequence.length, (i) {
                      final active = i == showIndex;
                      final done = showIndex > i;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active ? primary : (done ? primary.withOpacity(0.5) : (isLight ? Colors.black12 : Colors.white24)),
                        ),
                      );
                    }),
                  ),
                if (feedbackPhase && !lastCorrect)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(l10n.digitSpanCorrectWas(feedback),
                        style: theme.textTheme.bodyMedium?.copyWith(color: Colors.amber, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (inputPhase || feedbackPhase)
            GameNumpad(
              onKeyTap: _onNumpadKey,
              onSubmit: _submit,
              submitLabel: l10n.submit,
              isLight: isLight,
              primary: primary,
              enabled: inputPhase,
            ),
        ],
      ),
    );
  }

  Widget _buildGameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(Icons.pin_outlined, color: primary, size: 64),
          ),
          const SizedBox(height: 24),
          Text(l10n.gameOver, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(l10n.finalScorePoints(score),
              style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(l10n.digitSpanSequence(max(3, length - (lastCorrect ? 0 : 0))),
              style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: () => setState(() => phase = _Phase.setup),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.tryAgain, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.backToMenu)),
        ],
      ),
    );
  }
}
