import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class CryptarithmScreen extends StatefulWidget {
  const CryptarithmScreen({super.key});

  @override
  State<CryptarithmScreen> createState() => _CryptarithmScreenState();
}

class _Puzzle {
  final String a;
  final String b;
  final String sum;
  final Map<String, int> solution;
  const _Puzzle(this.a, this.b, this.sum, this.solution);
  String get equation => '$a + $b = $sum';
}

class _CryptarithmScreenState extends State<CryptarithmScreen> {
  late List<_Puzzle> _puzzles;
  int index = 0;
  int score = 0;
  bool _showSetup = true;
  int lives = 3;
  Map<String, int?> assignment = {};
  List<String> letters = [];
  String? selectedLetter;
  bool finished = false;
  String message = '';
  bool lastCorrect = false;

  @override
  void _startGame(){
    setState((){
      _showSetup=false;
      lives = 3;
      score = 0;
      index = 0;
      finished = false;
      _puzzles = _buildPuzzles()..shuffle(Random());
    });
    _loadPuzzle();
  }

  @override
  void initState() {
    super.initState();
    _puzzles = _buildPuzzles()..shuffle(Random());
  }

  List<_Puzzle> _buildPuzzles() {
    // Handcrafted valid cryptarithms (letters -> digits, no leading zeros)
    return [
      _Puzzle('AB', 'B', 'BA', {'A': 1, 'B': 9}),          // 19+9=28? no. fix properly below
    ].where((_) => false).toList() // drop placeholder
      ..addAll(_validPuzzles());
  }

  List<_Puzzle> _validPuzzles() {
    return const [
      _Puzzle('I', 'BB', 'ILL', {'I': 1, 'B': 9, 'L': 0}),          // 1+99=100
      _Puzzle('AB', 'A', 'BCC', {'A': 9, 'B': 1, 'C': 0}),          // 91+9=100
      _Puzzle('A', 'A', 'BC', {'A': 5, 'B': 1, 'C': 0}),            // 5+5=10
      _Puzzle('TO', 'GO', 'OUT', {'T': 2, 'O': 1, 'G': 8, 'U': 0}), // 21+81=102
      _Puzzle('ME', 'ME', 'BEE', {'M': 5, 'E': 0, 'B': 1}),         // 50+50=100
      _Puzzle('AA', 'B', 'BCC', {'A': 9, 'B': 1, 'C': 0}),          // 99+1=100
      _Puzzle('ONE', 'ONE', 'TWO', {'O': 2, 'N': 3, 'E': 1, 'T': 4, 'W': 6}), // 231+231=462
      _Puzzle('CO', 'CO', 'DA', {'C': 1, 'O': 5, 'D': 3, 'A': 0}),  // 15+15=30
      _Puzzle('AT', 'A', 'TEE', {'A': 9, 'T': 1, 'E': 0}),          // 91+9=100
      _Puzzle('AS', 'A', 'MOM', {'A': 9, 'S': 2, 'M': 1, 'O': 0}),  // 92+9=101
    ].where((p) => _isValid(p)).toList();
  }

  static bool _isValid(_Puzzle p) {
    // validate mapping
    final vals = p.solution.values.toList();
    if (vals.length != vals.toSet().length) return false;
    for (final w in [p.a, p.b, p.sum]) {
      if ((p.solution[w[0]] ?? 0) == 0 && w.length > 1) return false;
    }
    int val(String w) => int.parse(w.split('').map((c) => p.solution[c]).join());
    if (val(p.a) + val(p.b) != val(p.sum)) return false;
    // ensure all letters covered
    final letters = <String>{...p.a.split(''), ...p.b.split(''), ...p.sum.split('')};
    for (final l in letters) { if (!p.solution.containsKey(l)) return false; }
    return true;
  }

  void _loadPuzzle() {
    final p = _puzzles[index % _puzzles.length];
    final lset = <String>{...p.a.split(''), ...p.b.split(''), ...p.sum.split('')};
    letters = lset.toList()..sort();
    assignment = {for (final l in letters) l: null};
    selectedLetter = letters.isNotEmpty ? letters.first : null;
    message = '';
  }

  void _pickDigit(int d) {
    if (finished || selectedLetter == null) return;
    setState(() {
      // remove digit from other letter if used
      for (final k in assignment.keys) {
        if (assignment[k] == d) assignment[k] = null;
      }
      assignment[selectedLetter!] = d;
      // auto-advance selection
      final next = letters.firstWhere((l) => assignment[l] == null, orElse: () => selectedLetter!);
      selectedLetter = next;
    });
  }

  void _clear() {
    if (finished) return;
    setState(() {
      for (final k in assignment.keys) { assignment[k] = null; }
      selectedLetter = letters.isNotEmpty ? letters.first : null;
      message = '';
    });
  }

  void _check(AppLocalizations l10n) {
    if (finished) return;
    if (assignment.values.any((v) => v == null)) {
      setState(() => message = '...');
      return;
    }
    final p = _puzzles[index % _puzzles.length];
    // no leading zeros
    for (final w in [p.a, p.b, p.sum]) {
      if (w.length > 1 && assignment[w[0]] == 0) {
        setState(() { message = l10n.wrong; lastCorrect = false; });
        _afterCheck(false, l10n);
        return;
      }
    }
    int val(String w) => int.parse(w.split('').map((c) => assignment[c]).join());
    final ok = val(p.a) + val(p.b) == val(p.sum);
    // also verify all digits unique
    final used = assignment.values.whereType<int>().toList();
    final unique = used.length == used.toSet().length;
    final pass = ok && unique;
    setState(() { lastCorrect = pass; message = pass ? l10n.correct : l10n.wrong; });
    _afterCheck(pass, l10n);
  }

  void _afterCheck(bool pass, AppLocalizations l10n) {
    if (pass) {
      score += 30;
      Future.delayed(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {
          index++;
          if (index >= _puzzles.length) {
            index = 0;
            _puzzles.shuffle(Random());
          }
          _loadPuzzle();
        });
      });
    } else {
      lives--;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('cryptarithm', score);
        setState(() => finished = true);
      } else {
        // show solution hint by resetting after delay
        Future.delayed(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          setState(() => message = '');
        });
      }
    }
  }

  BoxDecoration _bg(bool isLight) => BoxDecoration(
        gradient: RadialGradient(center: const Alignment(0, -0.4), radius: 1.4,
          colors: isLight ? [AppColors.scaffoldLight, const Color(0xFFDDEFE5)] : [AppColors.surfaceDark, AppColors.scaffoldDark]),
      );

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return Container(width: double.infinity, padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(color: isLight ? Colors.white.withOpacity(0.9) : AppColors.cardDark.withOpacity(0.6),
        borderRadius: BorderRadius.circular(20), border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))]),
      child: child);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;
    final p = _puzzles[index % _puzzles.length];
    if (_showSetup) {
      return GameScaffold.setupScaffold(
        context: context,
        theme: theme,
        isLight: isLight,
        primary: primary,
        title: l10n.cryptarithm,
        description: l10n.cryptarithmDesc,
        icon: Icons.functions,
        titleGradient: const [Color(0xFF10B981), Color(0xFF7ED9A6)],
        startLabel: l10n.startGame,
        onStart: _startGame,
        settings: const [],
      );
    }


    return Scaffold(
      appBar: AppBar(title: Text(l10n.cryptarithm), backgroundColor: Colors.transparent, elevation: 0, actions: [
        Center(child: Padding(padding: const EdgeInsets.only(right: 16),
          child: Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)))),
      ]),
      body: Container(decoration: _bg(isLight), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: finished ? _gameOver(l10n, theme, isLight, primary) : SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
            Text('${index + 1}/${_puzzles.length}', style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54)),
          ]),
          const SizedBox(height: 16),
          _glass(isLight: isLight, primary: primary, child: Column(children: [
            Text(l10n.cryptarithmHint, textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
            const SizedBox(height: 18),
            _equationRow(p.a, isLight, primary, theme),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('+  ', style: theme.textTheme.headlineMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              _equationRow(p.b, isLight, primary, theme),
            ]),
            const Divider(height: 28),
            _equationRow(p.sum, isLight, primary, theme),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(message, style: TextStyle(color: lastCorrect ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.bold)),
            ]
          ])),
          const SizedBox(height: 18),
          _glass(isLight: isLight, primary: primary, padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.cryptarithmAssign, style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: letters.map((l) {
              final sel = selectedLetter == l;
              final val = assignment[l];
              return GestureDetector(
                onTap: () => setState(() => selectedLetter = l),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: sel ? primary.withOpacity(0.2) : (isLight ? Colors.black.withOpacity(0.04) : Colors.white.withOpacity(0.06)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? primary : primary.withOpacity(0.2), width: sel ? 2 : 1),
                  ),
                  child: Column(children: [
                    Text(l, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: isLight ? Colors.black87 : Colors.white)),
                    const SizedBox(height: 4),
                    Text(val?.toString() ?? '_', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: val == null ? Colors.grey : primary)),
                  ]),
                ),
              );
            }).toList()),
          ])),
          const SizedBox(height: 16),
          _buildDigitPad(isLight, primary),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: _clear, style: OutlinedButton.styleFrom(foregroundColor: primary, side: BorderSide(color: primary.withOpacity(0.4)),
              padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text(l10n.cryptarithmReset))),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(onPressed: () => _check(l10n), style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text(l10n.cryptarithmCheck, style: const TextStyle(fontWeight: FontWeight.bold)))),
          ]),
        ])),
      ))),
    );
  }

  Widget _equationRow(String word, bool isLight, Color primary, ThemeData theme) {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: word.split('').map((c) {
      final v = assignment[c];
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: primary.withOpacity(0.2))),
        child: Column(children: [
          Text(c, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: isLight ? Colors.black87 : Colors.white)),
          Text(v?.toString() ?? '?', style: TextStyle(fontSize: 12, color: primary, fontWeight: FontWeight.bold)),
        ]),
      );
    }).toList());
  }

  Widget _buildDigitPad(bool isLight, Color primary) {
    final used = assignment.values.whereType<int>().toSet();
    return Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: List.generate(10, (d) {
      final isUsed = used.contains(d);
      return SizedBox(width: 56, height: 48,
        child: ElevatedButton(
          onPressed: isUsed ? null : () => _pickDigit(d),
          style: ElevatedButton.styleFrom(
            padding: EdgeInsets.zero,
            backgroundColor: isLight ? Colors.white : AppColors.cardDark,
            foregroundColor: primary,
            disabledBackgroundColor: isLight ? Colors.black12 : Colors.white10,
            disabledForegroundColor: Colors.grey,
            elevation: 0,
            side: BorderSide(color: primary.withOpacity(isUsed ? 0.1 : 0.3)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text('$d', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ),
      );
    }));
  }

  Widget _gameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(padding: const EdgeInsets.all(32), child: Column(children: [
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle), child: Icon(Icons.lock_open, color: primary, size: 64)),
      const SizedBox(height: 24),
      Text(l10n.gameOver, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Text(l10n.finalScorePoints(score), style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
      const SizedBox(height: 32),
      SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(onPressed: () { setState(() { score = 0; lives = 3; finished = false; index = 0; _puzzles.shuffle(Random()); _loadPuzzle(); }); },
        icon: const Icon(Icons.refresh), label: Text(l10n.tryAgain, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))))),
      const SizedBox(height: 12),
      TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.backToMenu)),
    ]));
  }
}
