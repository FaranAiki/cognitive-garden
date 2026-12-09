import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';

class ArithmeticChainScreen extends StatefulWidget {
  const ArithmeticChainScreen({super.key});

  @override
  State<ArithmeticChainScreen> createState() => _ArithmeticChainScreenState();
}

enum _Phase { setup, playing, feedback, gameOver }

class _StepOp {
  final String op; // + - x /
  final int value;
  const _StepOp(this.op, this.value);
}

class _ArithmeticChainScreenState extends State<ArithmeticChainScreen> {
  _Phase phase = _Phase.setup;
  int score = 0;
  int lives = 3;
  int level = 1;
  int startValue = 0;
  List<_StepOp> steps = [];
  int revealIndex = 0; // how many steps revealed
  int correctAnswer = 0;
  final TextEditingController _controller = TextEditingController();
  bool lastCorrect = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    setState(() { score = 0; lives = 3; level = 1; phase = _Phase.playing; });
    _next();
  }

  void _next() {
    final rng = Random();
    final stepCount = min(3 + (level ~/ 2), 7);
    startValue = rng.nextInt(20) + 5;
    int current = startValue;
    steps = [];
    for (int i = 0; i < stepCount; i++) {
      final ops = ['+', '-', 'x'];
      String op = ops[rng.nextInt(ops.length)];
      int val;
      if (op == '+') {
        val = rng.nextInt(15) + 2;
        current += val;
      } else if (op == '-') {
        val = rng.nextInt(min(12, max(1, current - 1))) + 1;
        if (current - val < 0) { op = '+'; val = rng.nextInt(10) + 1; current += val; }
        else { current -= val; }
      } else {
        val = rng.nextInt(5) + 2;
        // keep numbers reasonable
        if (current * val > 500) { op = '+'; val = rng.nextInt(15) + 2; current += val; }
        else { current *= val; }
      }
      steps.add(_StepOp(op, val));
    }
    correctAnswer = current;
    revealIndex = 0;
    _controller.clear();
    setState(() { phase = _Phase.playing; });
    _revealSteps();
  }

  void _revealSteps() async {
    for (int i = 0; i <= steps.length; i++) {
      if (!mounted || phase != _Phase.playing) return;
      await Future.delayed(Duration(milliseconds: i == 0 ? 400 : 900));
      if (!mounted || phase != _Phase.playing) return;
      setState(() => revealIndex = i);
    }
  }

  void _submit() {
    if (phase != _Phase.playing || revealIndex < steps.length) return;
    final ans = int.tryParse(_controller.text.trim());
    final ok = ans == correctAnswer;
    setState(() {
      lastCorrect = ok;
      if (ok) { score += 15 + level * 5; level++; } else { lives--; }
      phase = _Phase.feedback;
    });
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('arithmetic_chain', score);
        setState(() => phase = _Phase.gameOver);
      } else {
        _next();
      }
    });
  }

  BoxDecoration _bg(bool isLight) => BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.4), radius: 1.4,
    colors: isLight ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)] : [const Color(0xFF0F172A), const Color(0xFF030712)]));

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return Container(width: double.infinity, padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
        borderRadius: BorderRadius.circular(20), border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))]), child: child);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.arithmeticChain), backgroundColor: Colors.transparent, elevation: 0, actions: [
        if (phase != _Phase.setup)
          Center(child: Padding(padding: const EdgeInsets.only(right: 16),
            child: Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)))),
      ]),
      body: Container(decoration: _bg(isLight), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
        child: phase == _Phase.setup ? _setup(l10n, theme, isLight, primary)
            : phase == _Phase.gameOver ? _gameOver(l10n, theme, isLight, primary)
            : _play(l10n, theme, isLight, primary)))),
    );
  }

  Widget _setup(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
      ShaderMask(shaderCallback: (b) => const LinearGradient(colors: [Color(0xFFF97316), Color(0xFFFACC15)]).createShader(b),
        child: Text(l10n.arithmeticChain, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white), textAlign: TextAlign.center)),
      const SizedBox(height: 8),
      Text(l10n.arithmeticChainDesc, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
      const SizedBox(height: 28),
      _glass(isLight: isLight, primary: primary, child: Text('3 + 5  x 2  - 4  = ?', textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall?.copyWith(color: primary, fontWeight: FontWeight.bold, letterSpacing: 2))),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(onPressed: _start, icon: const Icon(Icons.play_arrow_rounded),
        label: Text(l10n.startGame, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))))),
    ]));
  }

  Widget _play(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final allRevealed = revealIndex >= steps.length;
    final feedbackPhase = phase == _Phase.feedback;
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Text('Level $level', style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold))),
      ]),
      const SizedBox(height: 18),
      _glass(isLight: isLight, primary: primary, child: Column(children: [
        Text(feedbackPhase ? (lastCorrect ? l10n.correct : l10n.wrong) : l10n.arithmeticChainDesc,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: feedbackPhase ? (lastCorrect ? Colors.greenAccent : Colors.redAccent) : (isLight ? Colors.black87 : Colors.white))),
        const SizedBox(height: 18),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 10, children: [
          _chip('$startValue', primary, isLight, highlight: true),
          for (int i = 0; i < steps.length; i++)
            AnimatedOpacity(duration: const Duration(milliseconds: 250), opacity: i < revealIndex ? 1 : 0.15,
              child: _chip('${steps[i].op} ${steps[i].value}', primary, isLight)),
          _chip('=  ?', primary, isLight, highlight: true),
        ]),
        const SizedBox(height: 10),
        Text(l10n.arithmeticChainStep(revealIndex.clamp(0, steps.length), steps.length),
          style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54)),
        if (feedbackPhase && !lastCorrect)
          Padding(padding: const EdgeInsets.only(top: 10), child: Text('= $correctAnswer', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 20))),
      ])),
      const SizedBox(height: 20),
      if (!feedbackPhase) ...[
        TextField(
          controller: _controller, enabled: allRevealed,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          textAlign: TextAlign.center, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
          decoration: InputDecoration(hintText: allRevealed ? l10n.enterNumber : '...', filled: true,
            fillColor: isLight ? Colors.white : const Color(0xFF1E293B).withOpacity(0.6),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary.withOpacity(0.3))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary.withOpacity(0.3))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary, width: 2))),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: allRevealed ? _submit : null,
          style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          child: Text(l10n.submit, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))),
      ],
    ]));
  }

  Widget _chip(String text, Color primary, bool isLight, {bool highlight = false}) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: highlight ? primary.withOpacity(0.15) : (isLight ? Colors.black.withOpacity(0.04) : Colors.white.withOpacity(0.06)),
        borderRadius: BorderRadius.circular(12), border: Border.all(color: primary.withOpacity(highlight ? 0.5 : 0.2))),
      child: Text(text, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: highlight ? primary : (isLight ? Colors.black87 : Colors.white))));
  }

  Widget _gameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(padding: const EdgeInsets.all(32), child: Column(children: [
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle), child: Icon(Icons.link, color: primary, size: 64)),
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
