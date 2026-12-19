import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';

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

class _NumberSeriesScreenState extends State<NumberSeriesScreen> {
  _Phase phase = _Phase.setup;
  int score = 0;
  int lives = 3;
  int level = 1;
  late _Series current;
  final TextEditingController _controller = TextEditingController();
  bool lastCorrect = false;
  String feedback = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      score = 0;
      lives = 3;
      level = 1;
      phase = _Phase.playing;
    });
    _next();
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
        HighScoreService.instance.saveScore('number_series', score);
        setState(() => phase = _Phase.gameOver);
      } else {
        _next();
      }
    });
  }

  BoxDecoration _bg(bool isLight) => BoxDecoration(
        gradient: RadialGradient(center: const Alignment(0, -0.4), radius: 1.4,
          colors: isLight ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)] : [const Color(0xFF0F172A), const Color(0xFF030712)]),
      );

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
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
      appBar: AppBar(title: Text(l10n.numberSeries), backgroundColor: Colors.transparent, elevation: 0, actions: [
        if (phase != _Phase.setup)
          Center(child: Padding(padding: const EdgeInsets.only(right: 16),
            child: Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)))),
      ]),
      body: Container(decoration: _bg(isLight), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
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
      const SizedBox(height: 28),
      _glass(isLight: isLight, primary: primary, child: Text(l10n.numberSeriesHint, style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black87 : Colors.white70), textAlign: TextAlign.center)),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(onPressed: _start, icon: const Icon(Icons.play_arrow_rounded),
        label: Text(l10n.startGame, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))))),
    ]));
  }

  Widget _play(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final shown = current.seq.sublist(0, current.seq.length - 1);
    final feedbackPhase = phase == _Phase.feedback;
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Text(l10n.levelN(level), style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold))),
      ]),
      const SizedBox(height: 20),
      _glass(isLight: isLight, primary: primary, padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16), child: Column(children: [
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
    return SingleChildScrollView(padding: const EdgeInsets.all(32), child: Column(children: [
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle), child: Icon(Icons.timeline, color: primary, size: 64)),
      const SizedBox(height: 24),
      Text(l10n.gameOver, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Text(l10n.finalScorePoints(score), style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
      const SizedBox(height: 32),
      SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(onPressed: () => setState(() => phase = _Phase.setup), icon: const Icon(Icons.refresh),
        label: Text(l10n.tryAgain, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))))),
      const SizedBox(height: 12),
      TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.backToMenu)),
    ]));
  }
}
