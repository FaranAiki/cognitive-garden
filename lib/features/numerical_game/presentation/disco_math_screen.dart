import 'dart:async';
import 'dart:math';

import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class DiscoMathScreen extends StatefulWidget {
  const DiscoMathScreen({super.key});

  @override
  State<DiscoMathScreen> createState() => _DiscoMathScreenState();
}

enum _Phase { setup, countdown, showing, input, feedback, gameOver }

class _Op {
  final int track;
  final String symbol; // '+', '-', '×', '^', '√'
  final int? operand; // null for sqrt
  final String display;
  const _Op(this.track, this.symbol, this.operand, this.display);
}

class _TrackDef {
  final String name;
  final Color color;
  const _TrackDef(this.name, this.color);
}

class _DiscoMathScreenState extends State<DiscoMathScreen> {
  static const List<_TrackDef> _palette = [
    _TrackDef('Red', Color(0xFFEF4444)),
    _TrackDef('Blue', Color(0xFF3B82F6)),
    _TrackDef('Green', Color(0xFF22C55E)),
    _TrackDef('Yellow', Color(0xFFEAB308)),
    _TrackDef('Purple', Color(0xFFA855F7)),
    _TrackDef('Orange', Color(0xFFF97316)),
  ];

  _Phase phase = _Phase.setup;
  int trackCount = 2;
  int opCount = 20;
  double secondsPerOp = 0.9;
  String patternMode = 'random'; // 'random' | 'alternating'

  int score = 0;
  int lives = 3;
  int round = 1;

  List<int> startValues = [];
  List<int> totals = []; // current correct totals (final after all ops)
  List<_Op> ops = [];
  int showIndex = -1;
  int countdown = 3;
  Timer? _timer;

  List<TextEditingController> _controllers = [];
  List<bool?> _results = <bool?>[]; // per-track correctness for feedback
  bool _allCorrect = false;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncControllers() {
    for (final c in _controllers) {
      c.dispose();
    }
    _controllers = List.generate(trackCount, (_) => TextEditingController());
    _results = List.filled(trackCount, null);
  }

  List<_TrackDef> get _tracks => _palette.take(trackCount).toList();

  void _start() {
    setState(() {
      score = 0;
      lives = 3;
      round = 1;
    });
    _syncControllers();
    _prepareRound();
  }

  void _prepareRound() {
    _generateRound();
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() {
      phase = _Phase.countdown;
      countdown = 3;
      showIndex = -1;
      _results = List.filled(trackCount, null);
      _allCorrect = false;
    });
    for (final c in _controllers) {
      c.clear();
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (countdown > 1) {
        setState(() => countdown--);
      } else {
        t.cancel();
        _beginRound();
      }
    });
  }

  void _beginRound() {
    setState(() {
      phase = _Phase.showing;
      showIndex = -1;
    });
    _playSequence();
  }

  void _generateRound() {
    final rng = Random();
    final values = List<int>.generate(trackCount, (_) => rng.nextInt(15) + 5);
    startValues = List<int>.from(values);

    final bag = <int>[];
    if (patternMode == 'alternating') {
      for (int i = 0; i < opCount; i++) {
        bag.add(i % trackCount); // red-blue-red... or red-blue-green-red...
      }
    } else {
      // Balanced random: same count per track (as even as possible), shuffled.
      final base = opCount ~/ trackCount;
      final extra = opCount % trackCount;
      for (int t = 0; t < trackCount; t++) {
        final count = base + (t < extra ? 1 : 0);
        for (int i = 0; i < count; i++) {
          bag.add(t);
        }
      }
      bag.shuffle(rng);
    }

    final generated = <_Op>[];
    for (final t in bag) {
      final op = _pickOp(values[t], rng);
      values[t] = _apply(values[t], op);
      generated.add(op.copyWithTrack(t));
    }

    // Ensure no negative/zero weirdness (shouldn't happen) and keep sane.
    for (int i = 0; i < values.length; i++) {
      if (values[i] < 0) values[i] = -values[i];
    }

    ops = generated;
    totals = values;
  }

  _Op _pickOp(int current, Random rng) {
    // Build candidate operations that keep result integer and reasonable.
    final candidates = <_Op>[];

    // +
    for (int i = 0; i < 4; i++) {
      final n = rng.nextInt(20) + 1;
      candidates.add(_Op(-1, '+', n, '+ $n'));
    }

    // -
    if (current > 2) {
      final maxSub = min(20, current - 1);
      for (int i = 0; i < 2; i++) {
        final n = rng.nextInt(maxSub) + 1;
        candidates.add(_Op(-1, '-', n, '- $n'));
      }
    }

    // x (keep result manageable)
    final mulOptions = [2, 2, 3, 3, 4, 5, 6, 7, 8, 9]..shuffle(rng);
    for (final m in mulOptions) {
      if (current * m <= 300) {
        candidates.add(_Op(-1, '×', m, '× $m'));
        break;
      }
    }

    // ^2 / ^3 (only when small)
    if (current >= 2 && current <= 12) {
      candidates.add(_Op(-1, '^', 2, '^2'));
    }
    if (current >= 2 && current <= 5) {
      candidates.add(_Op(-1, '^', 3, '^3'));
    }

    // sqrt (only perfect squares)
    final sqrtVal = _intSqrt(current);
    if (sqrtVal != null && sqrtVal >= 2 && current >= 4) {
      candidates.add(_Op(-1, '√', null, '√'));
      // weight sqrt a bit when value is large
      if (current >= 36) candidates.add(_Op(-1, '√', null, '√'));
    }

    // When large, strongly prefer shrinking operations.
    if (current > 200) {
      final shrink = candidates.where((c) => c.symbol == '√' || c.symbol == '-' ).toList();
      if (shrink.isNotEmpty) return shrink[rng.nextInt(shrink.length)];
    }

    if (candidates.isEmpty) return _Op(-1, '+', rng.nextInt(9) + 1, '+ ${rng.nextInt(9) + 1}');
    return candidates[rng.nextInt(candidates.length)];
  }

  int? _intSqrt(int n) {
    if (n < 0) return null;
    final r = sqrt(n).round();
    if (r * r == n) return r;
    return null;
  }

  int _apply(int current, _Op op) {
    switch (op.symbol) {
      case '+':
        return current + (op.operand ?? 0);
      case '-':
        return current - (op.operand ?? 0);
      case '×':
        return current * (op.operand ?? 1);
      case '^':
        final p = op.operand ?? 2;
        int res = 1;
        for (int i = 0; i < p; i++) {
          res *= current;
        }
        return res;
      case '√':
        return _intSqrt(current) ?? current;
      default:
        return current;
    }
  }

  void _playSequence() {
    _timer?.cancel();
    int i = 0;
    // initial pause
    _timer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      void tick() {
        if (!mounted || phase != _Phase.showing) return;
        if (i < ops.length) {
          setState(() => showIndex = i);
          i++;
          _timer = Timer(Duration(milliseconds: (secondsPerOp * 1000).round()), tick);
        } else {
          setState(() {
            showIndex = -1;
            phase = _Phase.input;
          });
        }
      }
      tick();
    });
  }

  void _submit() {
    if (phase != _Phase.input) return;
    final results = <bool?>[];
    bool all = true;
    for (int i = 0; i < trackCount; i++) {
      final raw = _controllers[i].text.trim();
      final val = int.tryParse(raw);
      final ok = val == totals[i];
      results.add(ok);
      if (!ok) all = false;
    }

    int gained = 0;
    for (int i = 0; i < results.length; i++) {
      if (results[i] == true) gained += 10 + round * 2;
    }
    if (all) gained += 10; // bonus

    setState(() {
      _results = results;
      _allCorrect = all;
      if (all) {
        score += gained;
        round++;
      } else {
        // partial credit: award per-correct but lose a life
        score += gained;
        lives--;
      }
      phase = _Phase.feedback;
    });
  }

  void _next() {
    if (lives <= 0) {
      HighScoreService.instance.saveScore('disco_math', score);
      setState(() => phase = _Phase.gameOver);
      return;
    }
    _startCountdown();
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

  Widget _glass({
    required bool isLight,
    required Color primary,
    required Widget child,
    EdgeInsets? padding,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isLight ? Colors.white.withOpacity(0.9) : const Color(0xFF1E293B).withOpacity(0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.25), width: 1.5),
        boxShadow: [
          BoxShadow(color: primary.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6)),
        ],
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
        title: Text(l10n.discoMath),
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
        decoration: _bg(isLight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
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
      case _Phase.countdown:
        return _buildCountdown(l10n, theme, isLight, primary);
      case _Phase.showing:
        return _buildShowing(l10n, theme, isLight, primary);
      case _Phase.input:
        return _buildInput(l10n, theme, isLight, primary);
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
              colors: [Color(0xFFE879F9), Color(0xFF38BDF8), Color(0xFFFACC15)],
            ).createShader(b),
            child: Text(
              l10n.discoMath,
              style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.discoMathDesc,
            style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          _glass(
            isLight: isLight,
            primary: primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.discoMathColors(trackCount),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: trackCount.toDouble(),
                  min: 2,
                  max: 6,
                  divisions: 4,
                  label: '$trackCount',
                  activeColor: primary,
                  onChanged: (v) => setState(() {
                    trackCount = v.round();
                  }),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(trackCount, (i) {
                    final t = _palette[i];
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: t.color.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: t.color.withOpacity(0.7)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 10, height: 10, decoration: BoxDecoration(color: t.color, shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Text(_trackLabel(l10n, i), style: TextStyle(color: t.color, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                Text(l10n.discoMathOps(opCount),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: opCount.toDouble(),
                  min: 10,
                  max: 50,
                  divisions: 8,
                  label: '$opCount',
                  activeColor: primary,
                  onChanged: (v) => setState(() => opCount = v.round()),
                ),
                const SizedBox(height: 8),
                Text(l10n.discoMathSecondsPerOp(secondsPerOp.toStringAsFixed(1)),
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                Slider(
                  value: secondsPerOp,
                  min: 0.3,
                  max: 3.0,
                  divisions: 27,
                  label: '${secondsPerOp.toStringAsFixed(1)}s',
                  activeColor: primary,
                  onChanged: (v) => setState(() => secondsPerOp = (v * 10).round() / 10),
                ),
                const SizedBox(height: 8),
                Text(l10n.discoMathPattern,
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _patternChip(l10n.discoMathPatternRandom, 'random', primary, isLight),
                    const SizedBox(width: 8),
                    _patternChip(l10n.discoMathPatternAlternating, 'alternating', primary, isLight),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  patternMode == 'alternating' ? l10n.discoMathPatternAlternatingHint : l10n.discoMathPatternRandomHint,
                  style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _glass(
            isLight: isLight,
            primary: primary,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.discoMathHowTo, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
                const SizedBox(height: 8),
                Text(
                  l10n.discoMathHowToBody,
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

  Widget _patternChip(String label, String value, Color primary, bool isLight) {
    final sel = patternMode == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => patternMode = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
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
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: sel ? Colors.white : (isLight ? Colors.black87 : Colors.white70),
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCountdown(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    return Padding(
      key: const ValueKey('countdown'),
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(l10n.getReady,
              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: primary)),
          const SizedBox(height: 12),
          Text('Round $round',
              style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
          const SizedBox(height: 28),
          _buildStartValuesRow(l10n, isLight, primary, theme, compact: false),
          const SizedBox(height: 40),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.8, end: 1.0),
            duration: const Duration(milliseconds: 300),
            key: ValueKey(countdown),
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [primary, primary.withOpacity(0.5)]),
                boxShadow: [BoxShadow(color: primary.withOpacity(0.4), blurRadius: 30, spreadRadius: 4)],
              ),
              child: Center(
                child: Text('$countdown',
                    style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(l10n.discoMathMemorize,
              style: theme.textTheme.bodyMedium?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
        ],
      ),
    );
  }

  Widget _buildStartValuesRow(AppLocalizations l10n, bool isLight, Color primary, ThemeData theme, {required bool compact}) {
    final tracks = _tracks;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: List.generate(tracks.length, (i) {
        final t = tracks[i];
        final val = i < startValues.length ? startValues[i] : 0;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18, vertical: compact ? 8 : 14),
          decoration: BoxDecoration(
            color: t.color.withOpacity(isLight ? 0.12 : 0.18),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.color.withOpacity(0.8), width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_trackLabel(l10n, i),
                  style: TextStyle(color: t.color, fontWeight: FontWeight.bold, fontSize: compact ? 11 : 13)),
              const SizedBox(height: 4),
              Text('$val',
                  style: TextStyle(
                      color: isLight ? Colors.black87 : Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: compact ? 20 : 28)),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildShowing(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final tracks = _tracks;
    final hasOp = showIndex >= 0 && showIndex < ops.length;
    final current = hasOp ? ops[showIndex] : null;
    final activeColor = current != null ? tracks[current.track].color : primary;
    final progress = ops.isEmpty ? 0.0 : ((showIndex + 1) / ops.length).clamp(0.0, 1.0);

    return Padding(
      key: const ValueKey('showing'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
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
                child: Text('Round $round',
                    style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildStartValuesRow(l10n, isLight, primary, theme, compact: true),
          const SizedBox(height: 18),
          _glass(
            isLight: isLight,
            primary: activeColor,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  l10n.discoMathStep((showIndex + 1).clamp(0, ops.length), ops.length),
                  style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: isLight ? Colors.black12 : Colors.white10,
                    valueColor: AlwaysStoppedAnimation<Color>(activeColor),
                  ),
                ),
                const SizedBox(height: 26),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: anim,
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: hasOp
                      ? Column(
                          key: ValueKey('op-$showIndex'),
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: activeColor.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: activeColor.withOpacity(0.8)),
                              ),
                              child: Text(
                                _trackLabel(l10n, current!.track),
                                style: TextStyle(color: activeColor, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              current.display,
                              style: TextStyle(
                                fontSize: 72,
                                fontWeight: FontWeight.w900,
                                color: activeColor,
                                height: 1.0,
                              ),
                            ),
                          ],
                        )
                      : SizedBox(
                          key: const ValueKey('op-wait'),
                          height: 130,
                          child: Center(
                            child: Text(
                              '…',
                              style: TextStyle(fontSize: 56, color: isLight ? Colors.black26 : Colors.white24),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 18),
                // mini track indicators
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(tracks.length, (i) {
                    final active = hasOp && current!.track == i;
                    final c = tracks[i].color;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 28 : 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: active ? c : c.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: active ? [BoxShadow(color: c.withOpacity(0.7), blurRadius: 10)] : null,
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '${l10n.discoMathKeepTrack}  •  ${secondsPerOp.toStringAsFixed(1)}s/op',
            style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildInput(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final tracks = _tracks;
    return SingleChildScrollView(
      key: const ValueKey('input'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: List.generate(3, (i) => Icon(i < lives ? Icons.favorite : Icons.favorite_border, color: Colors.redAccent, size: 22))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                child: Text('Round $round',
                    style: theme.textTheme.bodySmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _glass(
            isLight: isLight,
            primary: primary,
            child: Column(
              children: [
                Text(l10n.discoMathEnterTotals,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(l10n.discoMathEnterTotalsHint,
                    style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60),
                    textAlign: TextAlign.center),
                const SizedBox(height: 18),
                ...List.generate(tracks.length, (i) {
                  final t = tracks[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 110,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          decoration: BoxDecoration(
                            color: t.color.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: t.color.withOpacity(0.7)),
                          ),
                          child: Row(
                            children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: t.color, shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _trackLabel(l10n, i),
                                  style: TextStyle(color: t.color, fontWeight: FontWeight.w800, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _controllers[i],
                            keyboardType: const TextInputType.numberWithOptions(signed: true),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: '${startValues[i]} → ?',
                              filled: true,
                              fillColor: isLight ? Colors.white : const Color(0xFF0F172A).withOpacity(0.5),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: t.color.withOpacity(0.3))),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: t.color.withOpacity(0.35))),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: t.color, width: 2)),
                            ),
                            onSubmitted: (_) {
                              if (i == tracks.length - 1) _submit();
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(l10n.submit, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedback(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final tracks = _tracks;
    return SingleChildScrollView(
      key: const ValueKey('feedback'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _glass(
            isLight: isLight,
            primary: _allCorrect ? Colors.greenAccent : Colors.orangeAccent,
            child: Column(
              children: [
                Icon(_allCorrect ? Icons.celebration : Icons.error_outline,
                    color: _allCorrect ? Colors.greenAccent : Colors.orangeAccent, size: 48),
                const SizedBox(height: 10),
                Text(
                  _allCorrect ? l10n.discoMathAllCorrect : l10n.discoMathResults,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ...List.generate(tracks.length, (i) {
                  final t = tracks[i];
                  final ok = i < _results.length ? (_results[i] ?? false) : false;
                  final entered = _controllers[i].text.trim();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (ok ? Colors.green : Colors.red).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: (ok ? Colors.green : Colors.red).withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: t.color, shape: BoxShape.circle)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _trackLabel(l10n, i),
                                style: TextStyle(fontWeight: FontWeight.bold, color: isLight ? Colors.black87 : Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${l10n.yourAnswer}: ${entered.isEmpty ? '-' : entered}  •  ${totals[i]}',
                                style: TextStyle(color: isLight ? Colors.black54 : Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          ok ? l10n.correct : l10n.wrong,
                          style: TextStyle(fontWeight: FontWeight.bold, color: ok ? Colors.green : Colors.redAccent),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _next,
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
            child: Icon(Icons.music_note, color: primary, size: 64),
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

  String _trackLabel(AppLocalizations l10n, int index) {
    switch (index) {
      case 0:
        return l10n.discoMathTrackRed;
      case 1:
        return l10n.discoMathTrackBlue;
      case 2:
        return l10n.discoMathTrackGreen;
      case 3:
        return l10n.discoMathTrackYellow;
      case 4:
        return l10n.discoMathTrackPurple;
      case 5:
        return l10n.discoMathTrackOrange;
      default:
        return 'Track ${index + 1}';
    }
  }
}

extension on _Op {
  _Op copyWithTrack(int t) => _Op(t, symbol, operand, display);
}
