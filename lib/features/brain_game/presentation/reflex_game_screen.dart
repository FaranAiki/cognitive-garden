import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';
import 'package:cognitivegarden/core/soundfont_service.dart';

enum TapAction { left, right }

class ReflexGameScreen extends StatefulWidget {
  const ReflexGameScreen({super.key});

  @override
  State<ReflexGameScreen> createState() => _ReflexGameScreenState();
}

class FloatingScore {
  final int id;
  final double x;
  final double y;
  FloatingScore(this.id, this.x, this.y);
}

class _ReflexGameScreenState extends State<ReflexGameScreen> with TickerProviderStateMixin {
  int score = 0;
  int timeLeft = 20;
  Timer? gameTimer;
  bool isGameOver = false;
  bool _showSetup = true;
  
  int activeTileIndex = -1;
  TapAction requiredAction = TapAction.left;
  int requiredClicks = 1;

  final int gridCount = 16; // 4x4
  
  final List<FloatingScore> _floaters = [];
  int _floaterIdCounter = 0;
  
  late List<AnimationController> _tapControllers;
  late List<Animation<double>> _tapAnimations;

  // Settings
  bool enableRightClick = false;
  bool enableMultiClick = false;

  bool get isDesktop {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.windows || 
           defaultTargetPlatform == TargetPlatform.macOS || 
           defaultTargetPlatform == TargetPlatform.linux;
  }

  @override
  void initState() {
    super.initState();
    _tapControllers = List.generate(gridCount, (idx) => AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    ));
    _tapAnimations = _tapControllers.map((controller) {
      return Tween<double>(begin: 1.0, end: 0.9).animate(controller);
    }).toList();
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    for (var controller in _tapControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    gameTimer?.cancel();
    gameTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) {
        setState(() {
          if (timeLeft > 0) {
            timeLeft--;
          } else {
            isGameOver = true;
            HighScoreService.instance.saveScore("reflex_tap", score);
            gameTimer?.cancel();
          }
        });
      }
    });
  }

  void _startNewGame() {
    setState(() {
      _showSetup = false;
      score = 0;
      timeLeft = 20;
      isGameOver = false;
      _floaters.clear();
      _nextTile();
    });
    _startTimer();
  }

  void _nextTile() {
    final random = Random();
    int newIndex;
    do {
      newIndex = random.nextInt(gridCount);
    } while (newIndex == activeTileIndex);
    
    TapAction nextAction = TapAction.left;
    if (enableRightClick && isDesktop) {
      nextAction = random.nextBool() ? TapAction.right : TapAction.left;
    }
    
    int nextClicks = 1;
    if (enableMultiClick) {
      nextClicks = random.nextInt(3) + 1;
    }
    
    setState(() {
      activeTileIndex = newIndex;
      requiredAction = nextAction;
      requiredClicks = nextClicks;
    });
  }

  void _onTileTap(int index, BuildContext context, {TapAction action = TapAction.left}) {
    if (isGameOver) return;
    
    _tapControllers[index].forward(from: 0.0);
    
    if (index == activeTileIndex) {
      if (action != requiredAction) {
        // Wrong click type
        setState(() {
          score = max(0, score - 5);
        });
        SoundFontService.instance.playIncorrect();
        return;
      }
      
      setState(() {
        requiredClicks--;
        if (requiredClicks <= 0) {
          score += 10;
          _floaters.add(FloatingScore(_floaterIdCounter++, 40.0, 40.0));
          _nextTile();
          SoundFontService.instance.playCorrect();
        } else {
          SoundFontService.instance.playClick();
        }
      });
    } else {
      // Incorrect tile!
      setState(() {
        score = max(0, score - 5);
      });
      SoundFontService.instance.playIncorrect();
    }
  }

  void _showSettings(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    gameTimer?.cancel();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
            ),
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Text(l10n.gameSettings, style: theme.textTheme.titleLarge),
                ),
                const SizedBox(height: 24),
                
                if (isDesktop)
                  SwitchListTile(
                    title: Text(l10n.enableRightClick),
                    subtitle: Text(l10n.enableRightClickDesc),
                    activeColor: primaryColor,
                    value: enableRightClick,
                    onChanged: (val) {
                      setState(() => enableRightClick = val);
                      setModalState(() {});
                    },
                  ),
                SwitchListTile(
                  title: Text(l10n.enableMultiClick),
                  subtitle: Text(l10n.enableMultiClickDesc),
                  activeColor: primaryColor,
                  value: enableMultiClick,
                  onChanged: (val) {
                    setState(() => enableMultiClick = val);
                    setModalState(() {});
                  },
                ),
                const SizedBox(height: 12),
                Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.ok),
                  ),
                )
              ],
            ),
          ),
        ),
      ),
    ).then((_) {
      if (!isGameOver && timeLeft > 0) {
        _startTimer();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primaryColor = theme.colorScheme.primary;
    if (_showSetup) {
      return GameScaffold.setupScaffold(
        context: context,
        theme: theme,
        isLight: isLight,
        primary: primaryColor,
        title: l10n.reflexGame,
        description: l10n.reflexGameDesc,
        icon: Icons.grid_view_rounded,
        titleGradient: const [Color(0xFF7ED9A6), Color(0xFF8FCFA8)],
        startLabel: l10n.startGame,
        onStart: _startNewGame,
        settings: const [],
      );
    }


    if (isGameOver) {
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.timer_off_outlined, size: 80, color: theme.colorScheme.error),
                  const SizedBox(height: 24),
                  Text(
                    l10n.gameOverReflex(score),
                    style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
                  ElevatedButton.icon(
                    onPressed: _startNewGame,
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.tryAgain),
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reflexGame),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => _showSettings(context),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                l10n.timeLabel(timeLeft),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: timeLeft < 5 ? Colors.redAccent : Colors.orangeAccent,
                ),
              ),
            ),
          )
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                Text(
                  l10n.scoreLabel(score),
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.reflexGameDesc,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodyMedium?.color?.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 32),
                
                // 4x4 Grid of Tiles
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isLight ? Colors.black.withOpacity(0.02) : AppColors.cardDark.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: primaryColor.withOpacity(0.15), width: 1.5),
                    ),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: gridCount,
                      itemBuilder: (context, idx) {
                        final isActive = idx == activeTileIndex;
                        
                        return Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _onTileTap(idx, context, action: TapAction.left),
                            onSecondaryTap: () => _onTileTap(idx, context, action: TapAction.right),
                            child: ScaleTransition(
                            scale: _tapAnimations[idx],
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 100),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? (requiredAction == TapAction.right ? Colors.orangeAccent : primaryColor)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isActive ? Colors.white : primaryColor.withOpacity(0.3),
                                      width: 2,
                                    ),
                                    boxShadow: isActive
                                        ? [
                                            BoxShadow(
                                              color: (requiredAction == TapAction.right ? Colors.orangeAccent : primaryColor).withOpacity(0.8),
                                              blurRadius: 20,
                                              spreadRadius: 2,
                                            )
                                          ]
                                        : [],
                                  ),
                                  child: isActive && (requiredClicks > 1 || requiredAction == TapAction.right)
                                      ? Center(
                                          child: Text(
                                            requiredClicks > 1 ? "$requiredClicks" : (requiredAction == TapAction.right ? "R" : ""),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 28,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                                // Floating text stack overlays
                                ..._floaters.where((f) => isActive).map((floater) {
                                  return TweenAnimationBuilder<double>(
                                    key: ValueKey(floater.id),
                                    tween: Tween<double>(begin: 0.0, end: 1.0),
                                    duration: const Duration(milliseconds: 600),
                                    onEnd: () {
                                      setState(() {
                                        _floaters.removeWhere((f) => f.id == floater.id);
                                      });
                                    },
                                    builder: (context, val, child) {
                                      return Positioned(
                                        left: 0,
                                        right: 0,
                                        top: -30.0 - (val * 40.0),
                                        child: Center(
                                          child: Text(
                                            '+10',
                                            style: theme.textTheme.bodyMedium?.copyWith(
                                              color: Colors.greenAccent.withValues(alpha: 1.0 - val),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
