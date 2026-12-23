import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class PatternMatrixScreen extends StatefulWidget {
  const PatternMatrixScreen({super.key});

  @override
  State<PatternMatrixScreen> createState() => _PatternMatrixScreenState();
}

enum _Shape { circle, square, triangle, diamond, plus, star }

class _Cell {
  final _Shape shape;
  final Color color;
  final int count; // 1-3
  const _Cell(this.shape, this.color, this.count);
}

class _Puzzle {
  final List<_Cell?> grid; // 9 cells, index 8 is null (missing)
  final List<_Cell> options; // 4 options
  final int answerIndex;
  const _Puzzle(this.grid, this.options, this.answerIndex);
}

class _PatternMatrixScreenState extends State<PatternMatrixScreen> {
  static const _colors = [Color(0xFF7ED9A6), Color(0xFFE8A87C), Color(0xFFFACC15), Color(0xFF34D399)];

  int score = 0;
  bool _showSetup = true;
  int lives = 3;
  int round = 0;
  late _Puzzle puzzle;
  int? selected;
  bool answered = false;

  @override
  void initState() {
    super.initState();
    puzzle = _generate();
  }

  _Puzzle _generate() {
    final rng = Random();
    final shapes = List<_Shape>.from(_Shape.values)..shuffle(rng);
    final colors = List<Color>.from(_colors)..shuffle(rng);

    // Rule types: 0 shape progresses by row, 1 color progresses by row, 2 count progresses by row
    final rule = rng.nextInt(3);
    final List<_Cell> cells = [];

    for (int r = 0; r < 3; r++) {
      for (int c = 0; c < 3; c++) {
        final shape = rule == 0 ? shapes[(r + c) % shapes.length] : shapes[r % shapes.length];
        final color = rule == 1 ? colors[(r + c) % colors.length] : colors[c % colors.length];
        final count = rule == 2 ? ((r + c) % 3) + 1 : ((c % 3) + 1);
        cells.add(_Cell(shape, color, count));
      }
    }

    final answer = cells[8];
    // Build options
    final opts = <_Cell>[answer];
    while (opts.length < 4) {
      final s = shapes[rng.nextInt(shapes.length)];
      final col = colors[rng.nextInt(colors.length)];
      final cnt = rng.nextInt(3) + 1;
      final cand = _Cell(s, col, cnt);
      if (!_same(cand, answer) && !opts.any((o) => _same(o, cand))) {
        opts.add(cand);
      }
    }
    opts.shuffle(rng);
    final ansIdx = opts.indexWhere((o) => _same(o, answer));

    final grid = List<_Cell?>.from(cells);
    grid[8] = null;
    return _Puzzle(grid, opts, ansIdx);
  }

  bool _same(_Cell a, _Cell b) => a.shape == b.shape && a.color == b.color && a.count == b.count;

  void _pick(int i) {
    if (answered) return;
    final correct = i == puzzle.answerIndex;
    setState(() {
      selected = i;
      answered = true;
      if (correct) {
        score += 20;
        round++;
      } else {
        lives--;
      }
    });
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('pattern_matrix', score);
        _showGameOver();
      } else {
        setState(() {
          puzzle = _generate();
          selected = null;
          answered = false;
        });
      }
    });
  }

  bool _gameOver = false;

  void _startGame(){ setState(()=>_showSetup=false); _showGameOver(); }

  void _showGameOver() {
    setState(() => _gameOver = true);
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
        title: l10n.patternMatrix,
        description: l10n.patternMatrixDesc,
        icon: Icons.grid_on,
        titleGradient: const [Color(0xFF7ED9A6), Color(0xFF8FCFA8)],
        startLabel: l10n.startGame,
        onStart: _startGame,
        settings: const [],
      );
    }


    return Scaffold(
      appBar: AppBar(title: Text(l10n.patternMatrix), backgroundColor: Colors.transparent, elevation: 0, actions: [
        Center(child: Padding(padding: const EdgeInsets.only(right: 16),
          child: Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)))),
      ]),
      body: Container(
        decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.4), radius: 1.4,
          colors: isLight ? [AppColors.scaffoldLight, const Color(0xFFDDEFE5)] : [AppColors.surfaceDark, AppColors.scaffoldDark])),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
              Text(l10n.patternMatrixPick, style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
            ]),
            const SizedBox(height: 16),
            _glass(isLight: isLight, primary: primary, child: AspectRatio(aspectRatio: 1, child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemCount: 9,
              itemBuilder: (context, i) {
                final cell = puzzle.grid[i];
                final isMissing = cell == null;
                return Container(
                  decoration: BoxDecoration(
                    color: isLight ? Colors.black.withOpacity(0.04) : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: isMissing ? primary : primary.withOpacity(0.15), width: isMissing ? 2 : 1),
                  ),
                  child: isMissing
                      ? Center(child: Text('?', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: primary)))
                      : Center(child: _buildCell(cell, 28)),
                );
              },
            ))),
            const SizedBox(height: 20),
            Text(l10n.patternMatrixPick, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: isLight ? Colors.black87 : Colors.white)),
            const SizedBox(height: 12),
            Row(children: List.generate(4, (i) {
              final opt = puzzle.options[i];
              final isAns = i == puzzle.answerIndex;
              final isSel = selected == i;
              Color border = primary.withOpacity(0.25);
              Color bg = isLight ? Colors.white : AppColors.cardDark.withOpacity(0.6);
              if (answered && isAns) { border = Colors.greenAccent; bg = Colors.greenAccent.withOpacity(0.15); }
              else if (answered && isSel && !isAns) { border = Colors.redAccent; bg = Colors.redAccent.withOpacity(0.15); }
              return Expanded(child: GestureDetector(
                onTap: () => _pick(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: border, width: 1.5)),
                  child: Center(child: _buildCell(opt, 22)),
                ),
              ));
            })),
            if (answered) ...[
              const SizedBox(height: 16),
              Text(selected == puzzle.answerIndex ? l10n.patternMatrixCorrect : l10n.patternMatrixWrong,
                style: TextStyle(fontWeight: FontWeight.bold, color: selected == puzzle.answerIndex ? Colors.greenAccent : Colors.redAccent)),
            ],
          ]),
        ))),
      ),
    );
  }

  Widget _glass({required bool isLight, required Color primary, required Widget child}) {
    return Container(width: double.infinity, padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: isLight ? Colors.white.withOpacity(0.9) : AppColors.cardDark.withOpacity(0.6),
        borderRadius: BorderRadius.circular(20), border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))]),
      child: child);
  }

  Widget _buildCell(_Cell cell, double size) {
    return Wrap(spacing: 4, runSpacing: 4, alignment: WrapAlignment.center, children: List.generate(cell.count, (_) {
      return Icon(_iconFor(cell.shape), color: cell.color, size: size);
    }));
  }

  IconData _iconFor(_Shape s) {
    switch (s) {
      case _Shape.circle: return Icons.circle;
      case _Shape.square: return Icons.square;
      case _Shape.triangle: return Icons.change_history;
      case _Shape.diamond: return Icons.diamond_outlined;
      case _Shape.plus: return Icons.add;
      case _Shape.star: return Icons.star;
    }
  }
}
