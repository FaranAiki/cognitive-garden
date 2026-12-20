import 'dart:async';
import 'dart:math';

import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AnagramScreen extends StatefulWidget {
  const AnagramScreen({super.key});

  @override
  State<AnagramScreen> createState() => _AnagramScreenState();
}

enum _Phase { setup, playing, gameOver }

class _AnagramScreenState extends State<AnagramScreen> {
  static final Map<String, List<String>> _wordCache = {};

  _Phase phase = _Phase.setup;
  int score = 0;
  int lives = 3;
  int timeLeft = 60;
  Timer? _timer;

  // Settings
  String language = 'en'; // 'en' | 'id'
  int minLength = 4;
  int maxLength = 7;

  // Play state
  List<String> _pool = [];
  int _poolIndex = 0;
  String currentWord = '';
  List<String> scrambled = [];
  bool solvedFlash = false;
  bool loadingWords = false;
  String? loadError;
  String? revealedAnswer;
  Timer? _revealTimer;

  final TextEditingController _answerController = TextEditingController();
  final FocusNode _answerFocusNode = FocusNode();

  @override
  void dispose() {
    _timer?.cancel();
    _revealTimer?.cancel();
    _answerController.dispose();
    _answerFocusNode.dispose();
    super.dispose();
  }

  Future<List<String>> _loadWordList(String lang) async {
    final cached = _wordCache[lang];
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/words/$lang.txt');
    final list = raw
        .split('\n')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    _wordCache[lang] = list;
    return list;
  }

  Future<void> _start() async {
    setState(() {
      loadingWords = true;
      loadError = null;
    });

    try {
      final all = await _loadWordList(language);
      final minL = min(minLength, maxLength);
      final maxL = max(minLength, maxLength);
      final filtered = all.where((w) => w.length >= minL && w.length <= maxL).toList();
      if (filtered.isEmpty) {
        if (!mounted) return;
        setState(() {
          loadingWords = false;
          loadError = AppLocalizations.of(context)!.anagramNoWords;
        });
        return;
      }
      filtered.shuffle(Random());
      _pool = filtered;
      _poolIndex = 0;
      score = 0;
      lives = 3;
      timeLeft = 60;
      solvedFlash = false;
      phase = _Phase.playing;
      _loadWord();
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => timeLeft--);
        if (timeLeft <= 0) {
          t.cancel();
          _end();
        }
      });
      if (!mounted) return;
      setState(() {
        loadingWords = false;
      });
      _focusAnswer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loadingWords = false;
        loadError = e.toString();
      });
    }
  }

  void _focusAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && phase == _Phase.playing) {
        _answerFocusNode.requestFocus();
      }
    });
  }

  void _end() {
    _timer?.cancel();
    HighScoreService.instance.saveScore('anagram', score);
    setState(() => phase = _Phase.gameOver);
  }

  void _loadWord() {
    if (_pool.isEmpty) return;
    if (_poolIndex >= _pool.length) {
      _pool.shuffle(Random());
      _poolIndex = 0;
    }
    currentWord = _pool[_poolIndex];
    final chars = currentWord.split('');
    final rng = Random();
    // Scramble but avoid identical result for words with >1 unique char.
    int guard = 0;
    do {
      chars.shuffle(rng);
      guard++;
    } while (chars.join() == currentWord && currentWord.length > 1 && guard < 20);
    scrambled = chars;
    solvedFlash = false;
    _answerController.clear();
  }

  void _shuffle() {
    if (solvedFlash || phase != _Phase.playing || revealedAnswer != null) return;
    setState(() {
      scrambled = List<String>.from(scrambled)..shuffle(Random());
    });
    _focusAnswer();
  }

  void _clear() {
    if (solvedFlash || revealedAnswer != null) return;
    _answerController.clear();
    setState(() {});
    _focusAnswer();
  }

  void _skip() {
    if (solvedFlash || phase != _Phase.playing || revealedAnswer != null) return;
    lives--;
    if (lives <= 0) {
      _end();
      return;
    }
    final answer = currentWord;
    _answerController.text = answer.toUpperCase();
    setState(() {
      revealedAnswer = answer;
    });
    _revealTimer?.cancel();
    _revealTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted || phase != _Phase.playing) return;
      _poolIndex++;
      setState(() {
        revealedAnswer = null;
        _loadWord();
      });
      _focusAnswer();
    });
  }

  void _submit() {
    if (solvedFlash || phase != _Phase.playing || revealedAnswer != null) return;
    final attempt = _answerController.text.trim().toLowerCase();
    if (attempt.isEmpty) return;

    if (attempt == currentWord) {
      setState(() {
        score += 10 + currentWord.length;
        solvedFlash = true;
      });
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted || phase != _Phase.playing) return;
        _poolIndex++;
        setState(_loadWord);
        _focusAnswer();
      });
    } else {
      lives--;
      if (lives <= 0) {
        _end();
        return;
      }
      // Wrong answer: stay on same word, let user retry (lose a life).
      _answerController.clear();
      setState(() {});
      _focusAnswer();
    }
  }

  BoxDecoration _bg(bool isLight) => BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.4),
          radius: 1.4,
          colors: isLight
              ? [const Color(0xFFF8FAFC), const Color(0xFFE2E8F0)]
              : [const Color(0xFF0F172A), const Color(0xFF030712)],
        ),
      );

  Widget _glass({required bool isLight, required Color primary, required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.anagram),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (phase == _Phase.playing)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(l10n.scoreLabel(score),
                    style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              ),
            ),
        ],
      ),
      body: Container(
        decoration: _bg(isLight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: phase == _Phase.setup
                ? _setup(l10n, theme, isLight, primary)
                : phase == _Phase.gameOver
                    ? _gameOver(l10n, theme, isLight, primary)
                    : _play(l10n, theme, isLight, primary),
          ),
        ),
      ),
    );
  }

  Widget _setup(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final canStart = !loadingWords;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(colors: [Color(0xFFA78BFA), Color(0xFF38BDF8)]).createShader(b),
            child: Text(
              l10n.anagram,
              style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.anagramDesc,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
          ),
          const SizedBox(height: 24),
          _glass(
            isLight: isLight,
            primary: primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.anagramLanguage,
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _langChip(l10n.anagramEnglish, 'en', primary, isLight),
                    const SizedBox(width: 8),
                    _langChip(l10n.anagramIndonesian, 'id', primary, isLight),
                  ],
                ),
                const SizedBox(height: 18),
                Text(l10n.anagramMinLength(minLength),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: minLength.toDouble(),
                  min: 3,
                  max: 10,
                  divisions: 7,
                  label: '$minLength',
                  activeColor: primary,
                  onChanged: (v) {
                    final next = v.round();
                    setState(() {
                      minLength = next;
                      if (maxLength < minLength) maxLength = minLength;
                    });
                  },
                ),
                Text(l10n.anagramMaxLength(maxLength),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: maxLength.toDouble(),
                  min: 3,
                  max: 10,
                  divisions: 7,
                  label: '$maxLength',
                  activeColor: primary,
                  onChanged: (v) {
                    final next = v.round();
                    setState(() {
                      maxLength = next;
                      if (minLength > maxLength) minLength = maxLength;
                    });
                  },
                ),
              ],
            ),
          ),
          if (loadError != null) ...[
            const SizedBox(height: 12),
            Text(loadError!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: canStart ? _start : null,
              icon: loadingWords
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.play_arrow_rounded),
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

  Widget _langChip(String label, String value, Color primary, bool isLight) {
    final sel = language == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => language = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            gradient: sel ? LinearGradient(colors: [primary, primary.withOpacity(0.6)]) : null,
            color: sel ? null : (isLight ? Colors.black.withOpacity(0.05) : Colors.white10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: sel ? Colors.transparent : primary.withOpacity(0.2)),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: sel ? Colors.white : (isLight ? Colors.black87 : Colors.white70),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _play(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final answer = _answerController.text;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: timeLeft <= 10 ? Colors.redAccent.withOpacity(0.2) : primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(l10n.secondsShort(timeLeft),
                    style: TextStyle(color: timeLeft <= 10 ? Colors.redAccent : primary, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _glass(
            isLight: isLight,
            primary: primary,
            child: Column(
              children: [
                Text(
                  language == 'en' ? l10n.anagramEnglish : l10n.anagramIndonesian,
                  style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: scrambled.map((ch) {
                    return Container(
                      width: 44,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isLight ? Colors.white : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: primary.withOpacity(0.35), width: 1.5),
                        boxShadow: [BoxShadow(color: primary.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: Text(ch.toUpperCase(),
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: primary)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _answerController,
                  focusNode: _answerFocusNode,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  enabled: revealedAnswer == null && !solvedFlash,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                    color: solvedFlash ? Colors.greenAccent : (isLight ? Colors.black87 : Colors.white),
                  ),
                  decoration: InputDecoration(
                    hintText: l10n.anagramTypeAnswer,
                    filled: true,
                    fillColor: isLight ? Colors.white : const Color(0xFF0F172A).withOpacity(0.5),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: primary.withOpacity(0.3))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: primary.withOpacity(0.35))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: primary, width: 2)),
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 8),
                Text('${answer.trim().length}/${currentWord.length}',
                    style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54)),
                if (revealedAnswer != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.orangeAccent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.orangeAccent.withOpacity(0.45)),
                    ),
                    child: Text(
                      l10n.anagramAnswerWas(revealedAnswer!.toUpperCase()),
                      style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: (solvedFlash || revealedAnswer != null) ? null : _submit,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(l10n.anagramSubmit, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _shuffle,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: primary.withOpacity(0.3)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(l10n.anagramShuffle),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _clear,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: primary.withOpacity(0.3)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(l10n.anagramClear),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _skip,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orangeAccent,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: Colors.orangeAccent.withOpacity(0.4)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(l10n.anagramSkip),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gameOver(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: primary.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(Icons.text_fields, color: primary, size: 64),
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
}
