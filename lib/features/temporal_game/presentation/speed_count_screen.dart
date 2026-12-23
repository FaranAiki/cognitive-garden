import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_answer_widgets.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class SpeedCountScreen extends StatefulWidget {
  const SpeedCountScreen({super.key});

  @override
  State<SpeedCountScreen> createState() => _SpeedCountScreenState();
}

enum SpeedCountState { setup, flashing, inputting, feedback, gameOver }

class _SpeedCountScreenState extends State<SpeedCountScreen> with SingleTickerProviderStateMixin {
  SpeedCountState gameState = SpeedCountState.setup;
  int score = 0;
  int level = 1;
  int lives = 3;

  // Settings
  int flashDurationMs = 600;
  String difficulty = 'normal'; // easy, normal, hard

  // Round state
  int correctCount = 0;
  List<Offset> dotPositions = [];
  bool showDots = false;
  int? userAnswer;
  String feedbackMessage = '';
  bool feedbackCorrect = false;

  // Input
  int? selectedAnswer;
  List<int> answerOptions = [];
  Timer? flashTimer;
  late AnimationController _bounceController;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
  }

  @override
  void dispose() {
    flashTimer?.cancel();
    _bounceController.dispose();
    super.dispose();
  }

  int get _flashMs {
    switch (difficulty) {
      case 'easy': return 1000;
      case 'hard': return 350;
      default: return 600;
    }
  }

  int get _dotCount => min(3 + level, 12);

  List<int> _generateOptions(int answer) {
    final opts = <int>{answer};
    final rng = Random();
    // Nearby plausible values so choices are readable/unambiguous.
    final candidates = <int>[
      answer - 1,
      answer + 1,
      answer - 2,
      answer + 2,
      answer - 3,
      answer + 3,
    ].where((v) => v >= 1 && v != answer).toList()
      ..sort((a, b) => (a - answer).abs().compareTo((b - answer).abs()));
    for (final c in candidates) {
      if (opts.length >= 4) break;
      opts.add(c);
    }
    int guard = 0;
    while (opts.length < 4 && guard < 50) {
      guard++;
      final offset = rng.nextInt(5) + 1;
      final v = answer + (rng.nextBool() ? offset : -offset);
      if (v >= 1) opts.add(v);
    }
    final list = opts.toList()..sort(); // ascending = easy to scan
    return list;
  }

  void _startRound() {
    final rng = Random();
    final count = max(1, rng.nextInt(_dotCount) + 1);
    final positions = <Offset>[];

    // Generate non-overlapping dot positions in a 300x300 canvas
    for (int i = 0; i < count; i++) {
      bool placed = false;
      int attempts = 0;
      while (!placed && attempts < 100) {
        final x = rng.nextDouble() * 0.8 + 0.1; // 10%-90%
        final y = rng.nextDouble() * 0.8 + 0.1;
        final newPos = Offset(x, y);
        bool overlaps = positions.any((p) => (p - newPos).distance < 0.18);
        if (!overlaps) {
          positions.add(newPos);
          placed = true;
        }
        attempts++;
      }
      if (!placed) positions.add(Offset(rng.nextDouble(), rng.nextDouble()));
    }

    setState(() {
      gameState = SpeedCountState.flashing;
      correctCount = count;
      dotPositions = positions;
      answerOptions = _generateOptions(count);
      showDots = true;
      selectedAnswer = null;
    });

    flashTimer?.cancel();
    flashTimer = Timer(Duration(milliseconds: _flashMs), () {
      if (!mounted) return;
      setState(() {
        showDots = false;
        gameState = SpeedCountState.inputting;
      });
    });
  }

  void _handleAnswer(int answer) {
    if (gameState != SpeedCountState.inputting) return;
    final correct = answer == correctCount;
    setState(() {
      selectedAnswer = answer;
      gameState = SpeedCountState.feedback;
      feedbackCorrect = correct;
      feedbackMessage = correct
          ? 'Correct! There were $correctCount dots.'
          : 'Wrong! There were $correctCount dots.';
      if (correct) {
        score += level * 10;
        level++;
      } else {
        lives--;
      }
    });

    Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      if (lives <= 0) {
        HighScoreService.instance.saveScore('speed_count', score);
        setState(() => gameState = SpeedCountState.gameOver);
      } else {
        _startRound();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;

    if (gameState == SpeedCountState.gameOver) return _buildGameOver(context, l10n, theme, isLight, primary);
    if (gameState == SpeedCountState.setup) {
      return Scaffold(
        appBar: GameScaffold.appBar(title: l10n.speedCount),
        body: Container(
          decoration: _bgDecoration(isLight),
          child: SafeArea(
            child: GameScaffold.constrained(
              maxWidth: 520,
              child: GameScaffold.setupShell(
                theme: theme,
                isLight: isLight,
                primary: primary,
                title: l10n.speedCount,
                description: l10n.speedCountDesc,
                icon: Icons.visibility,
                titleGradient: const [Color(0xFF7ED9A6), Color(0xFF8FCFA8)],
                startLabel: l10n.startGame,
                onStart: () {
                  setState(() { gameState = SpeedCountState.flashing; });
                  _startRound();
                },
                settings: [
                  GameSettingsWidgets.sectionLabel(theme, primary, l10n.difficulty, icon: Icons.tune),
                  const SizedBox(height: 8),
                  GameSettingsWidgets.choiceRow<String>(
                    theme: theme,
                    isLight: isLight,
                    primary: primary,
                    values: const ['easy', 'normal', 'hard'],
                    selected: difficulty,
                    label: (d) => d == 'easy' ? l10n.speedCountEasy : (d == 'hard' ? l10n.speedCountHard : l10n.speedCountNormal),
                    onChanged: (d) => setState(() => difficulty = d),
                  ),
                  const SizedBox(height: 10),
                  Center(child: Text(l10n.speedCountFlashTime(_flashMs), style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white38))),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return _buildGame(context, l10n, theme, isLight, primary);
  }

  Widget _buildGame(BuildContext context, AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final isFlashing = gameState == SpeedCountState.flashing;
    final isInput = gameState == SpeedCountState.inputting;
    final isFeedback = gameState == SpeedCountState.feedback;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.speedCount),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          Center(child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)),
          )),
        ],
      ),
      body: Container(
        decoration: _bgDecoration(isLight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Lives & level
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                        child: Text(l10n.levelN(level), style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Flash area
                  _buildGlassCard(
                    isLight: isLight, primary: primary,
                    child: Column(
                      children: [
                        Text(
                          isFlashing ? l10n.speedCountWatch : (isFeedback ? (feedbackCorrect ? l10n.correct : l10n.wrong) : l10n.speedCountHowMany),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: isFeedback ? (feedbackCorrect ? Colors.greenAccent : Colors.redAccent) : (isLight ? Colors.black87 : Colors.white),
                          ),
                        ),
                        const SizedBox(height: 16),
                        AspectRatio(
                          aspectRatio: 1,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final size = constraints.maxWidth;
                              return Container(
                                decoration: BoxDecoration(
                                  color: isLight ? Colors.black.withOpacity(0.04) : Colors.white.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: primary.withOpacity(0.2)),
                                ),
                                child: Stack(
                                  children: [
                                    if (showDots || isFeedback)
                                      ...dotPositions.map((pos) {
                                        final dotColor = isFeedback && feedbackCorrect ? Colors.greenAccent : primary;
                                        return Positioned(
                                          left: pos.dx * size - 10,
                                          top: pos.dy * size - 10,
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 200),
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                              boxShadow: [BoxShadow(color: dotColor.withOpacity(0.5), blurRadius: 8, spreadRadius: 2)],
                                            ),
                                          ),
                                        );
                                      }),
                                    if (!showDots && !isFeedback)
                                      Center(
                                        child: Text(
                                          '?',
                                          style: theme.textTheme.displayLarge?.copyWith(
                                            color: isLight ? Colors.black26 : Colors.white24,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Answer buttons
                  if (isInput || isFeedback)
                    GameChoiceGrid<int>(
                      options: answerOptions
                          .map((opt) => ChoiceOption<int>(value: opt, label: '$opt'))
                          .toList(),
                      selectedValue: selectedAnswer,
                      correctValue: correctCount,
                      showFeedback: isFeedback,
                      onSelected: _handleAnswer,
                      columns: 2,
                      childAspectRatio: 2.5,
                      spacing: 12,
                      runSpacing: 12,
                      isLight: isLight,
                      primary: primary,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGameOver(BuildContext context, AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return Scaffold(
      body: Container(
        decoration: _bgDecoration(isLight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle), child: Icon(Icons.visibility, color: primary, size: 64)),
                  const SizedBox(height: 24),
                  Text(l10n.gameOver, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text(l10n.finalScorePoints(score), style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 24),
                  _buildGlassCard(isLight: isLight, primary: primary, child: Column(children: [
                    _statRow('Level $level reached', Icons.trending_up, primary, theme),
                    const SizedBox(height: 8),
                    _statRow('$difficulty mode', Icons.speed, const Color(0xFF8FCFA8), theme),
                  ])),
                  const SizedBox(height: 32),
                  SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(
                    onPressed: () => setState(() { gameState = SpeedCountState.setup; score = 0; level = 1; lives = 3; }),
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.tryAgain, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                  )),
                  const SizedBox(height: 12),
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.backToMenu)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _bgDecoration(bool isLight) => BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.5),
          radius: 1.2,
          colors: isLight ? [AppColors.scaffoldLight, const Color(0xFFDDEFE5)] : [AppColors.surfaceDark, AppColors.scaffoldDark],
        ),
      );

  Widget _buildGlassCard({required bool isLight, required Color primary, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.85) : AppColors.cardDark.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.2), width: 1.5),
        boxShadow: [BoxShadow(color: primary.withOpacity(0.06), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: child,
    );
  }

  Widget _statRow(String label, IconData icon, Color color, ThemeData theme) {
    return Row(children: [
      Icon(icon, color: color, size: 18),
      const SizedBox(width: 10),
      Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }
}
