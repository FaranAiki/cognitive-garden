import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class NumberSeriesScreen extends StatefulWidget {
  const NumberSeriesScreen({super.key});

  @override
  State<NumberSeriesScreen> createState() => _NumberSeriesScreenState();
}

enum _Phase { setup, playing, feedback, gameOver }

class _Series {
  final List<int> seq; // includes answer as last element
  final String hint;
  const _Series(this.seq, this.hint);
}

class _NumberSeriesSettings extends GameSettings {
  const _NumberSeriesSettings({super.timerEnabled = false, super.timerSeconds = 60});
  static const _NumberSeriesSettings defaults = _NumberSeriesSettings();
  @override
  _NumberSeriesSettings copyWith({bool? timerEnabled, int? timerSeconds}) =>
      _NumberSeriesSettings(timerEnabled: timerEnabled ?? this.timerEnabled, timerSeconds: timerSeconds ?? this.timerSeconds);
  @override
  _NumberSeriesSettings clone() => copyWith();
}

class _NumberSeriesScreenState extends State<NumberSeriesScreen> {
  _Phase phase = _Phase.setup;
  _NumberSeriesSettings _settings = _NumberSeriesSettings.defaults.clone();
  _NumberSeriesSettings _draft = _NumberSeriesSettings.defaults.clone();
  int score = 0;
  int lives = 3;
  int level = 1;
  late _Series current;
  final TextEditingController _controller = TextEditingController();
  bool lastCorrect = false;
  String feedback = '';
  Timer? _timer;
  int _timeLeft = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _openSettings() {
    _timer?.cancel();
    setState(() { _draft = _settings.clone(); phase = _Phase.setup; });
  }

  void _start() {
    setState(() {
      _settings = _draft.clone();
      score = 0;
      lives = 3;
      level = 1;
      _timeLeft = _settings.timerSeconds;
    });
    _next();
    _startTimerIfNeeded();
  }

  void _startTimerIfNeeded() {
    _timer?.cancel();
    if (!_settings.timerEnabled) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      if (_timeLeft <= 1) {
        t.cancel();
        setState(() { _timeLeft = 0; phase = _Phase.gameOver; });
        HighScoreService.instance.saveScore('number_series', score);
      } else {
        setState(() => _timeLeft--);
      }
    });
  }

  _Series _generate(int lvl) {
    final rng = Random();
    final kind = rng.nextInt(6);
    switch (kind) {
      case 0: // arithmetic
        final a = rng.nextInt(20) + 1;
        final d = rng.nextInt(9) + 2;
        final len = 5;
        final seq = List.generate(len, (i) => a + d * i);
        return _Series(seq, '+$d');
      case 1: // geometric
        final a = rng.nextInt(3) + 2;
        final r = rng.nextInt(2) + 2;
        final len = 5;
        final seq = List.generate(len, (i) => a * pow(r, i).toInt());
        return _Series(seq, 'x$r');
      case 2: // squares
        final start = rng.nextInt(5) + 1;
        final len = 5;
        final seq = List.generate(len, (i) {
          final n = start + i;
          return n * n;
        });
        return _Series(seq, 'n^2');
      case 3: // fibonacci-like
        int a = rng.nextInt(5) + 1;
        int b = a + rng.nextInt(5) + 1;
        final seq = <int>[a, b];
        for (int i = 0; i < 4; i++) {
          final n = seq[seq.length - 1] + seq[seq.length - 2];
          seq.add(n);
        }
        return _Series(seq, 'a+b');
      case 4: // alternating +p, +q
        final a = rng.nextInt(10) + 1;
        final p = rng.nextInt(5) + 2;
        final q = rng.nextInt(6) + 5;
        final seq = <int>[a];
        for (int i = 0; i < 5; i++) {
          seq.add(seq.last + (i.isEven ? p : q));
        }
        return _Series(seq, '+$p,+$q');
      default: // n*(n+1) or triangular step
        final start = rng.nextInt(4) + 1;
        final seq = <int>[];
        int val = rng.nextInt(10) + 2;
        seq.add(val);
        for (int i = 0; i < 5; i++) {
          val += (start + i);
          seq.add(val);
        }
        return _Series(seq, '+step');
    }
  }

  void _next() {
    current = _generate(level);
    _controller.clear();
    setState(() {
      phase = _Phase.playing;
      feedback = '';
    });
  }

  void _submit() {
    if (phase != _Phase.playing) return;
    final ans = int.tryParse(_controller.text.trim());
    final expected = current.seq.last;
    final ok = ans == expected;
    setState(() {
      lastCorrect = ok;
      if (ok) {
        score += 10 + level * 2;
        level++;
      } else {
        lives--;
      }
      feedback = expected.toString();
      phase = _Phase.feedback;
    });
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (lives <= 0) {
        _timer?.cancel();
        HighScoreService.instance.saveScore('number_series', score);
        setState(() => phase = _Phase.gameOver);
      } else {
        _next();
      }
    });
  }


  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;
    return Scaffold(
      appBar: GameScaffold.appBar(
        title: l10n.numberSeries,
        onSettings: phase != _Phase.setup ? _openSettings : null,
        settingsTooltip: l10n.settings,
        actions: [
          if (phase != _Phase.setup)
            GameScaffold.scoreAction(context: context, primary: primary, text: l10n.scoreLabel(score)),
        ],
      ),
      body: Container(decoration: GameScaffold.background(isLight), child: SafeArea(child: GameScaffold.constrained(maxWidth: 560,
        child: phase == _Phase.setup ? _setup(l10n, theme, isLight, primary)
            : phase == _Phase.gameOver ? _gameOver(l10n, theme, isLight, primary)
            : _play(l10n, theme, isLight, primary),
      ))),
    );
  }

  Widget _setup(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
      ShaderMask(shaderCallback: (b) => const LinearGradient(colors: [Color(0xFF34D399), Color(0xFF38BDF8)]).createShader(b),
        child: Text(l10n.numberSeries, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white), textAlign: TextAlign.center)),
      const SizedBox(height: 8),
      Text(l10n.numberSeriesDesc, style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60), textAlign: TextAlign.center),
      const SizedBox(height: 24),
      GameScaffold.glass(isLight: isLight, primary: primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GameSettingsWidgets.sectionLabel(theme, primary, l10n.timer, icon: Icons.timer_outlined),
        GameTimerSettings(
          theme: theme, isLight: isLight, primary: primary,
          enabled: _draft.timerEnabled, seconds: _draft.timerSeconds,
          onEnabledChanged: (v) => setState(() => _draft = _draft.copyWith(timerEnabled: v)),
          onSecondsChanged: (v) => setState(() => _draft = _draft.copyWith(timerSeconds: v)),
          timerLabel: l10n.timerEnabled, timerHint: l10n.timerEnabledHint, secondsLabel: l10n.timerSeconds,
        ),
      ])),
      const SizedBox(height: 16),
      GameScaffold.glass(isLight: isLight, primary: primary, padding: const EdgeInsets.all(16), child: Text(l10n.numberSeriesHint, style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black87 : Colors.white70), textAlign: TextAlign.center)),
      const SizedBox(height: 24),
      GameScaffold.primaryButton(label: l10n.startGame, icon: Icons.play_arrow_rounded, primary: primary, onPressed: _start),
    ]));
  }

  String _fmtTime(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  Widget _play(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final shown = current.seq.sublist(0, current.seq.length - 1);
    final feedbackPhase = phase == _Phase.feedback;
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
        Row(children: [
          if (_settings.timerEnabled)
            Padding(padding: const EdgeInsets.only(right: 8), child: Text(_fmtTime(_timeLeft), style: theme.textTheme.bodySmall?.copyWith(color: _timeLeft <= 10 ? Colors.redAccent : primary, fontWeight: FontWeight.bold))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
            child: Text(l10n.levelN(level), style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold))),
        ]),
      ]),
      const SizedBox(height: 20),
      GameScaffold.glass(isLight: isLight, primary: primary, padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16), child: Column(children: [
        Text(feedbackPhase ? (lastCorrect ? l10n.correct : l10n.wrong) : l10n.numberSeriesWhatNext,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: feedbackPhase ? (lastCorrect ? Colors.greenAccent : Colors.redAccent) : (isLight ? Colors.black87 : Colors.white))),
        const SizedBox(height: 20),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          ...shown.map((n) => _numChip('$n', primary, isLight, false)),
          _numChip(feedbackPhase ? feedback : '?', primary, isLight, true, correct: feedbackPhase ? lastCorrect : null),
        ]),
      ])),
      const SizedBox(height: 20),
      if (!feedbackPhase) ...[
        TextField(
          controller: _controller, autofocus: true, keyboardType: const TextInputType.numberWithOptions(signed: true),
          textAlign: TextAlign.center, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
          decoration: InputDecoration(hintText: l10n.enterNumber, filled: true,
            fillColor: isLight ? Colors.white : const Color(0xFF1E293B).withOpacity(0.6),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary.withOpacity(0.3))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary.withOpacity(0.3))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary, width: 2))),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: _submit,
          style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          child: Text(l10n.submit, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))),
      ],
    ]));
  }

  Widget _numChip(String text, Color primary, bool isLight, bool target, {bool? correct}) {
    Color border = primary.withOpacity(0.3);
    Color bg = isLight ? Colors.black.withOpacity(0.04) : Colors.white.withOpacity(0.06);
    Color fg = isLight ? Colors.black87 : Colors.white;
    if (target) { border = primary; bg = primary.withOpacity(0.12); fg = primary; }
    if (correct == true) { border = Colors.greenAccent; bg = Colors.greenAccent.withOpacity(0.15); fg = Colors.greenAccent; }
    if (correct == false) { border = Colors.redAccent; bg = Colors.redAccent.withOpacity(0.15); fg = Colors.redAccent; }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border, width: 1.5)),
      child: Text(text, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg)),
    );
  }

  Widget _gameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return GameScaffold.gameOverShell(
      theme: theme, isLight: isLight, primary: primary, icon: Icons.timeline,
      gameOverLabel: l10n.gameOver, scoreLabel: l10n.finalScorePoints(score),
      tryAgainLabel: l10n.tryAgain, backLabel: l10n.backToMenu,
      onTryAgain: () => setState(() { _draft = _settings.clone(); phase = _Phase.setup; }),
      onBack: () => Navigator.pop(context),
    );
  }
}
