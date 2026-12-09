import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';

class FlashAnzanScreen extends StatefulWidget {
  const FlashAnzanScreen({super.key});

  @override
  State<FlashAnzanScreen> createState() => _FlashAnzanScreenState();
}

enum _Phase { setup, showing, input, feedback, gameOver }

class _FlashAnzanScreenState extends State<FlashAnzanScreen> {
  _Phase phase = _Phase.setup;
  int count = 5;
  int speedMs = 700;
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

  void _start() {
    setState(() {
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

  BoxDecoration _bg(bool isLight) => BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.4),
          radius: 1.4,
          colors: isLight
              ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)]
              : [const Color(0xFF0F172A), const Color(0xFF030712)],
        ),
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
      appBar: AppBar(
        title: Text(l10n.flashAnzan),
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
          const SizedBox(height: 28),
          _glass(
            isLight: isLight,
            primary: primary,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.flashAnzanNumbers(count),
                  style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              Slider(value: count.toDouble(), min: 3, max: 12, divisions: 9, activeColor: primary,
                label: '$count', onChanged: (v) => setState(() => count = v.round())),
              const SizedBox(height: 8),
              Text(l10n.flashAnzanSpeed, style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Row(children: [
                _speedChip('Slow', 1000, primary, isLight),
                const SizedBox(width: 8),
                _speedChip('Normal', 700, primary, isLight),
                const SizedBox(width: 8),
                _speedChip('Fast', 450, primary, isLight),
                const SizedBox(width: 8),
                _speedChip('Turbo', 280, primary, isLight),
              ]),
            ]),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity, height: 56,
            child: ElevatedButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.bolt),
              label: Text(l10n.startGame, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
            ),
          ),
        ],
      ),
    );
  }

  Widget _speedChip(String label, int ms, Color primary, bool isLight) {
    final sel = speedMs == ms;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => speedMs = ms),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: sel ? LinearGradient(colors: [primary, primary.withOpacity(0.6)]) : null,
            color: sel ? null : (isLight ? Colors.black.withOpacity(0.05) : Colors.white10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: sel ? Colors.white : (isLight ? Colors.black87 : Colors.white70)))),
        ),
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
            child: Text('Level $level', style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(children: [
        Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle), child: Icon(Icons.bolt, color: primary, size: 64)),
        const SizedBox(height: 24),
        Text(l10n.gameOver, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(l10n.finalScorePoints(score), style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 32),
        SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(
          onPressed: () => setState(() => phase = _Phase.setup),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.tryAgain, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        )),
        const SizedBox(height: 12),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.backToMenu)),
      ]),
    );
  }
}
