import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_answer_widgets.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';

class SpeedMathScreen extends StatefulWidget {
  const SpeedMathScreen({super.key});

  @override
  State<SpeedMathScreen> createState() => _SpeedMathScreenState();
}

enum SpeedMathState {
  setup,
  countdown,
  flashing,
  input,
  result,
  gameOver
}

class _SpeedMathScreenState extends State<SpeedMathScreen> {
  // Settings
  String speedMode = "normal"; // slow, normal, fast, very_fast
  int maxDigits = 2; // 1-digit, 2-digit, 3-digit numbers
  
  // Game Play State
  SpeedMathState gameState = SpeedMathState.setup;
  int currentLevel = 1;
  int score = 0;
  int lives = 3;
  
  List<String> sequence = [];
  int correctResult = 0;
  
  // Flash animation states
  String displayItem = "";
  int flashIndex = 0;
  int countdownVal = 3;
  
  // Input states
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  String? feedbackMessage;
  bool isAnswerCorrect = false;

  int _getSpeedMs() {
    switch (speedMode) {
      case 'slow':
        return 800;
      case 'fast':
        return 300;
      case 'very_fast':
        return 150;
      case 'normal':
      default:
        return 500;
    }
  }

  void _generateLevelSequence() {
    final random = Random();
    sequence.clear();

    // Sequence length starts at 3 and increases with level.
    final length = 3 + (currentLevel - 1);

    // Scale digits with level: start with maxDigits and add 1 digit every 2 levels.
    int levelDigits = maxDigits + (currentLevel - 1) ~/ 2;
    if (levelDigits > 5) levelDigits = 5; // Cap at 5 digits
    if (levelDigits < 1) levelDigits = 1;

    final int minVal = max(1, pow(10, levelDigits - 1).toInt());
    final int maxVal = pow(10, levelDigits).toInt() - 1;

    // Generate first number.
    int runningSum = random.nextInt(maxVal - minVal + 1) + minVal;
    sequence.add(runningSum.toString());

    for (int i = 1; i < length; i++) {
      final bool canSubtract = runningSum > minVal; // keep result >= 0 and within range
      String op = (canSubtract && random.nextBool()) ? "-" : "+";

      int nextNum;
      if (op == "-") {
        final int maxSubtract = min(maxVal, runningSum);
        final int minSubtract = min(minVal, maxSubtract);
        if (maxSubtract < minSubtract || maxSubtract < 1) {
          // Fallback to addition if subtraction is not safely possible.
          op = "+";
          nextNum = minVal + random.nextInt(maxVal - minVal + 1);
          runningSum += nextNum;
        } else {
          nextNum = minSubtract + random.nextInt(maxSubtract - minSubtract + 1);
          runningSum -= nextNum;
        }
      } else {
        nextNum = minVal + random.nextInt(maxVal - minVal + 1);
        runningSum += nextNum;
      }

      sequence.add(op);
      sequence.add(nextNum.toString());
    }

    correctResult = runningSum;
  }

  Timer? _countdownTimer;
  Timer? _flashDelayTimer;
  int _playToken = 0;

  void _cancelTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _flashDelayTimer?.cancel();
    _flashDelayTimer = null;
  }

  void _startSession() {
    setState(() {
      currentLevel = 1;
      score = 0;
      lives = 3;
    });
    _startLevel();
  }

  void _startLevel() {
    _cancelTimers();
    _playToken++;
    _generateLevelSequence();
    _inputController.clear();
    feedbackMessage = null;
    isAnswerCorrect = false;

    setState(() {
      gameState = SpeedMathState.countdown;
      countdownVal = 3;
    });

    // Start countdown
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (countdownVal <= 1) {
        timer.cancel();
        _countdownTimer = null;
        _startFlashing();
        return;
      }
      setState(() {
        countdownVal--;
      });
    });
  }

  void _startFlashing() {
    final token = _playToken;
    setState(() {
      gameState = SpeedMathState.flashing;
      flashIndex = 0;
      displayItem = "";
    });

    _flashNext(token);
  }

  void _flashNext(int token) {
    if (!mounted || token != _playToken || gameState != SpeedMathState.flashing) return;

    if (flashIndex >= sequence.length) {
      // Done flashing, go to input state
      setState(() {
        gameState = SpeedMathState.input;
        displayItem = "?";
      });
      _flashDelayTimer = Timer(const Duration(milliseconds: 100), () {
        if (mounted && token == _playToken) {
          _inputFocusNode.requestFocus();
        }
      });
      return;
    }

    // 1. Show the item
    setState(() {
      displayItem = sequence[flashIndex];
    });

    // 2. Wait for the duration, then clear briefly, then advance.
    _flashDelayTimer = Timer(Duration(milliseconds: _getSpeedMs()), () {
      if (!mounted || token != _playToken || gameState != SpeedMathState.flashing) return;
      setState(() {
        displayItem = "";
      });
      _flashDelayTimer = Timer(const Duration(milliseconds: 100), () {
        if (!mounted || token != _playToken || gameState != SpeedMathState.flashing) return;
        flashIndex++;
        _flashNext(token);
      });
    });
  }

  void _submitAnswer() {
    final l10n = AppLocalizations.of(context)!;
    int? userAns = int.tryParse(_inputController.text);
    if (userAns == null) {
      setState(() {
        feedbackMessage = l10n.pleaseEnterValidNumber;
      });
      return;
    }
    
    bool correct = userAns == correctResult;
    setState(() {
      isAnswerCorrect = correct;
      gameState = SpeedMathState.result;
      if (correct) {
        score += 10 * currentLevel;
        feedbackMessage = l10n.correct;
      } else {
        lives--;
        feedbackMessage = l10n.wrongWithCorrect(correctResult.toString());
      }
    });
  }

  void _nextLevel() {
    if (isAnswerCorrect) {
      currentLevel++;
    }
    if (lives <= 0) {
      _cancelTimers();
      setState(() {
        gameState = SpeedMathState.gameOver;
      });
      HighScoreService.instance.saveScore("speed_math", score);
    } else {
      _startLevel();
    }
  }

  void _onNumpadTap(String key) {
    if (gameState != SpeedMathState.input) return;
    setState(() {
      if (key == "⌫") {
        if (_inputController.text.isNotEmpty) {
          _inputController.text = _inputController.text.substring(0, _inputController.text.length - 1);
        }
      } else if (key == "-") {
        if (_inputController.text.startsWith("-")) {
          _inputController.text = _inputController.text.substring(1);
        } else {
          _inputController.text = "-${_inputController.text}";
        }
      } else {
        _inputController.text += key;
      }
    });
  }

  @override
  void dispose() {
    _cancelTimers();
    _playToken++;
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primaryColor = theme.colorScheme.primary;

    if (gameState == SpeedMathState.gameOver) {
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sentiment_very_dissatisfied, size: 80, color: theme.colorScheme.error),
                  const SizedBox(height: 24),
                  Text(
                    "${l10n.gameOver}\n${l10n.levelLabel(currentLevel.toString())}\n${l10n.finalScorePoints(score)}",
                    style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
                  ElevatedButton.icon(
                    onPressed: () {
                      _cancelTimers();
                      _playToken++;
                      setState(() {
                        lives = 3;
                        score = 0;
                        currentLevel = 1;
                        gameState = SpeedMathState.setup;
                        displayItem = "";
                        feedbackMessage = null;
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.playAgain),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(200, 60),
                      shape: const StadiumBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.backToMenu),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (gameState == SpeedMathState.setup) {
      return GameScaffold.setupScaffold(
        context: context,
        theme: theme,
        isLight: theme.brightness == Brightness.light,
        primary: primaryColor,
        title: l10n.speedMath,
        description: l10n.speedMathInstruction,
        icon: Icons.flash_on,
        titleGradient: const [Color(0xFF7ED9A6), Color(0xFF8FCFA8)],
        startLabel: l10n.startGame,
        onStart: _startSession,
        maxWidth: 560,
        settings: [
          GameSettingsWidgets.sectionLabel(theme, primaryColor, l10n.numberDigits(maxDigits), icon: Icons.onetwothree),
          Slider(
            value: maxDigits.toDouble(), min: 1, max: 3, divisions: 2,
            activeColor: primaryColor,
            label: '$maxDigits',
            onChanged: (v) => setState(() => maxDigits = v.toInt()),
          ),
          const SizedBox(height: 8),
          GameSettingsWidgets.sectionLabel(theme, primaryColor, l10n.flashSpeed, icon: Icons.speed),
          const SizedBox(height: 8),
          GameSettingsWidgets.choiceRow<String>(
            theme: theme, isLight: theme.brightness == Brightness.light, primary: primaryColor,
            values: const ['slow','normal','fast','very_fast'],
            selected: speedMode,
            label: (v) => switch (v) { 'slow' => l10n.speedSlow("0.8"), 'normal' => l10n.speedNormal("0.5"), 'fast' => l10n.speedFast("0.3"), _ => l10n.speedExtreme("0.15") },
            onChanged: (v) => setState(() => speedMode = v),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.speedMath),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
            child: Column(
              children: [
                // Input and Result states
                if (gameState == SpeedMathState.input || gameState == SpeedMathState.result) ...[
                  // Header stats
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(l10n.levelLabel(currentLevel.toString()), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: primaryColor)),
                      Text(l10n.livesLabel(lives, lives), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
                      Text(l10n.scoreLabel(score), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  
                  // Question / Answer block
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(l10n.enterFinalResult, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 16),
                          
                          // Input box (with physical keyboard integration)
                          Container(
                            width: 200,
                            decoration: BoxDecoration(
                              color: isLight ? Colors.black.withOpacity(0.02) : AppColors.cardDark.withOpacity(0.4),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: primaryColor.withOpacity(0.5), width: 2),
                            ),
                            child: TextField(
                              controller: _inputController,
                              focusNode: _inputFocusNode,
                              keyboardType: const TextInputType.numberWithOptions(signed: true),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: primaryColor),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(vertical: 12),
                              ),
                              onSubmitted: (_) {
                                if (gameState == SpeedMathState.input) {
                                  _submitAnswer();
                                }
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          
                          if (feedbackMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: isAnswerCorrect ? Colors.green.withOpacity(0.15) : Colors.redAccent.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isAnswerCorrect ? Colors.green : Colors.redAccent),
                              ),
                              child: Text(
                                feedbackMessage!,
                                style: TextStyle(
                                  color: isAnswerCorrect ? Colors.green : Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ],
                          
                          const SizedBox(height: 24),
                          
                          // Custom numpad
                          if (gameState == SpeedMathState.input) ...[
                            _buildNumpad(),
                          ] else ...[
                            ElevatedButton(
                              onPressed: _nextLevel,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(200, 50),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: Text(isAnswerCorrect ? l10n.nextLevel : l10n.continueLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpeedChip(String speed, String label) {
    bool isSelected = speedMode == speed;
    final primaryColor = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: () => setState(() => speedMode = speed),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? primaryColor : Colors.grey.withOpacity(0.3)),
        ),
        child: Text(
          label.split(" ").first, // Show just the name (Slow, Normal, etc.)
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected ? primaryColor : Colors.grey,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildNumpad() {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return GameNumpad(
      onKeyTap: _onNumpadTap,
      onSubmit: _submitAnswer,
      submitLabel: l10n.submit,
      isLight: theme.brightness == Brightness.light,
      primary: theme.colorScheme.primary,
      showMinus: true,
      enabled: gameState == SpeedMathState.input,
    );
  }
}
