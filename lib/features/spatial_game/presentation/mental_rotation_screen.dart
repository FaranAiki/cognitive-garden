import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/high_score_service.dart';

class MentalRotationScreen extends StatefulWidget {
  const MentalRotationScreen({super.key});

  @override
  State<MentalRotationScreen> createState() => _MentalRotationScreenState();
}

class _ShapeDef {
  final List<Offset> cells; // normalized grid coords
  const _ShapeDef(this.cells);
}

class _MentalRotationScreenState extends State<MentalRotationScreen> {
  static const List<_ShapeDef> _shapes = [
    _ShapeDef([Offset(0,0),Offset(1,0),Offset(2,0),Offset(2,1)]), // L
    _ShapeDef([Offset(0,0),Offset(1,0),Offset(1,1),Offset(2,1)]), // Z
    _ShapeDef([Offset(0,0),Offset(0,1),Offset(1,1),Offset(2,1)]), // J
    _ShapeDef([Offset(1,0),Offset(0,1),Offset(1,1),Offset(2,1)]), // T
    _ShapeDef([Offset(0,0),Offset(1,0),Offset(0,1),Offset(1,1)]), // O
    _ShapeDef([Offset(0,0),Offset(1,0),Offset(2,0),Offset(1,1)]), // small T
    _ShapeDef([Offset(0,0),Offset(0,1),Offset(0,2),Offset(1,2)]), // tall L
    _ShapeDef([Offset(0,1),Offset(1,1),Offset(2,1),Offset(2,0)]), // gun
  ];

  int score = 0;
  bool _showSetup = true;
  int lives = 3;
  int round = 0;
  late List<Offset> target;
  late List<List<Offset>> options; // 4 options
  late int answerIndex;
  int? selected;
  bool answered = false;
  bool gameOver = false;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  List<Offset> _normalize(List<Offset> pts) {
    final minX = pts.map((p) => p.dx).reduce(min);
    final minY = pts.map((p) => p.dy).reduce(min);
    final n = pts.map((p) => Offset(p.dx - minX, p.dy - minY)).toList();
    n.sort((a,b) { final c = a.dy.compareTo(b.dy); return c != 0 ? c : a.dx.compareTo(b.dx); });
    return n;
  }

  List<Offset> _rotate90(List<Offset> pts) {
    // rotate 90 degrees clockwise: (x,y) -> (y, -x)
    return _normalize(pts.map((p) => Offset(p.dy, -p.dx)).toList());
  }

  List<Offset> _mirror(List<Offset> pts) {
    return _normalize(pts.map((p) => Offset(-p.dx, p.dy)).toList());
  }

  bool _same(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].dx != b[i].dx || a[i].dy != b[i].dy) return false;
    }
    return true;
  }

  List<Offset> _rotateTimes(List<Offset> pts, int times) {
    var r = _normalize(pts);
    for (int i = 0; i < times % 4; i++) { r = _rotate90(r); }
    return r;
  }

  void _startGame() {
    setState(() => _showSetup = false);
    _newRound();
  }

  void _newRound() {
    final rng = Random();
    final base = _normalize(_shapes[rng.nextInt(_shapes.length)].cells);
    final rotTarget = rng.nextInt(4);
    target = _rotateTimes(base, rotTarget);

    // correct answer is same shape rotated differently
    final correctRot = (rotTarget + rng.nextInt(3) + 1) % 4;
    final correct = _rotateTimes(base, correctRot);

    final opts = <List<Offset>>[correct];
    // add mirror distractor
    final mirror = _rotateTimes(_mirror(base), rng.nextInt(4));
    if (!_same(mirror, correct) && !opts.any((o) => _same(o, mirror))) opts.add(mirror);

    // add other distractors (different shapes or mirrors)
    int guard = 0;
    while (opts.length < 4 && guard < 50) {
      guard++;
      final other = _shapes[rng.nextInt(_shapes.length)].cells;
      final cand = _rotateTimes(rng.nextBool() ? other : _mirror(other), rng.nextInt(4));
      // ensure not same as target/correct by shape identity? we want "same shape rotated"
      // A correct option must be a rotation of base. Distractors should NOT be rotations of base.
      final isRotOfBase = [0,1,2,3].any((r) => _same(cand, _rotateTimes(base, r)));
      if (!isRotOfBase && !opts.any((o) => _same(o, cand))) {
        opts.add(cand);
      } else if (opts.length < 4 && guard > 30) {
        // fallback: use mirror rotations that aren't equal to base rotations
        final m = _rotateTimes(_mirror(base), rng.nextInt(4));
        final isR = [0,1,2,3].any((r) => _same(m, _rotateTimes(base, r)));
        if (!isR && !opts.any((o) => _same(o, m))) opts.add(m);
      }
    }
    // if still short, fill with different shapes
    while (opts.length < 4) {
      final other = _shapes[rng.nextInt(_shapes.length)].cells;
      final cand = _rotateTimes(other, rng.nextInt(4));
      final isRotOfBase = [0,1,2,3].any((r) => _same(cand, _rotateTimes(base, r)));
      if (!isRotOfBase && !opts.any((o) => _same(o, cand))) opts.add(cand);
      else {
        opts.add(_normalize([const Offset(0,0), const Offset(1,0), const Offset(2,0), const Offset(3,0)]));
        break;
      }
    }

    opts.shuffle(rng);
    answerIndex = opts.indexWhere((o) => [0,1,2,3].any((r) => _same(o, _rotateTimes(base, r))));
    if (answerIndex == -1) { answerIndex = 0; opts[0] = correct; }
    options = opts;
    selected = null;
    answered = false;
  }

  void _pick(int i) {
    if (answered || gameOver) return;
    final correct = i == answerIndex;
    setState(() {
      selected = i;
      answered = true;
      if (correct) { score += 15; round++; } else { lives--; }
    });
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('mental_rotation', score);
        setState(() => gameOver = true);
      } else {
        setState(_newRound);
      }
    });
  }

  BoxDecoration _bg(bool isLight) => GameScaffold.background(isLight);

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return GameScaffold.glass(isLight: isLight, primary: primary, child: child, padding: padding ?? const EdgeInsets.all(16));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;

    if (_showSetup) {
      return GameScaffold.setupScaffold(
        context: context,
        theme: theme,
        isLight: isLight,
        primary: primary,
        title: l10n.mentalRotation,
        description: l10n.mentalRotationPrompt,
        icon: Icons.rotate_right,
        titleGradient: const [Color(0xFF8FCFA8), Color(0xFF2E7D5B)],
        startLabel: l10n.startGame,
        onStart: _startGame,
        maxWidth: 440,
      );
    }

    return Scaffold(
      appBar: GameScaffold.appBar(
        title: l10n.mentalRotation,
        onSettings: () => setState(() { _showSetup = true; gameOver = false; lives = 3; score = 0; round = 0; }),
        actions: [GameScaffold.scoreAction(context: context, primary: primary, text: l10n.scoreLabel(score))],
      ),
      body: Container(decoration: _bg(isLight), child: SafeArea(child: GameScaffold.constrained(maxWidth: 440,
        child: gameOver ? _gameOver(l10n, theme, isLight, primary) : SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
            Text(l10n.roundLabel(round + 1, round + 1), style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54)),
          ]),
          const SizedBox(height: 16),
          Text(l10n.mentalRotationPrompt, textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: isLight ? Colors.black87 : Colors.white)),
          const SizedBox(height: 14),
          _glass(isLight: isLight, primary: primary, child: Column(children: [
            Text(l10n.targetLabel, style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Center(child: _shapeWidget(target, 28, primary)),
          ])),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.1,
            ),
            itemCount: 4,
            itemBuilder: (context, i) {
              final isAns = i == answerIndex;
              final isSel = selected == i;
              Color border = primary.withOpacity(0.25);
              Color bg = isLight ? Colors.white : AppColors.cardDark.withOpacity(0.6);
              if (answered && isAns) {
                border = Colors.greenAccent;
                bg = Colors.greenAccent.withOpacity(0.12);
              } else if (answered && isSel && !isAns) {
                border = Colors.redAccent;
                bg = Colors.redAccent.withOpacity(0.12);
              }
              return GestureDetector(
                onTap: () => _pick(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border, width: 1.5),
                  ),
                  child: Center(child: _shapeWidget(options[i], 22, isLight ? AppColors.surfaceDark : Colors.white)),
                ),
              );
            },
          ),
        ]),
      )))),
    );
  }

  Widget _shapeWidget(List<Offset> cells, double cellSize, Color color) {
    final norm = _normalize(cells);
    final maxX = norm.map((p) => p.dx).reduce(max).toInt();
    final maxY = norm.map((p) => p.dy).reduce(max).toInt();
    final w = (maxX + 1) * cellSize;
    final h = (maxY + 1) * cellSize;
    return SizedBox(width: w, height: h, child: Stack(children: norm.map((p) {
      return Positioned(left: p.dx * cellSize, top: p.dy * cellSize,
        child: Container(width: cellSize - 3, height: cellSize - 3,
          decoration: BoxDecoration(color: color.withOpacity(0.85), borderRadius: BorderRadius.circular(6),
            boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 4)])));
    }).toList()));
  }

  Widget _gameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return GameScaffold.gameOverShell(
      theme: theme,
      isLight: isLight,
      primary: primary,
      icon: Icons.rotate_right,
      gameOverLabel: l10n.gameOver,
      scoreLabel: l10n.finalScorePoints(score),
      tryAgainLabel: l10n.tryAgain,
      backLabel: l10n.backToMenu,
      onTryAgain: () { setState(() { score = 0; lives = 3; round = 0; gameOver = false; _newRound(); }); },
      onBack: () => Navigator.pop(context),
    );
  }
}
