import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/app_theme.dart';
import 'package:cognitivegarden/core/game_settings.dart';
import 'package:cognitivegarden/core/soundfont_service.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/core/game_answer_widgets.dart';

class SoundGameScreen extends StatefulWidget {
  const SoundGameScreen({super.key});

  @override
  State<SoundGameScreen> createState() => _SoundGameScreenState();
}

class _SoundGameScreenState extends State<SoundGameScreen> with SingleTickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final List<String> notes = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'
  ];

  final List<Map<String, dynamic>> instruments = const [
    {'id': 0, 'nameKey': 'piano', 'icon': Icons.piano},
    {'id': 11, 'nameKey': 'vibraphone', 'icon': Icons.music_note},
    {'id': 24, 'nameKey': 'nylonGuitar', 'icon': Icons.music_video},
    {'id': 80, 'nameKey': 'synthLead', 'icon': Icons.keyboard},
    {'id': 21, 'nameKey': 'accordion', 'icon': Icons.piano_off},
    {'id': 40, 'nameKey': 'violin', 'icon': Icons.music_note_outlined},
    {'id': 56, 'nameKey': 'trumpet', 'icon': Icons.audiotrack},
    {'id': 73, 'nameKey': 'flute', 'icon': Icons.waves},
  ];

  String _instrumentName(AppLocalizations l10n, String key) {
    return switch (key) {
      'piano' => l10n.instrumentPiano,
      'vibraphone' => l10n.instrumentVibraphone,
      'nylonGuitar' => l10n.instrumentNylonGuitar,
      'synthLead' => l10n.instrumentSynthLead,
      'accordion' => l10n.instrumentAccordion,
      'violin' => l10n.instrumentViolin,
      'trumpet' => l10n.instrumentTrumpet,
      'flute' => l10n.instrumentFlute,
      _ => key,
    };
  }
  
  late String targetNote;
  late int targetMidiKey;
  String? selectedNote;
  bool? isCorrect;
  bool isPlaying = false;
  bool isLoadingSoundFont = true;
  int _playRequestId = 0;
  
  // Stats
  int score = 0;
  int streak = 0;

  // Settings
  bool randomizeOctave = false;
  bool randomizeInstrument = false;
  int selectedOctave = 4; // Default C4 octave
  int selectedInstrument = 0; // 0 = Piano default
  bool _showSetup = true;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _audioPlayer.setPlayerMode(PlayerMode.lowLatency);
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _initSoundFont();
  }

  Future<void> _initSoundFont() async {
    // Warm SFX (instant click/feedback) and load the heavy soundfont for notes.
    // ignore: discarded_futures
    SoundFontService.instance.prewarmSfx();
    if (!SoundFontService.instance.isLoaded) {
      await SoundFontService.instance.init();
    }
    if (mounted) {
      setState(() {
        isLoadingSoundFont = false;
      });
      if (!_showSetup) _generateNewRound();
    }
  }

  @override
  void dispose() {
    _playRequestId++;
    _audioPlayer.stop();
    _audioPlayer.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _generateNewRound() {
    final rand = Random();
    final noteIndex = rand.nextInt(notes.length);
    final targetNoteTemp = notes[noteIndex];

    int octave = selectedOctave;
    if (randomizeOctave) {
      octave = 3 + rand.nextInt(3); // 3, 4, or 5
    }

    if (randomizeInstrument) {
      selectedInstrument = instruments[rand.nextInt(instruments.length)]['id'] as int;
    }

    // MIDI Key: 12 * (octave + 1) + noteIndex
    final targetMidiKeyTemp = 12 * (octave + 1) + noteIndex;

    setState(() {
      targetNote = targetNoteTemp;
      targetMidiKey = targetMidiKeyTemp;
      selectedNote = null;
      isCorrect = null;
    });

    if (!_showSetup) _playTargetNote();
  }

  Future<void> _playTargetNote() async {
    if (isLoadingSoundFont) return;
    final requestId = ++_playRequestId;
    setState(() => isPlaying = true);

    try {
      // Stop any currently playing note before starting a new one.
      await _audioPlayer.stop();
      final wavBytes = SoundFontService.instance.generateWavBytes(
        targetMidiKey,
        instrument: selectedInstrument,
        duration: 1.5,
      );
      if (!mounted || requestId != _playRequestId) return;
      await _audioPlayer.play(BytesSource(wavBytes));
      await Future.delayed(const Duration(milliseconds: 1200));
    } catch (e) {
      debugPrint('Error playing note: $e');
    }

    if (mounted && requestId == _playRequestId) {
      setState(() => isPlaying = false);
    }
  }

  void _checkAnswer(String note) {
    if (isCorrect != null) return;
    final correct = note == targetNote;
    if (correct) {
      score += 10;
      streak += 1;
      HighScoreService.instance.saveScore('perfect_pitch', score); // async, non-blocking
    } else {
      streak = 0;
    }
    setState(() {
      selectedNote = note;
      isCorrect = correct;
    });
    _playFeedbackSound(correct);
  }

  Future<void> _playFeedbackSound(bool correct) async {
    final requestId = _playRequestId;
    try {
      await _audioPlayer.stop();
      final wav = correct
          ? SoundFontService.instance.generateCorrectChime(instrument: selectedInstrument)
          : SoundFontService.instance.generateIncorrectChime(instrument: selectedInstrument);
      if (!mounted || requestId != _playRequestId) return;
      await _audioPlayer.play(BytesSource(wav));
    } catch (e) {
      debugPrint('Error playing feedback sound: $e');
    }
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
        title: l10n.perfectPitchTrainer,
        description: l10n.trainMusicPitch,
        icon: Icons.play_arrow,
        titleGradient: [theme.colorScheme.primary, const Color(0xFFA7DDB8)],
        startLabel: l10n.startGame,
        onStart: () {
          setState(() => _showSetup = false);
          if (!isLoadingSoundFont) _generateNewRound();
        },
        settings: [
          GameSettingsWidgets.sectionLabel(theme, primaryColor, l10n.synthesizerSettings, icon: Icons.tune),
          Text(l10n.chooseInstrument, style: TextStyle(color: isLight ? Colors.black54 : Colors.white70, fontSize: 13)),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: instruments.map((inst) {
                  final isSelected = selectedInstrument == inst['id'];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      avatar: Icon(inst['icon'] as IconData, size: 16, color: isSelected ? Colors.black : (isLight ? Colors.black54 : Colors.white70)),
                      label: Text(_instrumentName(l10n, inst['nameKey'] as String)),
                      selected: isSelected,
                      selectedColor: primaryColor,
                      backgroundColor: isLight ? Colors.black.withOpacity(0.05) : Colors.white.withOpacity(0.05),
                      labelStyle: TextStyle(color: isSelected ? Colors.black : (isLight ? Colors.black87 : Colors.white), fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                      onSelected: (selected) { if (selected) setState(() => selectedInstrument = inst['id'] as int); },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          GameSettingsWidgets.switchTile(
            theme: theme,
            isLight: isLight,
            primary: primaryColor,
            title: l10n.randomizeOctave,
            value: randomizeOctave,
            onChanged: (val) => setState(() => randomizeOctave = val),
          ),
          if (!randomizeOctave) ...[
            const SizedBox(height: 12),
            GameSettingsWidgets.sectionLabel(theme, primaryColor, l10n.fixedOctave, icon: Icons.music_note),
            const SizedBox(height: 4),
            GameSettingsWidgets.choiceRow<int>(
              theme: theme,
              isLight: isLight,
              primary: primaryColor,
              values: const [3, 4, 5],
              selected: selectedOctave,
              label: (oct) => l10n.noteC(oct),
              onChanged: (oct) => setState(() => selectedOctave = oct),
            ),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: isLight ? AppColors.scaffoldLight : AppColors.scaffoldDark,
      appBar: GameScaffold.appBar(
        title: l10n.perfectPitchTrainer,
        onSettings: () => setState(() => _showSetup = true),
        actions: [
          GameScaffold.scoreAction(context: context, primary: primaryColor, text: l10n.scoreLabel(score)),
        ],
      ),
      body: Center(
        child: GameScaffold.constrained(
          maxWidth: 450,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoadingSoundFont) ...[
                  const SizedBox(height: 100),
                  CircularProgressIndicator(color: primaryColor),
                  const SizedBox(height: 24),
                  Text(
                    l10n.loadingSoundFont,
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatTile(label: l10n.score, value: "$score", color: primaryColor),
                      _StatTile(label: l10n.streak, value: "$streak🔥", color: Colors.orangeAccent),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    l10n.listenAndGuess,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 32),
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final scale = 1.0 + (_pulseController.value * 0.08);
                      return Transform.scale(
                        scale: isPlaying ? scale : 1.0,
                        child: GestureDetector(
                          onTap: isPlaying ? null : _playTargetNote,
                          child: Container(
                            width: 130,
                            height: 130,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [primaryColor, const Color(0xFF2E7D5B)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primaryColor.withOpacity(isPlaying ? 0.6 : 0.3),
                                  blurRadius: isPlaying ? 30 : 15,
                                  spreadRadius: isPlaying ? 8 : 2,
                                )
                              ],
                            ),
                            child: Icon(
                              isPlaying ? Icons.volume_up : Icons.play_arrow,
                              size: 70,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 48),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: primaryColor.withOpacity(0.15), width: 1),
                    ),
                    child: GameChoiceGrid<String>(
                      options: notes.map((n) => ChoiceOption<String>(value: n, label: n)).toList(),
                      selectedValue: selectedNote,
                      correctValue: targetNote,
                      showFeedback: isCorrect != null,
                      onSelected: _checkAnswer,
                      columns: 3,
                      childAspectRatio: 1.4,
                      spacing: 12,
                      runSpacing: 12,
                      isLight: false,
                      primary: primaryColor,
                      disabled: isCorrect != null,
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (isCorrect != null) ...[
                    AnimatedScale(
                      scale: 1.0,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.elasticOut,
                      child: Text(
                        isCorrect! ? l10n.correct : l10n.wrongNote(targetNote),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: isCorrect! ? const Color(0xFF10B981) : const Color(0xFFF43F5E),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    GameScaffold.primaryButton(
                      label: l10n.nextNote,
                      icon: Icons.refresh,
                      primary: primaryColor,
                      onPressed: _generateNewRound,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 20),
          ),
        ],
      ),
    );
  }
}
