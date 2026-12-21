import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class FlashAnzanScreen extends StatefulWidget {
  const FlashAnzanScreen({super.key});

  @override
  State<FlashAnzanScreen> createState() => _FlashAnzanScreenState();
}

enum _Phase { setup, showing, input, feedback, gameOver }

class _FlashAnzanSettings extends GameSettings {
  const _FlashAnzanSettings({
    super.timerEnabled = false,
    super.timerSeconds = 60,
    this.count = 5,
    this.speedMs = 700,
  });
  final int count;
  final int speedMs;
  static const _FlashAnzanSettings defaults = _FlashAnzanSettings();
  @override
  _FlashAnzanSettings copyWith({bool? timerEnabled, int? timerSeconds, int? count, int? speedMs}) {
    return _FlashAnzanSettings(
      timerEnabled: timerEnabled ?? this.timerEnabled,
      timerSeconds: timerSeconds ?? this.timerSeconds,
      count: count ?? this.count,
      speedMs: speedMs ?? this.speedMs,
    );
  }
  @override
  _FlashAnzanSettings clone() => copyWith();
}

class _FlashAnzanScreenState extends State<FlashAnzanScreen> {
  _Phase phase = _Phase.setup;
  _FlashAnzanSettings _settings = _FlashAnzanSettings.defaults.clone();
  _FlashAnzanSettings _draft = _FlashAnzanSettings.defaults.clone();
  int get count => _settings.count;
  int get speedMs => _settings.speedMs;
  int level = 1;
  int score = 0;
  int lives = 3;
  List<int> numbers = [];
  int showIndex = -1;
  String input = '';
  int correctSum = 0;
  bool lastCorrect = false;
  Timer? _timer;
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _openSettings() {
    _timer?.cancel();
    setState(() {
      _draft = _settings.clone();
      phase = _Phase.setup;
    });
  }

  void _start() {
    setState(() {
      _settings = _draft.clone();
      level = 1;
      score = 0;
      lives = 3;
      phase = _Phase.showing;
    });
    _nextRound();
  }

  void _nextRound() {
    final rng = Random();
    final digits = min(1 + (level ~/ 2), 3); // 1..3 digits
    final minV = digits == 1 ? 1 : pow(10, digits - 1).toInt();
    final maxV = pow(10, digits).toInt() - 1;
    final n = min(count + (level - 1) ~/ 2, 12);
    numbers = List.generate(n, (_) {
      final v = rng.nextInt(maxV - minV + 1) + minV;
      // occasionally subtract to make it interesting at higher levels
      if (level > 3 && rng.nextDouble() < 0.25) return -min(v, 9 * digits);
      return v;
    });
    // ensure sum is positive
    int s = numbers.fold(0, (a, b) => a + b);
    if (s <= 0) {
      numbers[numbers.length - 1] += (1 - s) + rng.nextInt(9) + 1;
      s = numbers.fold(0, (a, b) => a + b);
    }
    correctSum = s;
    _controller.clear();
    setState(() {
      input = '';
      showIndex = -1;
      phase = _Phase.showing;
    });

    _timer?.cancel();
    int i = 0;
    // small initial pause
    _timer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _timer = Timer.periodic(Duration(milliseconds: speedMs), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (i < numbers.length) {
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
    });
  }

  void _submit() {
    if (phase != _Phase.input) return;
    final ans = int.tryParse(_controller.text.trim());
    final ok = ans == correctSum;
    setState(() {
      lastCorrect = ok;
      if (ok) {
        score += 10 * level + numbers.length * 2;
        level++;
      } else {
        lives--;
      }
      phase = _Phase.feedback;
    });
    Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('flash_anzan', score);
        setState(() => phase = _Phase.gameOver);
      } else {
        _nextRound();
      }
    });
  }

  BoxDecoration _bg(bool isLight) => GameScaffold.background(isLight);

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return GameScaffold.glass(isLight: isLight, primary: primary, padding: padding, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;
    return Scaffold(
      appBar: GameScaffold.appBar(
        title: l10n.flashAnzan,
        onSettings: phase != _Phase.setup ? _openSettings : null,
        settingsTooltip: l10n.settings,
        actions: [
          if (phase != _Phase.setup)
            GameScaffold.scoreAction(context: context, primary: primary, text: l10n.scoreLabel(score)),
        ],
      ),
      body: Container(
        decoration: _bg(isLight),
        child: SafeArea(
          child: GameScaffold.constrained(
            maxWidth: 560,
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(colors: [Color(0xFFFACC15), Color(0xFFF97316)]).createShader(b),
            child: Text(l10n.flashAnzan,
                style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white),
                textAlign: TextAlign.center),
          ),
          const SizedBox(height: 8),
          Text(l10n.flashAnzanDesc,
              style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GameSettingsWidgets.sectionLabel(theme, primary, l10n.flashAnzan, icon: Icons.bolt),
              GameSettingsWidgets.sliderTile(
                theme: theme,
                isLight: isLight,
                primary: primary,
                label: l10n.flashAnzanNumbers(_draft.count),
                value: _draft.count.toDouble(),
                min: 3,
                max: 12,
                divisions: 9,
                displayValue: '${_draft.count}',
                onChanged: (v) => setState(() => _draft = _draft.copyWith(count: v.round())),
              ),
              const SizedBox(height: 4),
              GameSettingsWidgets.sectionLabel(theme, primary, l10n.flashAnzanSpeed, icon: Icons.speed),
              const SizedBox(height: 6),
              GameSettingsWidgets.choiceRow<int>(
                theme: theme,
                isLight: isLight,
                primary: primary,
                values: const [1000, 700, 450, 280],
                selected: _draft.speedMs,
                label: (v) => switch (v) { 1000 => 'Slow', 700 => 'Normal', 450 => 'Fast', _ => 'Turbo' },
                onChanged: (v) => setState(() => _draft = _draft.copyWith(speedMs: v)),
              ),
            ]),
          ),
          const SizedBox(height: 24),
          GameScaffold.primaryButton(
            label: l10n.startGame,
            icon: Icons.bolt,
            primary: primary,
            onPressed: _start,
          ),
        ],
      ),
    );
  }

  Widget _buildPlay(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final showing = phase == _Phase.showing;
    final inputPhase = phase == _Phase.input;
    final feedbackPhase = phase == _Phase.feedback;
    final current = (showing && showIndex >= 0) ? numbers[showIndex] : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
            child: Text(l10n.levelN(level), style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
          ),
        ]),
        const SizedBox(height: 20),
        _glass(
          isLight: isLight, primary: primary,
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          child: Column(children: [
            Text(
              showing ? l10n.flashAnzanWatch : (feedbackPhase ? (lastCorrect ? l10n.correct : l10n.wrong) : l10n.flashAnzanYourSum),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: feedbackPhase ? (lastCorrect ? Colors.greenAccent : Colors.redAccent) : (isLight ? Colors.black87 : Colors.white),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 110,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  child: showing
                      ? Text(
                          current == null ? '•' : (current > 0 ? '+$current' : '$current'),
                          key: ValueKey('n-$showIndex'),
                          style: theme.textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w900, fontSize: 64, color: current != null && current < 0 ? Colors.orangeAccent : primary),
                        )
                      : Icon(feedbackPhase ? (lastCorrect ? Icons.check_circle : Icons.cancel) : Icons.calculate_outlined,
                          key: const ValueKey('icon'), size: 64, color: feedbackPhase ? (lastCorrect ? Colors.greenAccent : Colors.redAccent) : primary.withOpacity(0.5)),
                ),
              ),
            ),
            if (showing)
              Text('${showIndex < 0 ? 0 : showIndex + 1} / ${numbers.length}',
                  style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white38)),
            if (feedbackPhase && !lastCorrect)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.flashAnzanCorrectSum(correctSum),
                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.amber, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
        const SizedBox(height: 20),
        if (inputPhase) ...[
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: l10n.enterNumber,
              filled: true,
              fillColor: isLight ? Colors.white : const Color(0xFF1E293B).withOpacity(0.6),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary.withOpacity(0.3))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary.withOpacity(0.3))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary, width: 2)),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity, height: 52,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: Text(l10n.submit, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _buildGameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return GameScaffold.gameOverShell(
      theme: theme, isLight: isLight, primary: primary, icon: Icons.bolt,
      gameOverLabel: l10n.gameOver, scoreLabel: l10n.finalScorePoints(score),
      tryAgainLabel: l10n.tryAgain, backLabel: l10n.backToMenu,
      onTryAgain: () => setState(() { _draft = _settings.clone(); phase = _Phase.setup; }),
      onBack: () => Navigator.pop(context),
    );
  }
}
