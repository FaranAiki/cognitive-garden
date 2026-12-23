import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../features/brain_game/presentation/abacus_screen.dart';
import '../features/brain_game/presentation/anagram_screen.dart';
import '../features/brain_game/presentation/base_decoder_screen.dart';
import '../features/brain_game/presentation/game_24_screen.dart';
import '../features/brain_game/presentation/n_back_screen.dart';
import '../features/brain_game/presentation/operator_game_screen.dart';
import '../features/brain_game/presentation/pattern_matrix_screen.dart';
import '../features/brain_game/presentation/prime_factor_screen.dart';
import '../features/brain_game/presentation/reflex_game_screen.dart';
import '../features/brain_game/presentation/schulte_game_screen.dart';
import '../features/brain_game/presentation/speed_math_screen.dart';
import '../features/brain_game/presentation/stroop_game_screen.dart';
import '../features/brain_game/presentation/stroop_arithmetic_screen.dart';
import '../features/brain_game/presentation/target_sum_screen.dart';
import '../features/brain_game/presentation/typing_sprint_screen.dart';
import '../features/color_game/presentation/color_game_screen.dart';
import '../features/color_game/presentation/gradient_sort_screen.dart';
import '../features/color_game/presentation/odd_one_out_screen.dart';
import '../features/memory_game/presentation/chimp_game_screen.dart';
import '../features/memory_game/presentation/color_memory_screen.dart';
import '../features/memory_game/presentation/color_order_memory_screen.dart';
import '../features/memory_game/presentation/digit_span_screen.dart';
import '../features/memory_game/presentation/memory_cards_screen.dart';
import '../features/memory_game/presentation/memory_sequence_screen.dart';
import '../features/memory_game/presentation/moving_cups_screen.dart';
import '../features/memory_game/presentation/simon_says_screen.dart';
import '../features/memory_game/presentation/word_memory_screen.dart';
import '../features/numerical_game/presentation/arithmetic_chain_screen.dart';
import '../features/numerical_game/presentation/arithmetic_threads_screen.dart';
import '../features/numerical_game/presentation/cryptarithm_screen.dart';
import '../features/numerical_game/presentation/disco_math_screen.dart';
import '../features/numerical_game/presentation/flash_anzan_screen.dart';
import '../features/numerical_game/presentation/number_series_screen.dart';
import '../features/sound_game/presentation/interval_game_screen.dart';
import '../features/sound_game/presentation/sound_game_screen.dart';
import '../features/spatial_game/presentation/dice_game_screen.dart';
import '../features/spatial_game/presentation/maze_game_screen.dart';
import '../features/spatial_game/presentation/mental_rotation_screen.dart';
import '../features/spatial_game/presentation/pattern_fold_screen.dart';
import '../features/spatial_game/presentation/shadow_matching_screen.dart';
import '../features/spatial_game/presentation/spatial_iq_screen.dart';
import '../features/temporal_game/presentation/reaction_time_screen.dart';
import '../features/temporal_game/presentation/rhythm_sync_screen.dart';
import '../features/temporal_game/presentation/speed_count_screen.dart';
import '../features/temporal_game/presentation/time_estimator_screen.dart';

enum GameCategory { visual, audio, brain, numerical, memory, spatial, temporal }

extension GameCategoryX on GameCategory {
  String label(AppLocalizations l10n) {
    switch (this) {
      case GameCategory.visual:
        return l10n.visualGames;
      case GameCategory.audio:
        return l10n.audioGames;
      case GameCategory.brain:
        return l10n.brainGames;
      case GameCategory.numerical:
        return l10n.numericalGames;
      case GameCategory.memory:
        return l10n.memoryGames;
      case GameCategory.spatial:
        return l10n.spatialGames;
      case GameCategory.temporal:
        return l10n.temporalGames;
    }
  }
}

class GameDef {
  final String id;
  final String? scoreId;
  final GameCategory category;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) subtitle;
  final IconData icon;
  final List<Color> gradient;
  final Widget Function() builder;

  const GameDef({
    required this.id,
    this.scoreId,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.builder,
  });
}

final List<GameDef> kGameRegistry = <GameDef>[
  // Visual
  GameDef(
    id: 'color_rgb',
    scoreId: 'color_rgb',
    category: GameCategory.visual,
    title: (l) => l.tebakHexRgb,
    subtitle: (l) => l.pointDiffSystem,
    icon: Icons.palette_outlined,
    gradient: const [Color(0xFF4CAF7D), Color(0xFF2E7D5B)],
    builder: () => const ColorGameScreen(mode: ColorGameMode.rgb),
  ),
  GameDef(
    id: 'color_cmyk',
    scoreId: 'color_cmyk',
    category: GameCategory.visual,
    title: (l) => l.tebakHexCmyk,
    subtitle: (l) => l.cmykChallenge,
    icon: Icons.color_lens_outlined,
    gradient: const [Color(0xFF5FBF8F), Color(0xFF4F9F76)],
    builder: () => const ColorGameScreen(mode: ColorGameMode.cmyk),
  ),
  GameDef(
    id: 'color_ryb',
    scoreId: 'color_ryb',
    category: GameCategory.visual,
    title: (l) => l.tebakHexRyb,
    subtitle: (l) => l.rybChallenge,
    icon: Icons.invert_colors_outlined,
    gradient: const [Color(0xFFEF4444), Color(0xFF5FAE7D)],
    builder: () => const ColorGameScreen(mode: ColorGameMode.ryb),
  ),
  GameDef(
    id: 'gradient_sort',
    scoreId: 'gradient_sort',
    category: GameCategory.visual,
    title: (l) => l.gradientSort,
    subtitle: (l) => l.gradientSortDesc,
    icon: Icons.filter_hdr_outlined,
    gradient: const [Color(0xFF6FBE8A), Color(0xFF3F8F6B)],
    builder: () => const GradientSortScreen(),
  ),
  GameDef(
    id: 'odd_one_out',
    scoreId: 'odd_one_out',
    category: GameCategory.visual,
    title: (l) => l.oddOneOut,
    subtitle: (l) => l.oddOneOutDesc,
    icon: Icons.grain_outlined,
    gradient: const [Color(0xFF7FBF9A), Color(0xFF8FCFA8)],
    builder: () => const OddOneOutScreen(),
  ),

  // Audio
  GameDef(
    id: 'perfect_pitch',
    scoreId: 'perfect_pitch',
    category: GameCategory.audio,
    title: (l) => l.perfectPitch,
    subtitle: (l) => l.trainMusicPitch,
    icon: Icons.music_note_outlined,
    gradient: const [Color(0xFF8FCFA8), Color(0xFF3F8F6B)],
    builder: () => const SoundGameScreen(),
  ),
  GameDef(
    id: 'sound_interval',
    scoreId: 'sound_interval',
    category: GameCategory.audio,
    title: (l) => l.soundIntervalGame,
    subtitle: (l) => l.soundIntervalGameDesc,
    icon: Icons.graphic_eq_outlined,
    gradient: const [Color(0xFF7FBF9A), Color(0xFF6FBE8A)],
    builder: () => const IntervalGameScreen(),
  ),

  // Brain

  GameDef(
    id: 'stroop_arithmetic',
    scoreId: 'stroop_arithmetic',
    category: GameCategory.brain,
    title: (l) => l.stroopArithmetic,
    subtitle: (l) => l.stroopArithmeticDesc,
    icon: Icons.calculate,
    gradient: const [Color(0xFFF43F5E), Color(0xFF6FBE8A)],
    builder: () => const StroopArithmeticScreen(),
  ),
  GameDef(
    id: 'brain_reflex',
    scoreId: 'brain_reflex',
    category: GameCategory.brain,
    title: (l) => l.brainReflex,
    subtitle: (l) => l.stroopTestDesc,
    icon: Icons.psychology_outlined,
    gradient: const [Color(0xFF8ED9B0), Color(0xFF3E8F6A)],
    builder: () => const StroopGameScreen(),
  ),
  GameDef(
    id: 'reflex_tap',
    scoreId: 'reflex_tap',
    category: GameCategory.brain,
    title: (l) => l.reflexGame,
    subtitle: (l) => l.reflexGameDesc,
    icon: Icons.touch_app_outlined,
    gradient: const [Color(0xFFFACC15), Color(0xFFD97706)],
    builder: () => const ReflexGameScreen(),
  ),
  GameDef(
    id: 'schulte_focus',
    scoreId: 'schulte_focus',
    category: GameCategory.brain,
    title: (l) => l.schulteGame,
    subtitle: (l) => l.schulteGameDesc,
    icon: Icons.filter_9_plus_outlined,
    gradient: const [Color(0xFFFB923C), Color(0xFFEA580C)],
    builder: () => const SchulteGameScreen(),
  ),
  GameDef(
    id: 'n_back',
    scoreId: 'n_back',
    category: GameCategory.brain,
    title: (l) => l.nBack,
    subtitle: (l) => l.nBackDesc,
    icon: Icons.grid_view_outlined,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF2E7D5B)],
    builder: () => const NBackScreen(),
  ),
  GameDef(
    id: 'typing_sprint',
    scoreId: 'typing_sprint',
    category: GameCategory.brain,
    title: (l) => l.typingSprint,
    subtitle: (l) => l.typingSprintDesc,
    icon: Icons.keyboard_outlined,
    gradient: const [Color(0xFF8ED9B0), Color(0xFF4F9F76)],
    builder: () => const TypingSprintScreen(),
  ),
  GameDef(
    id: 'target_sum',
    scoreId: 'target_sum',
    category: GameCategory.brain,
    title: (l) => l.targetSum,
    subtitle: (l) => l.targetSumDesc,
    icon: Icons.functions,
    gradient: const [Color(0xFF6FBE8A), Color(0xFF3F8F6B)],
    builder: () => const TargetSumScreen(),
  ),
  GameDef(
    id: 'pattern_matrix',
    scoreId: 'pattern_matrix',
    category: GameCategory.brain,
    title: (l) => l.patternMatrix,
    subtitle: (l) => l.patternMatrixDesc,
    icon: Icons.apps,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF4F9F76)],
    builder: () => const PatternMatrixScreen(),
  ),
  GameDef(
    id: 'anagram',
    scoreId: 'anagram',
    category: GameCategory.brain,
    title: (l) => l.anagram,
    subtitle: (l) => l.anagramDesc,
    icon: Icons.text_fields,
    gradient: const [Color(0xFFFB7185), Color(0xFFE11D48)],
    builder: () => const AnagramScreen(),
  ),

  // Numerical
  GameDef(
    id: 'abacus_game',
    scoreId: 'abacus_game',
    category: GameCategory.numerical,
    title: (l) => l.abacusGame,
    subtitle: (l) => l.abacusGameDesc,
    icon: Icons.calculate_outlined,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF2E7D5B)],
    builder: () => const AbacusScreen(),
  ),
  GameDef(
    id: 'operator_rush',
    scoreId: 'operator_rush',
    category: GameCategory.numerical,
    title: (l) => l.operatorGame,
    subtitle: (l) => l.operatorGameDesc,
    icon: Icons.calculate_outlined,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF2E7D5B)],
    builder: () => const OperatorGameScreen(),
  ),
  GameDef(
    id: 'game_24',
    scoreId: 'game_24',
    category: GameCategory.numerical,
    title: (l) => l.game24,
    subtitle: (l) => l.game24Desc,
    icon: Icons.filter_4,
    gradient: const [Color(0xFF8FCFA8), Color(0xFF3F8F6B)],
    builder: () => const Game24Screen(),
  ),
  GameDef(
    id: 'speed_math',
    scoreId: 'speed_math',
    category: GameCategory.numerical,
    title: (l) => l.speedMath,
    subtitle: (l) => l.speedMathDesc,
    icon: Icons.flash_on_outlined,
    gradient: const [Color(0xFFFACC15), Color(0xFFD97706)],
    builder: () => const SpeedMathScreen(),
  ),
  GameDef(
    id: 'base_decoder',
    scoreId: 'base_decoder',
    category: GameCategory.numerical,
    title: (l) => l.baseDecoder,
    subtitle: (l) => l.baseDecoderDesc,
    icon: Icons.code_outlined,
    gradient: const [Color(0xFF8FCFA8), Color(0xFF3F8F6B)],
    builder: () => const BaseDecoderScreen(),
  ),
  GameDef(
    id: 'prime_factor',
    scoreId: 'prime_factor',
    category: GameCategory.numerical,
    title: (l) => l.primeFactor,
    subtitle: (l) => l.primeFactorDesc,
    icon: Icons.calculate_outlined,
    gradient: const [Color(0xFF8ED9B0), Color(0xFF3E8F6A)],
    builder: () => const PrimeFactorScreen(),
  ),
  GameDef(
    id: 'flash_anzan',
    scoreId: 'flash_anzan',
    category: GameCategory.numerical,
    title: (l) => l.flashAnzan,
    subtitle: (l) => l.flashAnzanDesc,
    icon: Icons.bolt,
    gradient: const [Color(0xFFFACC15), Color(0xFFF97316)],
    builder: () => const FlashAnzanScreen(),
  ),
  GameDef(
    id: 'number_series',
    scoreId: 'number_series',
    category: GameCategory.numerical,
    title: (l) => l.numberSeries,
    subtitle: (l) => l.numberSeriesDesc,
    icon: Icons.timeline,
    gradient: const [Color(0xFF34D399), Color(0xFF059669)],
    builder: () => const NumberSeriesScreen(),
  ),
  GameDef(
    id: 'cryptarithm',
    scoreId: 'cryptarithm',
    category: GameCategory.numerical,
    title: (l) => l.cryptarithm,
    subtitle: (l) => l.cryptarithmDesc,
    icon: Icons.lock_open,
    gradient: const [Color(0xFF9FD7A5), Color(0xFF5FAE7D)],
    builder: () => const CryptarithmScreen(),
  ),
  GameDef(
    id: 'disco_math',
    scoreId: 'disco_math',
    category: GameCategory.numerical,
    title: (l) => l.discoMath,
    subtitle: (l) => l.discoMathDesc,
    icon: Icons.music_note_outlined,
    gradient: const [Color(0xFFE879F9), Color(0xFF5FAE7D)],
    builder: () => const DiscoMathScreen(),
  ),
  GameDef(
    id: 'arithmetic_chain',
    scoreId: 'arithmetic_chain',
    category: GameCategory.numerical,
    title: (l) => l.arithmeticChain,
    subtitle: (l) => l.arithmeticChainDesc,
    icon: Icons.link,
    gradient: const [Color(0xFFF97316), Color(0xFFEA580C)],
    builder: () => const ArithmeticChainScreen(),
  ),

  GameDef(
    id: 'arithmetic_threads',
    scoreId: 'arithmetic_threads',
    category: GameCategory.numerical,
    title: (l) => l.arithmeticThreads,
    subtitle: (l) => l.arithmeticThreadsDesc,
    icon: Icons.account_tree_outlined,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF5FAE7D)],
    builder: () => const ArithmeticThreadsScreen(),
  ),

  // Memory
  GameDef(
    id: 'memory_sequence',
    scoreId: 'memory_sequence',
    category: GameCategory.memory,
    title: (l) => l.memorySequence,
    subtitle: (l) => l.memorySequenceDesc,
    icon: Icons.memory,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF2E7D5B)],
    builder: () => const MemorySequenceScreen(),
  ),
  GameDef(
    id: 'chimp_memory',
    scoreId: 'chimp_memory',
    category: GameCategory.memory,
    title: (l) => l.chimpGame,
    subtitle: (l) => l.chimpGameDesc,
    icon: Icons.psychology,
    gradient: const [Color(0xFF8FCFA8), Color(0xFF3F8F6B)],
    builder: () => const ChimpGameScreen(),
  ),
  GameDef(
    id: 'color_order_memory',
    scoreId: 'color_order_memory',
    category: GameCategory.memory,
    title: (l) => l.colorOrderMemory,
    subtitle: (l) => l.colorOrderMemoryDesc,
    icon: Icons.format_list_numbered_rounded,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF9FD7A5)],
    builder: () => const ColorOrderMemoryScreen(),
  ),
  GameDef(
    id: 'color_memory',
    scoreId: 'color_memory',
    category: GameCategory.memory,
    title: (l) => l.colorMemory,
    subtitle: (l) => l.colorMemoryDesc,
    icon: Icons.brightness_high_outlined,
    gradient: const [Color(0xFF4CAF7D), Color(0xFF10B981)],
    builder: () => const ColorMemoryScreen(),
  ),
  GameDef(
    id: 'word_memory',
    scoreId: 'word_memory',
    category: GameCategory.memory,
    title: (l) => l.wordMemory,
    subtitle: (l) => l.wordMemoryDesc,
    icon: Icons.menu_book_outlined,
    gradient: const [Color(0xFF10B981), Color(0xFF059669)],
    builder: () => const WordMemoryScreen(),
  ),
  GameDef(
    id: 'moving_cups',
    scoreId: 'moving_cups',
    category: GameCategory.memory,
    title: (l) => l.movingCups,
    subtitle: (l) => l.movingCupsDesc,
    icon: Icons.remove_red_eye_outlined,
    gradient: const [Color(0xFFEF4444), Color(0xFFB91C1C)],
    builder: () => const MovingCupsScreen(),
  ),
  GameDef(
    id: 'simon_says',
    scoreId: 'simon_says',
    category: GameCategory.memory,
    title: (l) => l.simonSays,
    subtitle: (l) => l.simonSaysDesc,
    icon: Icons.touch_app,
    gradient: const [Color(0xFFF59E0B), Color(0xFFD97706)],
    builder: () => const SimonSaysScreen(),
  ),
  GameDef(
    id: 'digit_span',
    scoreId: 'digit_span',
    category: GameCategory.memory,
    title: (l) => l.digitSpan,
    subtitle: (l) => l.digitSpanDesc,
    icon: Icons.pin_outlined,
    gradient: const [Color(0xFF7ED9A6), Color(0xFF5FAE7D)],
    builder: () => const DigitSpanScreen(),
  ),
  GameDef(
    id: 'memory_cards',
    scoreId: 'memory_cards',
    category: GameCategory.memory,
    title: (l) => l.memoryCards,
    subtitle: (l) => l.memoryCardsDesc,
    icon: Icons.grid_view_rounded,
    gradient: const [Color(0xFFF59E0B), Color(0xFFEF4444)],
    builder: () => const MemoryCardsScreen(),
  ),

  // Spatial
  GameDef(
    id: 'spatial_iq',
    scoreId: 'spatial_iq',
    category: GameCategory.spatial,
    title: (l) => l.spatialIq,
    subtitle: (l) => l.spatialIqDesc,
    icon: Icons.view_in_ar,
    gradient: const [Color(0xFFF43F5E), Color(0xFFE11D48)],
    builder: () => const SpatialIqScreen(),
  ),
  GameDef(
    id: 'maze_game',
    scoreId: 'maze_game',
    category: GameCategory.spatial,
    title: (l) => l.mazeGame,
    subtitle: (l) => l.mazeGameDesc,
    icon: Icons.grid_on_outlined,
    gradient: const [Color(0xFF5FBF8F), Color(0xFF4F9F76)],
    builder: () => const MazeGameScreen(),
  ),
  GameDef(
    id: 'spatial_dice',
    scoreId: 'spatial_dice',
    category: GameCategory.spatial,
    title: (l) => l.diceGame,
    subtitle: (l) => l.diceGameDesc,
    icon: Icons.casino_outlined,
    gradient: const [Color(0xFF7FBF9A), Color(0xFF6F8F72)],
    builder: () => const DiceGameScreen(),
  ),
  GameDef(
    id: 'shadow_matching',
    scoreId: 'shadow_matching',
    category: GameCategory.spatial,
    title: (l) => l.shadowMatching,
    subtitle: (l) => l.shadowMatchingDesc,
    icon: Icons.brightness_6_outlined,
    gradient: const [Color(0xFF6FBE8A), Color(0xFF8FCFA8)],
    builder: () => const ShadowMatchingScreen(),
  ),
  GameDef(
    id: 'pattern_fold',
    scoreId: 'pattern_fold',
    category: GameCategory.spatial,
    title: (l) => l.patternFold,
    subtitle: (l) => l.patternFoldDesc,
    icon: Icons.widgets_outlined,
    gradient: const [Color(0xFF6FBE8A), Color(0xFF3F8F6B)],
    builder: () => const PatternFoldScreen(),
  ),
  GameDef(
    id: 'mental_rotation',
    scoreId: 'mental_rotation',
    category: GameCategory.spatial,
    title: (l) => l.mentalRotation,
    subtitle: (l) => l.mentalRotationDesc,
    icon: Icons.rotate_right,
    gradient: const [Color(0xFF8FCFA8), Color(0xFF2E7D5B)],
    builder: () => const MentalRotationScreen(),
  ),

  // Temporal
  GameDef(
    id: 'time_estimator',
    scoreId: 'time_estimator',
    category: GameCategory.temporal,
    title: (l) => l.timeEstimator,
    subtitle: (l) => l.timeEstimatorDesc,
    icon: Icons.timer_outlined,
    gradient: const [Color(0xFF10B981), Color(0xFF059669)],
    builder: () => const TimeEstimatorScreen(),
  ),
  GameDef(
    id: 'rhythm_sync',
    scoreId: 'rhythm_sync',
    category: GameCategory.temporal,
    title: (l) => l.rhythmSync,
    subtitle: (l) => l.rhythmSyncDesc,
    icon: Icons.music_note_outlined,
    gradient: const [Color(0xFF6FBE8A), Color(0xFF3F8F6B)],
    builder: () => const RhythmSyncScreen(),
  ),
  GameDef(
    id: 'speed_count',
    scoreId: 'speed_count',
    category: GameCategory.temporal,
    title: (l) => l.speedCount,
    subtitle: (l) => l.speedCountDesc,
    icon: Icons.visibility_outlined,
    gradient: const [Color(0xFFF97316), Color(0xFFEA580C)],
    builder: () => const SpeedCountScreen(),
  ),
  GameDef(
    id: 'reaction_time',
    scoreId: 'reaction_time',
    category: GameCategory.temporal,
    title: (l) => l.reactionTime,
    subtitle: (l) => l.reactionTimeDesc,
    icon: Icons.bolt,
    gradient: const [Color(0xFFEAB308), Color(0xFFCA8A04)],
    builder: () => const ReactionTimeScreen(),
  ),
];
