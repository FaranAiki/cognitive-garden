import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class MemoryCardsScreen extends StatefulWidget {
  const MemoryCardsScreen({super.key});

  @override
  State<MemoryCardsScreen> createState() => _MemoryCardsScreenState();
}

class _MemoryCardsScreenState extends State<MemoryCardsScreen> {
  bool _showSetup = true;
  int gridSize = 4; // 4x4
  late List<int> cards; // pair ids
  late List<bool> revealed;
  late List<bool> matched;
  int? first;
  int? second;
  bool lock = false;
  int moves = 0;
  int pairsFound = 0;
  int seconds = 0;
  Timer? _timer;
  bool started = false;
  bool finished = false;

  static const _icons = <IconData>[
    Icons.star, Icons.favorite, Icons.bolt, Icons.cloud, Icons.pets, Icons.music_note,
    Icons.sunny, Icons.flight, Icons.local_florist, Icons.diamond, Icons.anchor, Icons.cake,
    Icons.extension, Icons.palette, Icons.sports_soccer, Icons.rocket_launch, Icons.bug_report, Icons.camera,
  ];

  @override
  void initState() {
    super.initState();
    // _setup(); // settings-first
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setup() {
    _showSetup = false;
    final total = gridSize * gridSize;
    final pairCount = total ~/ 2;
    final ids = List<int>.generate(pairCount, (i) => i % _icons.length);
    cards = [...ids, ...ids]..shuffle(Random());
    revealed = List<bool>.filled(total, false);
    matched = List<bool>.filled(total, false);
    first = null;
    second = null;
    lock = false;
    moves = 0;
    pairsFound = 0;
    seconds = 0;
    started = false;
    finished = false;
    _timer?.cancel();
  }

  void _startTimer() {
    if (started) return;
    started = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => seconds++);
    });
  }

  void _tap(int i) {
    if (lock || finished || matched[i] || revealed[i]) return;
    _startTimer();
    setState(() {
      revealed[i] = true;
      if (first == null) {
        first = i;
      } else {
        second = i;
        moves++;
        lock = true;
      }
    });
    if (first != null && second != null) {
      final a = first!;
      final b = second!;
      if (cards[a] == cards[b]) {
        setState(() {
          matched[a] = true;
          matched[b] = true;
          pairsFound++;
          first = null;
          second = null;
          lock = false;
        });
        if (pairsFound == cards.length ~/ 2) {
          _finish();
        }
      } else {
        Timer(const Duration(milliseconds: 800), () {
          if (!mounted) return;
          setState(() {
            revealed[a] = false;
            revealed[b] = false;
            first = null;
            second = null;
            lock = false;
          });
        });
      }
    }
  }

  void _finish() {
    _timer?.cancel();
    finished = true;
    final base = (cards.length ~/ 2) * 100;
    final penalty = (moves * 5) + seconds;
    final score = max(10, base - penalty);
    HighScoreService.instance.saveScore('memory_cards', score);
    setState(() {});
  }

  BoxDecoration _bg(bool isLight) => BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.4), radius: 1.4,
    colors: isLight ? [AppColors.scaffoldLight, const Color(0xFFDDEFE5)] : [AppColors.surfaceDark, AppColors.scaffoldDark]));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;
    final totalPairs = cards.length ~/ 2;
    if (_showSetup) {
      return GameScaffold.setupScaffold(
        context: context,
        theme: theme,
        isLight: isLight,
        primary: primary,
        title: l10n.memorySequence,
        description: l10n.memorySequenceDesc,
        icon: Icons.style,
        titleGradient: const [Color(0xFF6FBE8A), Color(0xFF7ED9A6)],
        startLabel: l10n.startGame,
        onStart: _setup,
        settings: const [],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.memoryCards), backgroundColor: Colors.transparent, elevation: 0, actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(_setup)),
      ]),
      body: Container(decoration: _bg(isLight), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _stat(l10n.memoryCardsMoves(moves), Icons.touch_app, primary, isLight),
            _stat(l10n.memoryCardsPairs(pairsFound, totalPairs), Icons.grid_view_rounded, Colors.greenAccent, isLight),
            _stat('${seconds}s', Icons.timer_outlined, Colors.amber, isLight),
          ]),
          const SizedBox(height: 16),
          Expanded(child: LayoutBuilder(builder: (context, c) {
            final size = min(c.maxWidth, c.maxHeight);
            return Center(child: SizedBox(width: size, height: size, child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: gridSize, crossAxisSpacing: 10, mainAxisSpacing: 10),
              itemCount: cards.length,
              itemBuilder: (context, i) {
                final faceUp = revealed[i] || matched[i];
                return GestureDetector(
                  onTap: () => _tap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      gradient: faceUp ? LinearGradient(colors: [primary, primary.withOpacity(0.6)]) : null,
                      color: faceUp ? null : (isLight ? Colors.white : AppColors.cardDark),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: matched[i] ? Colors.greenAccent : primary.withOpacity(faceUp ? 0.8 : 0.2), width: 1.5),
                      boxShadow: [BoxShadow(color: primary.withOpacity(faceUp ? 0.25 : 0.05), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: Center(child: faceUp
                      ? Icon(_icons[cards[i]], color: Colors.white, size: 28)
                      : Icon(Icons.help_outline_rounded, color: primary.withOpacity(0.35), size: 26)),
                  ),
                );
              },
            )));
          })),
          const SizedBox(height: 12),
          if (finished)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.greenAccent.withOpacity(0.4))),
              child: Column(children: [
                Text(l10n.correct, style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 18)),
                const SizedBox(height: 6),
                Text(l10n.finalScorePoints(max(10, (cards.length ~/ 2) * 100 - (moves * 5) - seconds)),
                    style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black87 : Colors.white)),
                const SizedBox(height: 10),
                ElevatedButton.icon(onPressed: () => setState(_setup), icon: const Icon(Icons.refresh), label: Text(l10n.playAgain),
                  style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
              ]),
            ),
        ]),
      )))),
    );
  }

  Widget _stat(String text, IconData icon, Color color, bool isLight) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.25))),
      child: Row(children: [Icon(icon, color: color, size: 16), const SizedBox(width: 6), Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12))]));
  }
}
