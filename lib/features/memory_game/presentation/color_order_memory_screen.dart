import 'dart:async';
import 'dart:math';

import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_settings.dart';
import 'package:cognitivegarden/core/soundfont_service.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/game_answer_widgets.dart';
import 'package:flutter/material.dart';

class ColorOrderMemoryScreen extends StatefulWidget {
  const ColorOrderMemoryScreen({super.key});

  @override
  State<ColorOrderMemoryScreen> createState() => _ColorOrderMemoryScreenState();
}

enum _Phase { setup, memorize, recall, feedback, gameOver }

class _NamedColor {
  final String name;
  final Color color;
  const _NamedColor(this.name, this.color);
}

class _ColorOrderMemoryScreenState extends State<ColorOrderMemoryScreen> {
  static const List<_NamedColor> _palette = [
    _NamedColor('Red', Color(0xFFEF4444)),
    _NamedColor('Blue', Color(0xFF3B82F6)),
    _NamedColor('Green', Color(0xFF22C55E)),
    _NamedColor('Yellow', Color(0xFFEAB308)),
    _NamedColor('Purple', Color(0xFFA855F7)),
    _NamedColor('Orange', Color(0xFFF97316)),
    _NamedColor('Pink', Color(0xFFEC4899)),
    _NamedColor('Teal', Color(0xFF14B8A6)),
    _NamedColor('Cyan', Color(0xFF06B6D4)),
  ];

  _Phase phase = _Phase.setup;

  // Settings
  int initialColors = 5;
  double memorizeSeconds = 10.0;
  double recallSeconds = 10.0;
  bool showColorNames = false;

  // Game state
  int score = 0;
  bool _showSetup = true;
  int lives = 3;
  int round = 1;
  int colorCount = 5;

  List<_NamedColor> sequence = []; // index 0 => position 1
  List<_NamedColor> recallQueue = []; // shuffled prompts
  int recallIndex = 0;
  int? selectedNumber; // 1-based
  bool? lastCorrect;
  int? lastCorrectNumber;
  List<int?> answers = []; // per sequence position, filled when that color was asked

  Timer? _timer;
  double timeLeft = 0;
  final Random _rng = Random();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _showSetup = false;
      score = 0;
      lives = 3;
      round = 1;
      colorCount = initialColors.clamp(3, _palette.length).toInt();
      phase = _Phase.memorize;
    });
    _startRound();
  }

  void _startRound({bool newSequence = true}) {
    _showSetup = false;
    _timer?.cancel();
    final count = colorCount.clamp(3, _palette.length).toInt();
    if (newSequence || sequence.isEmpty || sequence.length != count) {
      final pool = List<_NamedColor>.from(_palette)..shuffle(_rng);
      sequence = pool.take(count).toList();
    }
    recallQueue = List<_NamedColor>.from(sequence)..shuffle(_rng);
    recallIndex = 0;
    selectedNumber = null;
    lastCorrect = null;
    lastCorrectNumber = null;
    answers = List<int?>.filled(sequence.length, null);
    timeLeft = memorizeSeconds;
    setState(() {
      phase = _Phase.memorize;
    });
    _startMemorizeTimer();
  }

  void _startMemorizeTimer() {
    _timer?.cancel();
    final end = DateTime.now().add(Duration(milliseconds: (memorizeSeconds * 1000).round()));
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted || phase != _Phase.memorize) {
        t.cancel();
        return;
      }
      final remaining = end.difference(DateTime.now()).inMilliseconds / 1000.0;
      if (remaining <= 0) {
        t.cancel();
        setState(() => timeLeft = 0);
        _goToRecall();
      } else {
        setState(() => timeLeft = remaining);
      }
    });
  }

  void _skipToRecall() {
    if (phase != _Phase.memorize) return;
    _timer?.cancel();
    _goToRecall();
  }

  void _goToRecall() {
    _timer?.cancel();
    setState(() {
      phase = _Phase.recall;
      timeLeft = recallSeconds;
      selectedNumber = null;
      lastCorrect = null;
    });
    _startRecallTimer();
  }

  void _startRecallTimer() {
    _timer?.cancel();
    final end = DateTime.now().add(Duration(milliseconds: (recallSeconds * 1000).round()));
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted || phase != _Phase.recall) {
        t.cancel();
        return;
      }
      final remaining = end.difference(DateTime.now()).inMilliseconds / 1000.0;
      if (remaining <= 0) {
        t.cancel();
        setState(() => timeLeft = 0);
        _onRecallTimeout();
      } else {
        setState(() => timeLeft = remaining);
      }
    });
  }

  void _onRecallTimeout() {
    if (phase != _Phase.recall) return;
    // Treat as wrong for the current prompt.
    final prompt = recallQueue[recallIndex];
    final correctPos = sequence.indexOf(prompt) + 1;
    _resolveAnswer(null, correctPos, timedOut: true);
  }

  void _pickNumber(int number) {
    if (phase != _Phase.recall) return;
    final prompt = recallQueue[recallIndex];
    final correctPos = sequence.indexOf(prompt) + 1;
    _resolveAnswer(number, correctPos, timedOut: false);
  }

  void _resolveAnswer(int? number, int correctPos, {required bool timedOut}) {
    _timer?.cancel();
    final correct = number == correctPos;
    if (correct) {
      SoundFontService.instance.playCorrect();
      score += 10 + round * 2;
    } else {
      SoundFontService.instance.playIncorrect();
      lives--;
    }

    setState(() {
      selectedNumber = number;
      lastCorrect = correct;
      lastCorrectNumber = correctPos;
      answers[correctPos - 1] = correctPos;
      phase = _Phase.feedback;
    });
  }

  void _nextAfterFeedback() {
    if (lives <= 0) {
      HighScoreService.instance.saveScore('color_order_memory', score);
      setState(() => phase = _Phase.gameOver);
      return;
    }

    if (lastCorrect == true) {
      // Advance to next prompt in the same recall phase, or finish round.
      if (recallIndex + 1 < recallQueue.length) {
        setState(() {
          recallIndex++;
          selectedNumber = null;
          lastCorrect = null;
          lastCorrectNumber = null;
          phase = _Phase.recall;
          // Keep remaining recall time? No - spec says "timer ngejawab jg 10 detik (fase recall)".
          // We keep the remaining time for the whole recall phase.
          if (timeLeft <= 0) timeLeft = recallSeconds;
        });
        _resumeRecallTimer();
        return;
      } else {
        // Round complete.
        setState(() {
          round++;
          colorCount = (colorCount + 1).clamp(3, _palette.length).toInt();
        });
        _startRound();
        return;
      }
    } else {
      // Wrong/timeout: retry the same level with a fresh sequence.
      _startRound(newSequence: true);
    }
  }

  void _resumeRecallTimer() {
    _timer?.cancel();
    final end = DateTime.now().add(Duration(milliseconds: (max(0.1, timeLeft) * 1000).round()));
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted || phase != _Phase.recall) {
        t.cancel();
        return;
      }
      final remaining = end.difference(DateTime.now()).inMilliseconds / 1000.0;
      if (remaining <= 0) {
        t.cancel();
        setState(() => timeLeft = 0);
        _onRecallTimeout();
      } else {
        setState(() => timeLeft = remaining);
      }
    });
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
        title: l10n.colorOrderMemory,
        description: l10n.colorOrderMemoryDesc,
        icon: Icons.palette_outlined,
        titleGradient: const [Color(0xFF8B5CF6), Color(0xFF38BDF8)],
        startLabel: l10n.startGame,
        onStart: _start,
        maxWidth: 560,
        howToTitle: l10n.colorOrderMemoryHowToTitle,
        howToBody: l10n.colorOrderMemoryHowTo,
        settings: [
          GameSettingsWidgets.sectionLabel(theme, primary, l10n.startingNumbers(initialColors), icon: Icons.palette),
          GameSettingsWidgets.sliderTile(
            theme: theme, isLight: isLight, primary: primary,
            label: l10n.startingNumbers(initialColors),
            value: initialColors.toDouble(), min: 3, max: 9, divisions: 6,
            displayValue: '$initialColors',
            onChanged: (v) => setState(() => initialColors = v.round()),
          ),
          const SizedBox(height: 8),
          GameSettingsWidgets.sectionLabel(theme, primary, l10n.memorizeTime, icon: Icons.timer_outlined),
          GameSettingsWidgets.sliderTile(
            theme: theme, isLight: isLight, primary: primary,
            label: l10n.memorizeTimeSeconds(memorizeSeconds.toStringAsFixed(0)),
            value: memorizeSeconds, min: 3, max: 30, divisions: 27,
            displayValue: '${memorizeSeconds.toStringAsFixed(0)}s',
            onChanged: (v) => setState(() => memorizeSeconds = v.roundToDouble()),
          ),
          const SizedBox(height: 8),
          GameSettingsWidgets.sliderTile(
            theme: theme, isLight: isLight, primary: primary,
            label: l10n.recallTimeSeconds(recallSeconds.toStringAsFixed(0)),
            value: recallSeconds, min: 3, max: 30, divisions: 27,
            displayValue: '${recallSeconds.toStringAsFixed(0)}s',
            onChanged: (v) => setState(() => recallSeconds = v.roundToDouble()),
          ),
          const SizedBox(height: 8),
          GameSettingsWidgets.switchTile(
            theme: theme, isLight: isLight, primary: primary,
            title: l10n.showColorNames,
            subtitle: l10n.showColorNamesDesc,
            value: showColorNames,
            onChanged: (v) => setState(() => showColorNames = v),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.colorOrderMemory),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (phase != _Phase.setup)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  l10n.scoreLabel(score),
                  style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      body: Container(
        decoration: GameScaffold.background(isLight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _buildPhase(l10n, theme, isLight, primary),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhase(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    switch (phase) {
      case _Phase.setup:
        return _buildSetup(l10n, theme, isLight, primary);
      case _Phase.memorize:
        return _buildMemorize(l10n, theme, isLight, primary);
      case _Phase.recall:
        return _buildRecall(l10n, theme, isLight, primary);
      case _Phase.feedback:
        return _buildFeedback(l10n, theme, isLight, primary);
      case _Phase.gameOver:
        return _buildGameOver(l10n, theme, isLight, primary);
    }
  }

  Widget _buildSetup(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(
      key: const ValueKey('setup'),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [Color(0xFF38BDF8), Color(0xFFA78BFA), Color(0xFFF472B6)],
            ).createShader(b),
            child: Text(
              l10n.colorOrderMemory,
              style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.colorOrderMemoryDesc,
            style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.initialColorsCount(initialColors),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: initialColors.toDouble(),
                  min: 3,
                  max: 9,
                  divisions: 6,
                  label: '$initialColors',
                  activeColor: primary,
                  onChanged: (v) => setState(() => initialColors = v.round()),
                ),
                const SizedBox(height: 8),
                Text(l10n.memorizeTimeSeconds(memorizeSeconds.toStringAsFixed(0)),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: memorizeSeconds,
                  min: 3,
                  max: 30,
                  divisions: 27,
                  label: '${memorizeSeconds.toStringAsFixed(0)}s',
                  activeColor: primary,
                  onChanged: (v) => setState(() => memorizeSeconds = v.roundToDouble()),
                ),
                const SizedBox(height: 8),
                Text(l10n.recallTimeSeconds(recallSeconds.toStringAsFixed(0)),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: recallSeconds,
                  min: 3,
                  max: 30,
                  divisions: 27,
                  label: '${recallSeconds.toStringAsFixed(0)}s',
                  activeColor: primary,
                  onChanged: (v) => setState(() => recallSeconds = v.roundToDouble()),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeColor: primary,
                  title: Text(l10n.showColorNames,
                      style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                  subtitle: Text(l10n.showColorNamesDesc,
                      style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
                  value: showColorNames,
                  onChanged: (v) => setState(() => showColorNames = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.colorOrderMemoryHowToTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
                const SizedBox(height: 8),
                Text(
                  l10n.colorOrderMemoryHowTo,
                  style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black87 : Colors.white70, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(l10n.startGame, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemorize(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final total = memorizeSeconds <= 0 ? 1.0 : memorizeSeconds;
    final progress = (timeLeft / total).clamp(0.0, 1.0);
    return SingleChildScrollView(
      key: const ValueKey('memorize'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _topBar(theme, primary),
          const SizedBox(height: 16),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            child: Column(
              children: [
                Text(l10n.memorizeTheOrder,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(l10n.memorizeTimeLeft(timeLeft.toStringAsFixed(1)),
                    style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: isLight ? Colors.black12 : Colors.white10,
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: List.generate(sequence.length, (i) {
                    final c = sequence[i];
                    return _colorCard(
                      isLight: isLight,
                      color: c.color,
                      label: '${i + 1}',
                      subLabel: showColorNames ? _colorName(l10n, c) : null,
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _skipToRecall,
              icon: const Icon(Icons.skip_next_rounded),
              label: Text(l10n.skipToRecall),
              style: OutlinedButton.styleFrom(
                foregroundColor: primary,
                side: BorderSide(color: primary.withOpacity(0.6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecall(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final prompt = recallQueue[recallIndex];
    final total = recallSeconds <= 0 ? 1.0 : recallSeconds;
    final progress = (timeLeft / total).clamp(0.0, 1.0);
    final options = List<int>.generate(sequence.length, (i) => i + 1);

    return SingleChildScrollView(
      key: const ValueKey('recall'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _topBar(theme, primary),
          const SizedBox(height: 16),
          GameScaffold.glass(
            isLight: isLight,
            primary: prompt.color,
            child: Column(
              children: [
                Text(l10n.whatWasThePosition,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(l10n.recallProgress(recallIndex + 1, recallQueue.length),
                    style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: isLight ? Colors.black12 : Colors.white10,
                    valueColor: AlwaysStoppedAnimation<Color>(prompt.color),
                  ),
                ),
                const SizedBox(height: 6),
                Text(l10n.recallTimeLeft(timeLeft.toStringAsFixed(1)),
                    style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
                const SizedBox(height: 18),
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: prompt.color,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [BoxShadow(color: prompt.color.withOpacity(0.45), blurRadius: 24, offset: const Offset(0, 8))],
                  ),
                ),
                if (showColorNames) ...[
                  const SizedBox(height: 12),
                  Text(_colorName(l10n, prompt),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: prompt.color)),
                  const SizedBox(height: 18),
                ] else
                  const SizedBox(height: 18),
                Text(l10n.pickItsNumber, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                GameChoiceGrid<int>(
                  options: options.map((n) => ChoiceOption<int>(value: n, label: '$n')).toList(),
                  selectedValue: selectedNumber,
                  correctValue: sequence.indexOf(prompt) + 1,
                  showFeedback: selectedNumber != null,
                  onSelected: _pickNumber,
                  columns: options.length <= 4 ? options.length : 5,
                  childAspectRatio: 1.0,
                  spacing: 10,
                  runSpacing: 10,
                  isLight: isLight,
                  primary: prompt.color,
                  disabled: selectedNumber != null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedback(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final prompt = recallQueue[recallIndex];
    final ok = lastCorrect == true;
    final correctPos = lastCorrectNumber ?? (sequence.indexOf(prompt) + 1);

    return SingleChildScrollView(
      key: const ValueKey('feedback'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _topBar(theme, primary),
          const SizedBox(height: 16),
          GameScaffold.glass(
            isLight: isLight,
            primary: ok ? Colors.greenAccent : Colors.redAccent,
            child: Column(
              children: [
                Icon(ok ? Icons.check_circle : Icons.cancel,
                    color: ok ? Colors.greenAccent : Colors.redAccent, size: 56),
                const SizedBox(height: 10),
                Text(ok ? l10n.correct : l10n.wrong,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text(
                  ok
                      ? (showColorNames
                          ? l10n.colorOrderCorrect(_colorName(l10n, prompt), correctPos)
                          : l10n.colorOrderCorrectPosition(correctPos))
                      : (showColorNames
                          ? l10n.colorOrderWrong(_colorName(l10n, prompt), correctPos)
                          : l10n.colorOrderWrongPosition(correctPos)),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: List.generate(sequence.length, (i) {
                    final c = sequence[i];
                    final isTarget = i == correctPos - 1;
                    return Opacity(
                      opacity: isTarget ? 1.0 : 0.55,
                      child: _colorCard(
                        isLight: isLight,
                        color: c.color,
                        label: '${i + 1}',
                        subLabel: showColorNames ? _colorName(l10n, c) : null,
                        compact: true,
                        highlight: isTarget,
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _nextAfterFeedback,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(l10n.next, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(
      key: const ValueKey('gameover'),
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(Icons.palette_outlined, color: primary, size: 64),
          ),
          const SizedBox(height: 24),
          Text(l10n.gameOver, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(l10n.finalScorePoints(score),
              style: theme.textTheme.titleLarge?.copyWith(color: primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: () => setState(() => phase = _Phase.setup),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.tryAgain, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.backToMenu)),
        ],
      ),
    );
  }

  Widget _topBar(ThemeData theme, Color primary) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: List.generate(
            3,
            (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Text(l10n.roundN(round),
              style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _colorCard({
    required bool isLight,
    required Color color,
    required String label,
    String? subLabel,
    bool compact = false,
    bool highlight = false,
  }) {
    final size = compact ? 74.0 : 92.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: highlight ? Colors.white : Colors.white.withOpacity(0.0), width: highlight ? 2 : 0),
            boxShadow: [BoxShadow(color: color.withOpacity(0.35), blurRadius: highlight ? 18 : 10, offset: const Offset(0, 6))],
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: compact ? 24 : 30,
                shadows: const [Shadow(color: Colors.black38, blurRadius: 6)],
              ),
            ),
          ),
        ),
        if (subLabel != null) ...[
          const SizedBox(height: 6),
          Text(
            subLabel,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isLight ? Colors.black54 : Colors.white70),
          ),
        ],
      ],
    );
  }

  String _colorName(AppLocalizations l10n, _NamedColor c) {
    switch (c.name) {
      case 'Red':
        return l10n.red;
      case 'Blue':
        return l10n.blue;
      case 'Green':
        return l10n.green;
      case 'Yellow':
        return l10n.yellow;
      case 'Purple':
        return l10n.purple;
      case 'Orange':
        return l10n.orange;
      case 'Pink':
        return l10n.pink;
      case 'Teal':
        return l10n.teal;
      case 'Cyan':
        return l10n.cyan;
      default:
        return c.name;
    }
  }
}
