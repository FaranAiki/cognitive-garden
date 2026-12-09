import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';

class AnagramScreen extends StatefulWidget {
  const AnagramScreen({super.key});

  @override
  State<AnagramScreen> createState() => _AnagramScreenState();
}

enum _Phase { setup, playing, gameOver }

class _Word {
  final String word;
  final String hint;
  const _Word(this.word, this.hint);
}

class _AnagramScreenState extends State<AnagramScreen> {
  static const _words = <_Word>[
    _Word('PLANET', 'Space object'),
    _Word('BRIDGE', 'Crossing structure'),
    _Word('MEMORY', 'Mind ability'),
    _Word('GARDEN', 'Plants place'),
    _Word('NUMBER', 'Math value'),
    _Word('PUZZLE', 'Brain teaser'),
    _Word('ROCKET', 'Launch vehicle'),
    _Word('SILVER', 'Metal'),
    _Word('ORANGE', 'Color/fruit'),
    _Word('CASTLE', 'Fortress'),
    _Word('STREAM', 'Small river'),
    _Word('CHARGE', 'Power up'),
    _Word('STABLE', 'Steady'),
    _Word('MASTER', 'Expert'),
    _Word('SQUARE', 'Shape'),
    _Word('BINARY', 'Base 2'),
    _Word('SIGNAL', 'Sign'),
    _Word('PRISMA', 'Light splitter'),
    _Word('RHYTHM', 'Beat pattern'),
    _Word('FACTOR', 'Math term'),
  ];

  _Phase phase = _Phase.setup;
  int score = 0;
  int lives = 3;
  int timeLeft = 60;
  Timer? _timer;
  late List<_Word> _pool;
  int index = 0;
  late List<String> letters; // scrambled
  List<int> picked = []; // indices into letters
  bool solvedFlash = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _pool = List<_Word>.from(_words)..shuffle(Random());
    index = 0;
    score = 0;
    lives = 3;
    timeLeft = 60;
    phase = _Phase.playing;
    _loadWord();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => timeLeft--);
      if (timeLeft <= 0) {
        t.cancel();
        _end();
      }
    });
    setState(() {});
  }

  void _end() {
    _timer?.cancel();
    HighScoreService.instance.saveScore('anagram', score);
    setState(() => phase = _Phase.gameOver);
  }

  void _loadWord() {
    final w = _pool[index % _pool.length];
    final chars = w.word.split('');
    // scramble but not identical
    final rng = Random();
    do { chars.shuffle(rng); } while (chars.join() == w.word && w.word.length > 1);
    letters = chars;
    picked = [];
    solvedFlash = false;
  }

  void _tapLetter(int i) {
    if (phase != _Phase.playing || solvedFlash) return;
    if (picked.contains(i)) return;
    setState(() => picked.add(i));
    if (picked.length == letters.length) {
      _check();
    }
  }

  void _backspace() {
    if (picked.isEmpty || solvedFlash) return;
    setState(() => picked.removeLast());
  }

  void _clear() {
    if (solvedFlash) return;
    setState(() => picked.clear());
  }

  void _shuffle() {
    if (solvedFlash) return;
    setState(() {
      final remaining = <int, String>{};
      for (int i = 0; i < letters.length; i++) {
        if (!picked.contains(i)) remaining[i] = letters[i];
      }
      final vals = remaining.values.toList()..shuffle(Random());
      int k = 0;
      for (final i in remaining.keys) {
        letters[i] = vals[k++];
      }
    });
  }

  void _skip() {
    if (solvedFlash) return;
    lives--;
    if (lives <= 0) { _end(); return; }
    index++;
    setState(_loadWord);
  }

  void _check() {
    final w = _pool[index % _pool.length].word;
    final attempt = picked.map((i) => letters[i]).join();
    if (attempt == w) {
      setState(() { score += 10 + w.length; solvedFlash = true; });
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted || phase != _Phase.playing) return;
        index++;
        setState(_loadWord);
      });
    } else {
      // wrong: shake off by clearing
      lives--;
      if (lives <= 0) { _end(); return; }
      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        setState(() => picked.clear());
      });
    }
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
      appBar: AppBar(title: Text(l10n.anagram), backgroundColor: Colors.transparent, elevation: 0, actions: [
        if (phase == _Phase.playing)
          Center(child: Padding(padding: const EdgeInsets.only(right: 16),
            child: Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold))))
      ]),
      body: Container(decoration: _bg(isLight), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: phase == _Phase.setup ? _setup(l10n, theme, isLight, primary)
            : phase == _Phase.gameOver ? _gameOver(l10n, theme, isLight, primary)
            : _play(l10n, theme, isLight, primary)))),
    );
  }

  Widget _setup(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
      ShaderMask(shaderCallback: (b) => const LinearGradient(colors: [Color(0xFFA78BFA), Color(0xFF38BDF8)]).createShader(b),
        child: Text(l10n.anagram, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white), textAlign: TextAlign.center)),
      const SizedBox(height: 8),
      Text(l10n.anagramDesc, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(onPressed: _start, icon: const Icon(Icons.play_arrow_rounded),
        label: Text(l10n.startGame, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))))),
    ]));
  }

  Widget _play(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final w = _pool[index % _pool.length];
    final answer = picked.map((i) => letters[i]).join();
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: timeLeft <= 10 ? Colors.redAccent.withOpacity(0.2) : primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Text('${timeLeft}s', style: TextStyle(color: timeLeft <= 10 ? Colors.redAccent : primary, fontWeight: FontWeight.bold))),
      ]),
      const SizedBox(height: 18),
      _glass(isLight: isLight, primary: primary, child: Column(children: [
        Text(l10n.anagramHint(w.hint), style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: List.generate(w.word.length, (i) {
          final ch = i < answer.length ? answer[i] : '';
          return Container(width: 42, height: 52, alignment: Alignment.center,
            decoration: BoxDecoration(color: ch.isEmpty ? Colors.transparent : primary.withOpacity(0.15), borderRadius: BorderRadius.circular(10),
              border: Border.all(color: solvedFlash ? Colors.greenAccent : primary.withOpacity(ch.isEmpty ? 0.2 : 0.7), width: 1.5)),
            child: Text(ch, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: solvedFlash ? Colors.greenAccent : (isLight ? Colors.black87 : Colors.white))));
        })),
      ])),
      const SizedBox(height: 20),
      Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: List.generate(letters.length, (i) {
        final used = picked.contains(i);
        return GestureDetector(
          onTap: () => _tapLetter(i),
          child: AnimatedOpacity(duration: const Duration(milliseconds: 150), opacity: used ? 0.25 : 1,
            child: Container(width: 52, height: 56, alignment: Alignment.center,
              decoration: BoxDecoration(color: isLight ? Colors.white : const Color(0xFF1E293B), borderRadius: BorderRadius.circular(14),
                border: Border.all(color: primary.withOpacity(0.35), width: 1.5), boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 4))]),
              child: Text(letters[i], style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: primary))),
          ),
        );
      })),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: _backspace, style: OutlinedButton.styleFrom(foregroundColor: primary, padding: const EdgeInsets.symmetric(vertical: 12), side: BorderSide(color: primary.withOpacity(0.3)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: const Icon(Icons.backspace_outlined))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton(onPressed: _shuffle, style: OutlinedButton.styleFrom(foregroundColor: primary, padding: const EdgeInsets.symmetric(vertical: 12), side: BorderSide(color: primary.withOpacity(0.3)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: Text(l10n.anagramShuffle))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton(onPressed: _clear, style: OutlinedButton.styleFrom(foregroundColor: primary, padding: const EdgeInsets.symmetric(vertical: 12), side: BorderSide(color: primary.withOpacity(0.3)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: Text(l10n.anagramClear))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton(onPressed: _skip, style: OutlinedButton.styleFrom(foregroundColor: Colors.orangeAccent, padding: const EdgeInsets.symmetric(vertical: 12), side: BorderSide(color: Colors.orangeAccent.withOpacity(0.4)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: Text(l10n.anagramSkip))),
      ]),
    ]));
  }

  Widget _gameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(padding: const EdgeInsets.all(32), child: Column(children: [
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle), child: Icon(Icons.text_fields, color: primary, size: 64)),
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
