import 'dart:async';
import 'dart:math';

import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/game_settings.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Arithmetic Threads - reverse-calculation mental math puzzle.
///
/// Generator logic (forward-to-backward):
/// 1. Pick random starting integer(s) in a safe range.
/// 2. Apply N random unary operations forward, only choosing operations that
///    keep every intermediate value an exact integer (valid divisors for /,
///    perfect squares for sqrt, small bases for powers, divisible for %/fractions).
/// 3. Record the full node values and edge operations.
/// 4. Reveal only final End node(s); hide Start + intermediates.
/// 5. Player mentally reverses operations to recover Start value(s).
/// Intersecting mode: extra threads are generated as branches that land exactly
/// on an existing middle node (reverse-picked last op), forming a DAG.
class ArithmeticThreadsScreen extends StatefulWidget {
  const ArithmeticThreadsScreen({super.key});

  @override
  State<ArithmeticThreadsScreen> createState() => _ArithmeticThreadsScreenState();
}

enum _Phase { setup, playing, result }

class _ArithmeticThreadsSettings extends GameSettings {
  const _ArithmeticThreadsSettings({
    super.timerEnabled = true,
    super.timerSeconds = 90,
    this.threadCount = 1,
    this.stepsPerThread = 4,
    this.intersecting = false,
    this.sharedNodes = 1,
  });

  final int threadCount; // 1..50
  final int stepsPerThread; // 2..12
  final bool intersecting;
  final int sharedNodes; // 1..10 (only meaningful when intersecting & threadCount>1)

  static const _ArithmeticThreadsSettings defaults = _ArithmeticThreadsSettings();

  @override
  _ArithmeticThreadsSettings copyWith({
    bool? timerEnabled,
    int? timerSeconds,
    int? threadCount,
    int? stepsPerThread,
    bool? intersecting,
    int? sharedNodes,
  }) {
    return _ArithmeticThreadsSettings(
      timerEnabled: timerEnabled ?? this.timerEnabled,
      timerSeconds: timerSeconds ?? this.timerSeconds,
      threadCount: threadCount ?? this.threadCount,
      stepsPerThread: stepsPerThread ?? this.stepsPerThread,
      intersecting: intersecting ?? this.intersecting,
      sharedNodes: sharedNodes ?? this.sharedNodes,
    );
  }

  @override
  _ArithmeticThreadsSettings clone() => copyWith();
}

class _Node {
  _Node({
    required this.id,
    required this.value,
    required this.isStart,
    required this.isEnd,
    this.label = '',
  });
  final String id;
  final int value;
  final bool isStart;
  final bool isEnd;
  final String label;
  String note = '';
  Offset pos = Offset.zero; // normalized 0..1
}

class _Edge {
  _Edge({required this.from, required this.to, required this.opLabel});
  final String from;
  final String to;
  final String opLabel;
}

class _Puzzle {
  _Puzzle({required this.nodes, required this.edges, required this.startIds, required this.endId});
  final List<_Node> nodes;
  final List<_Edge> edges;
  final List<String> startIds;
  final String endId;
  _Node node(String id) => nodes.firstWhere((n) => n.id == id);
}

class _FwdOp {
  const _FwdOp(this.label, this.apply);
  final String label;
  final int Function(int) apply;
}

class _ArithmeticThreadsScreenState extends State<ArithmeticThreadsScreen> {
  _Phase _phase = _Phase.setup;
  _ArithmeticThreadsSettings _settings = _ArithmeticThreadsSettings.defaults.clone();
  // working copy edited on setup screen
  _ArithmeticThreadsSettings _draft = _ArithmeticThreadsSettings.defaults.clone();

  _Puzzle? _puzzle;
  final Map<String, TextEditingController> _startCtrls = {};
  final Map<String, TextEditingController> _noteCtrls = {};
  final Map<String, bool?> _startCorrect = {};

  int _score = 0;
  int _round = 1;
  int _timeLeft = 0;
  Timer? _timer;
  bool _solved = false;
  bool _showSolution = false;
  String _feedback = '';

  static const int _penaltySeconds = 15;
  static const int _maxThreads = 50;
  static const int _maxSteps = 12;
  static const int _maxShared = 10;

  final Random _rng = Random();

  @override
  void dispose() {
    _timer?.cancel();
    _disposeCtrls();
    super.dispose();
  }

  void _disposeCtrls() {
    for (final c in _startCtrls.values) {
      c.dispose();
    }
    for (final c in _noteCtrls.values) {
      c.dispose();
    }
    _startCtrls.clear();
    _noteCtrls.clear();
  }

  void _openSettings() {
    // During play, opening settings returns to setup with draft preserved.
    setState(() {
      _timer?.cancel();
      _draft = _settings.clone();
      _phase = _Phase.setup;
    });
  }

  void _startGame() {
    _timer?.cancel();
    final clamped = _draft.copyWith(
      threadCount: _draft.threadCount.clamp(1, _maxThreads),
      stepsPerThread: _draft.stepsPerThread.clamp(2, _maxSteps),
      sharedNodes: _draft.sharedNodes.clamp(1, _maxShared),
      timerSeconds: _draft.timerSeconds.clamp(GameSettings.minTimerSeconds, GameSettings.maxTimerSeconds),
    );
    setState(() {
      _draft = clamped;
      _settings = clamped.clone();
      _score = 0;
      _round = 1;
      _phase = _Phase.playing;
    });
    _newRound();
  }

  void _newRound() {
    _timer?.cancel();
    _disposeCtrls();
    final puzzle = _generatePuzzle(_settings);
    for (final id in puzzle.startIds) {
      _startCtrls[id] = TextEditingController();
      _startCorrect[id] = null;
    }
    for (final n in puzzle.nodes) {
      if (!n.isStart && !n.isEnd) {
        _noteCtrls[n.id] = TextEditingController(text: n.note);
      }
    }
    setState(() {
      _puzzle = puzzle;
      _timeLeft = _settings.timerSeconds;
      _solved = false;
      _showSolution = false;
      _feedback = '';
    });
    if (_settings.timerEnabled) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_timeLeft <= 1) {
          t.cancel();
          setState(() {
            _timeLeft = 0;
            _phase = _Phase.result;
            _feedback = 'timeout';
          });
        } else {
          setState(() => _timeLeft--);
        }
      });
    }
  }

  // -------------------- PUZZLE GENERATION --------------------

  _Puzzle _generatePuzzle(_ArithmeticThreadsSettings s) {
    final threads = s.threadCount.clamp(1, _maxThreads);
    final steps = s.stepsPerThread.clamp(2, _maxSteps);
    final intersecting = s.intersecting && threads > 1;

    if (!intersecting || threads == 1) {
      return _generateParallel(threads: threads, steps: steps);
    }
    return _generateIntersecting(threads: threads, steps: steps, sharedNodes: s.sharedNodes.clamp(1, _maxShared));
  }

  /// Independent parallel chains (no intersections). Each is its own start->end.
  _Puzzle _generateParallel({required int threads, required int steps}) {
    final nodes = <_Node>[];
    final edges = <_Edge>[];
    final startIds = <String>[];
    String lastEndId = '';

    for (int t = 0; t < threads; t++) {
      final prefix = 't${t}_';
      final chain = _buildForwardChain(
        prefix: prefix,
        steps: steps,
        startLabel: threads == 1 ? 'START' : 'S${t + 1}',
        endLabel: threads == 1 ? 'END' : 'E${t + 1}',
      );
      for (final n in chain.nodes) {
        final idx = int.parse(n.id.split('_').last.substring(1)); // n0,n1...
        final x = steps == 0 ? 0.5 : idx / steps;
        final y = threads == 1 ? 0.5 : (t + 0.5) / threads;
        n.pos = Offset(x, y);
      }
      nodes.addAll(chain.nodes);
      edges.addAll(chain.edges);
      startIds.add(chain.startId);
      lastEndId = chain.endId;
    }
    return _Puzzle(nodes: nodes, edges: edges, startIds: startIds, endId: lastEndId);
  }

  /// Intersecting DAG: one main chain, remaining threads branch into shared middle nodes.
  _Puzzle _generateIntersecting({required int threads, required int steps, required int sharedNodes}) {
    final nodes = <_Node>[];
    final edges = <_Edge>[];
    final startIds = <String>[];

    // Main chain: steps edges => steps+1 nodes.
    final main = _buildForwardChain(prefix: 'm_', steps: max(steps, 3), startLabel: 'S1', endLabel: 'END');
    nodes.addAll(main.nodes);
    edges.addAll(main.edges);
    startIds.add(main.startId);
    final mainLen = main.nodes.length; // steps+1
    final mainEndId = main.endId;

    // Choose merge target node ids (middle nodes of main chain, not start/end).
    final middleIds = <String>[];
    for (int i = 1; i < mainLen - 1; i++) {
      middleIds.add('m_n$i');
    }
    if (middleIds.isEmpty) middleIds.add(main.startId); // shouldn't happen with steps>=2

    final mergeCount = sharedNodes.clamp(1, middleIds.length);
    // pick evenly spaced merge points
    final mergeTargets = <String>[];
    for (int i = 0; i < mergeCount; i++) {
      final idx = ((i + 1) * middleIds.length / (mergeCount + 1)).round().clamp(0, middleIds.length - 1);
      mergeTargets.add(middleIds[idx]);
    }

    // Build remaining threads as branches landing on merge targets (round-robin).
    for (int t = 1; t < threads; t++) {
      final targetId = mergeTargets[(t - 1) % mergeTargets.length];
      final targetNode = nodes.firstWhere((n) => n.id == targetId);
      final branchSteps = (steps / 2).ceil().clamp(1, steps);
      final prefix = 'b${t}_';
      final branch = _buildBranchTo(
        targetValue: targetNode.value,
        targetNodeId: targetId,
        prefix: prefix,
        startLabel: 'S${t + 1}',
        steps: branchSteps,
      );
      // avoid id collisions (shouldn't happen with unique prefixes)
      nodes.addAll(branch.nodes);
      edges.addAll(branch.edges);
      startIds.add(branch.startId);
    }

    _layoutIntersecting(nodes, edges, mainLen: mainLen, mergeTargets: mergeTargets);
    return _Puzzle(nodes: nodes, edges: edges, startIds: startIds, endId: mainEndId);
  }

  _ChainResult _buildForwardChain({
    required String prefix,
    required int steps,
    required String startLabel,
    required String endLabel,
  }) {
    final startVal = _rng.nextInt(25) + 1;
    final values = <int>[startVal];
    final ops = <_FwdOp>[];
    int cur = startVal;
    for (int i = 0; i < steps; i++) {
      final op = _pickOp(cur, preferSimple: i == 0);
      int next = op.apply(cur);
      if (next.abs() > 400 || next == 0) {
        final shrink = _pickShrinkOp(cur);
        next = shrink.apply(cur);
        ops.add(shrink);
      } else {
        ops.add(op);
      }
      if (next == 0) next = 1;
      cur = next;
      values.add(cur);
    }

    final nodes = <_Node>[];
    for (int i = 0; i < values.length; i++) {
      final isStart = i == 0;
      final isEnd = i == values.length - 1;
      nodes.add(_Node(
        id: '${prefix}n$i',
        value: values[i],
        isStart: isStart,
        isEnd: isEnd,
        label: isStart ? startLabel : (isEnd ? endLabel : ''),
      ));
    }
    final edges = <_Edge>[];
    for (int i = 0; i < ops.length; i++) {
      edges.add(_Edge(from: '${prefix}n$i', to: '${prefix}n${i + 1}', opLabel: ops[i].label));
    }
    return _ChainResult(
      nodes: nodes,
      edges: edges,
      startId: '${prefix}n0',
      endId: '${prefix}n${values.length - 1}',
    );
  }

  /// Build a branch of [steps] edges that ends exactly at [targetValue] (node [targetNodeId]).
  /// The last edge is reverse-picked so it lands on targetValue exactly.
  _ChainResult _buildBranchTo({
    required int targetValue,
    required String targetNodeId,
    required String prefix,
    required String startLabel,
    required int steps,
  }) {
    if (steps <= 1) {
      final pair = _pickForwardToTarget(targetValue);
      final sNode = _Node(id: '${prefix}n0', value: pair.start, isStart: true, isEnd: false, label: startLabel);
      final edge = _Edge(from: sNode.id, to: targetNodeId, opLabel: pair.op.label);
      return _ChainResult(nodes: [sNode], edges: [edge], startId: sNode.id, endId: targetNodeId);
    }

    // Build (steps-1) forward steps, then force the final op to land exactly on target.
    final pre = _buildForwardChain(prefix: '${prefix}p_', steps: steps - 1, startLabel: startLabel, endLabel: '');
    final penultimate = pre.nodes.last;
    final finalPair = _pickForwardToTargetFromSource(penultimate.value, targetValue);

    // Rebuild pre nodes with correct ids/labels (no end flag on penultimate)
    final nodes = <_Node>[];
    for (int i = 0; i < pre.nodes.length; i++) {
      final n = pre.nodes[i];
      final isStart = i == 0;
      nodes.add(_Node(
        id: '${prefix}n$i',
        value: n.value,
        isStart: isStart,
        isEnd: false,
        label: isStart ? startLabel : '',
      ));
    }
    final edges = <_Edge>[];
    for (int i = 0; i < pre.edges.length; i++) {
      edges.add(_Edge(from: '${prefix}n$i', to: '${prefix}n${i + 1}', opLabel: pre.edges[i].opLabel));
    }
    // final edge to target
    edges.add(_Edge(from: '${prefix}n${pre.nodes.length - 1}', to: targetNodeId, opLabel: finalPair.op.label));

    return _ChainResult(nodes: nodes, edges: edges, startId: '${prefix}n0', endId: targetNodeId);
  }

  /// Find an op that maps [source] -> [target] exactly (integer). Fallback: adjust via +/-.
  _StartOpPair _pickForwardToTargetFromSource(int source, int target) {
    final candidates = <_FwdOp>[];
    final diff = target - source;
    // direct add/sub
    if (diff > 0) candidates.add(_FwdOp('+$diff', (v) => v + diff));
    if (diff < 0) candidates.add(_FwdOp('$diff', (v) => v + diff)); // e.g. -5
    if (diff == 0) candidates.add(_FwdOp('+0', (v) => v));

    // multiply
    if (source != 0 && target % source == 0) {
      final m = target ~/ source;
      if (m >= -12 && m <= 12 && m != 0 && m != 1) {
        if (m > 0) {
          candidates.add(_FwdOp('×$m', (v) => v * m));
        } else {
          candidates.add(_FwdOp('×($m)', (v) => v * m));
        }
      }
    }
    // divide
    if (target != 0 && source % target == 0) {
      final d = source ~/ target;
      if (d >= 2 && d <= 12) candidates.add(_FwdOp('÷$d', (v) => v ~/ d));
    }
    // sqrt
    final r = _intSqrt(source);
    if (r != null && r == target) candidates.add(_FwdOp('√', (v) => _intSqrt(v) ?? v));
    // square
    if (source * source == target && source.abs() <= 20) candidates.add(_FwdOp('^2', (v) => v * v));
    // cube
    if (source * source * source == target && source.abs() <= 10) candidates.add(_FwdOp('^3', (v) => v * v * v));
    // percent
    if (source % 4 == 0 && source * 5 ~/ 4 == target) candidates.add(_FwdOp('+25%', (v) => v * 5 ~/ 4));
    if (source % 4 == 0 && source * 3 ~/ 4 == target) candidates.add(_FwdOp('-25%', (v) => v * 3 ~/ 4));
    if (source % 2 == 0 && source * 3 ~/ 2 == target) candidates.add(_FwdOp('+50%', (v) => v * 3 ~/ 2));
    if (source % 2 == 0 && source ~/ 2 == target) candidates.add(_FwdOp('-50%', (v) => v ~/ 2));
    if (source % 4 == 0 && source * 3 ~/ 4 == target) candidates.add(_FwdOp('×3/4', (v) => v * 3 ~/ 4));
    if (source % 3 == 0 && source * 2 ~/ 3 == target) candidates.add(_FwdOp('×2/3', (v) => v * 2 ~/ 3));

    // prefer non-trivial
    final nonTrivial = candidates.where((c) => c.label != '+0').toList();
    final pool = nonTrivial.isNotEmpty ? nonTrivial : candidates;
    // prefer multiply/divide/sqrt/power/percent over a raw big +/-
    final nice = pool.where((c) => !c.label.startsWith('+') && !c.label.startsWith('-') || c.label.endsWith('%')).toList();
    final pickFrom = nice.isNotEmpty ? nice : pool;
    final op = pickFrom[_rng.nextInt(pickFrom.length)];
    return _StartOpPair(source, op);
  }

  _StartOpPair _pickForwardToTarget(int target) {
    final candidates = <_StartOpPair>[];
    for (int n = 1; n <= 20; n++) {
      final s = target - n;
      if (s >= 1 && s <= 200) candidates.add(_StartOpPair(s, _FwdOp('+$n', (v) => v + n)));
    }
    for (int n = 1; n <= 20; n++) {
      final s = target + n;
      if (s >= 1 && s <= 200) candidates.add(_StartOpPair(s, _FwdOp('-$n', (v) => v - n)));
    }
    for (int n = 2; n <= 9; n++) {
      if (target % n == 0) {
        final s = target ~/ n;
        if (s >= 1 && s <= 200) candidates.add(_StartOpPair(s, _FwdOp('×$n', (v) => v * n)));
      }
    }
    for (int n = 2; n <= 9; n++) {
      final s = target * n;
      if (s >= 1 && s <= 300) candidates.add(_StartOpPair(s, _FwdOp('÷$n', (v) => v ~/ n)));
    }
    final sqrtT = _intSqrt(target);
    if (sqrtT != null && sqrtT >= 2 && sqrtT <= 20) {
      candidates.add(_StartOpPair(sqrtT, _FwdOp('^2', (v) => v * v)));
    }
    final cbrtT = _intCbrt(target);
    if (cbrtT != null && cbrtT >= 2 && cbrtT <= 10) {
      candidates.add(_StartOpPair(cbrtT, _FwdOp('^3', (v) => v * v * v)));
    }
    if (target >= 2 && target <= 20) {
      final s = target * target;
      candidates.add(_StartOpPair(s, _FwdOp('√', (v) => _intSqrt(v) ?? v)));
    }
    if (target % 5 == 0) {
      final s = (target ~/ 5) * 4;
      if (s >= 4 && s % 4 == 0 && (s * 5 ~/ 4) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('+25%', (v) => v * 5 ~/ 4)));
      }
    }
    if (target % 3 == 0) {
      final s = (target ~/ 3) * 4;
      if (s >= 4 && s % 4 == 0 && (s * 3 ~/ 4) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('-25%', (v) => v * 3 ~/ 4)));
      }
    }
    if (target % 3 == 0) {
      final s = (target ~/ 3) * 2;
      if (s >= 2 && s % 2 == 0 && (s * 3 ~/ 2) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('+50%', (v) => v * 3 ~/ 2)));
      }
    }
    if (target % 3 == 0) {
      final s = (target ~/ 3) * 4;
      if (s >= 4 && s % 4 == 0 && (s * 3 ~/ 4) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('×3/4', (v) => v * 3 ~/ 4)));
      }
    }
    if (target % 2 == 0) {
      final s = (target ~/ 2) * 3;
      if (s >= 3 && s % 3 == 0 && (s * 2 ~/ 3) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('×2/3', (v) => v * 2 ~/ 3)));
      }
    }
    if (candidates.isEmpty) {
      final s = target - 5;
      final start = s >= 1 ? s : target + 5;
      final op = s >= 1 ? _FwdOp('+5', (v) => v + 5) : _FwdOp('-5', (v) => v - 5);
      return _StartOpPair(start, op);
    }
    final friendly = candidates.where((c) => c.start >= 1 && c.start <= 120).toList();
    final pool = friendly.isNotEmpty ? friendly : candidates;
    return pool[_rng.nextInt(pool.length)];
  }

  _FwdOp _pickOp(int cur, {bool preferSimple = false}) {
    final candidates = <_FwdOp>[];
    for (int i = 0; i < 4; i++) {
      final n = _rng.nextInt(18) + 2;
      candidates.add(_FwdOp('+$n', (v) => v + n));
    }
    if (cur > 5) {
      final maxN = min(18, cur - 1);
      if (maxN >= 2) {
        for (int i = 0; i < 3; i++) {
          final n = _rng.nextInt(maxN - 1) + 2;
          candidates.add(_FwdOp('-$n', (v) => v - n));
        }
      }
    }
    for (final m in [2, 3, 4, 5, 6, 7, 8, 9]) {
      if (cur * m <= 350) candidates.add(_FwdOp('×$m', (v) => v * m));
    }
    for (int d = 2; d <= 12; d++) {
      if (cur % d == 0 && cur ~/ d >= 1) {
        candidates.add(_FwdOp('÷$d', (v) => v ~/ d));
      }
    }
    if (cur >= 2 && cur <= 12) candidates.add(_FwdOp('^2', (v) => v * v));
    if (cur >= 2 && cur <= 5) candidates.add(_FwdOp('^3', (v) => v * v * v));
    final r = _intSqrt(cur);
    if (r != null && r >= 2) {
      candidates.add(_FwdOp('√', (v) => _intSqrt(v) ?? v));
      if (cur >= 36) candidates.add(_FwdOp('√', (v) => _intSqrt(v) ?? v));
    }
    if (cur % 4 == 0) {
      candidates.add(_FwdOp('+25%', (v) => v * 5 ~/ 4));
      candidates.add(_FwdOp('-25%', (v) => v * 3 ~/ 4));
      candidates.add(_FwdOp('×3/4', (v) => v * 3 ~/ 4));
    }
    if (cur % 2 == 0) {
      candidates.add(_FwdOp('+50%', (v) => v * 3 ~/ 2));
      candidates.add(_FwdOp('-50%', (v) => v ~/ 2));
    }
    if (cur % 3 == 0) {
      candidates.add(_FwdOp('×2/3', (v) => v * 2 ~/ 3));
    }

    if (preferSimple) {
      final simple = candidates.where((c) => c.label.startsWith('+') || c.label.startsWith('-') || c.label.startsWith('×')).toList();
      if (simple.isNotEmpty) return simple[_rng.nextInt(simple.length)];
    }
    if (cur > 200) {
      final shrink = candidates.where((c) =>
          c.label.startsWith('-') ||
          c.label.startsWith('÷') ||
          c.label == '√' ||
          c.label == '×3/4' ||
          c.label == '×2/3' ||
          c.label == '-50%' ||
          c.label == '-25%').toList();
      if (shrink.isNotEmpty) return shrink[_rng.nextInt(shrink.length)];
    }
    if (candidates.isEmpty) return _FwdOp('+${_rng.nextInt(9) + 1}', (v) => v + 2);
    return candidates[_rng.nextInt(candidates.length)];
  }

  _FwdOp _pickShrinkOp(int cur) {
    final opts = <_FwdOp>[];
    for (int d = 2; d <= 12; d++) {
      if (cur % d == 0 && cur ~/ d >= 1) opts.add(_FwdOp('÷$d', (v) => v ~/ d));
    }
    if (cur > 10) opts.add(_FwdOp('-${min(9, cur - 1)}', (v) => v - min(9, v - 1)));
    final r = _intSqrt(cur);
    if (r != null && r >= 2) opts.add(_FwdOp('√', (v) => _intSqrt(v) ?? v));
    if (cur % 2 == 0) opts.add(_FwdOp('-50%', (v) => v ~/ 2));
    if (opts.isEmpty) return _FwdOp('-1', (v) => v > 1 ? v - 1 : v);
    return opts[_rng.nextInt(opts.length)];
  }

  int? _intSqrt(int n) {
    if (n < 0) return null;
    final r = sqrt(n).round();
    return r * r == n ? r : null;
  }

  int? _intCbrt(int n) {
    if (n < 0) {
      final r = _intCbrt(-n);
      return r == null ? null : -r;
    }
    final r = pow(n, 1 / 3).round();
    return r * r * r == n ? r : null;
  }

  // ---- layout ----

  void _layoutIntersecting(List<_Node> nodes, List<_Edge> edges, {required int mainLen, required List<String> mergeTargets}) {
    // Main chain along middle row.
    for (int i = 0; i < mainLen; i++) {
      final id = 'm_n$i';
      final node = nodes.where((n) => n.id == id).firstOrNull;
      if (node == null) continue;
      final x = mainLen == 1 ? 0.5 : i / (mainLen - 1);
      node.pos = Offset(x, 0.5);
    }

    // Group branch nodes by prefix (b1_, b2_, ...)
    final branchPrefixes = nodes
        .map((n) => n.id)
        .where((id) => id.startsWith('b') && id.contains('_n'))
        .map((id) => id.split('_').first)
        .toSet()
        .toList()
      ..sort((a, b) {
        final ai = int.tryParse(a.substring(1)) ?? 0;
        final bi = int.tryParse(b.substring(1)) ?? 0;
        return ai.compareTo(bi);
      });

    for (int bi = 0; bi < branchPrefixes.length; bi++) {
      final prefix = branchPrefixes[bi];
      final bNodes = nodes.where((n) => n.id.startsWith('${prefix}_')).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      if (bNodes.isEmpty) continue;

      // find where this branch connects
      final branchEdge = edges.firstWhere(
        (e) => e.from.startsWith('${prefix}_') && !e.to.startsWith('${prefix}_'),
        orElse: () => edges.firstWhere((e) => e.from.startsWith('${prefix}_'), orElse: () => edges.first),
      );
      final target = nodes.where((n) => n.id == branchEdge.to).firstOrNull;
      final targetX = target?.pos.dx ?? 0.5;
      // alternate above/below, spread vertically by layer for many threads
      final layer = bi ~/ 2;
      final layerStep = 0.16;
      final y = bi.isEven ? (0.30 - layer * layerStep).clamp(0.06, 0.44) : (0.70 + layer * layerStep).clamp(0.56, 0.94);

      for (int j = 0; j < bNodes.length; j++) {
        final t = bNodes.length == 1 ? 0.0 : j / bNodes.length;
        final x = 0.05 + t * (targetX - 0.15);
        bNodes[j].pos = Offset(x.clamp(0.04, max(0.04, targetX - 0.06)), y);
      }
    }

    // For very dense graphs, normalize y to avoid overlap
    _normalizePositions(nodes);
  }

  void _normalizePositions(List<_Node> nodes) {
    if (nodes.isEmpty) return;
    double minY = 1, maxY = 0;
    for (final n in nodes) {
      if (n.pos.dy < minY) minY = n.pos.dy;
      if (n.pos.dy > maxY) maxY = n.pos.dy;
    }
    if (maxY - minY < 0.2) {
      // spread out
      for (final n in nodes) {
        n.pos = Offset(n.pos.dx, 0.2 + (n.pos.dy - minY) * 0.6 / max(0.01, maxY - minY));
      }
    }
  }

  // -------------------- GAMEPLAY --------------------

  void _submit() {
    if (_puzzle == null || _solved) return;
    bool allCorrect = true;
    bool anyEmpty = false;
    for (final id in _puzzle!.startIds) {
      final raw = _startCtrls[id]?.text.trim() ?? '';
      if (raw.isEmpty) {
        anyEmpty = true;
        allCorrect = false;
        continue;
      }
      final val = int.tryParse(raw);
      final expected = _puzzle!.node(id).value;
      final ok = val == expected;
      _startCorrect[id] = ok;
      if (!ok) allCorrect = false;
    }
    if (anyEmpty && !allCorrect) {
      setState(() => _feedback = 'fill');
      return;
    }
    if (allCorrect) {
      _timer?.cancel();
      final base = 100 + _puzzle!.edges.length * 10;
      final timeBonus = _settings.timerEnabled ? _timeLeft * 2 : 0;
      final gain = base + timeBonus;
      setState(() {
        _solved = true;
        _score += gain;
        _feedback = 'correct';
        _phase = _Phase.result;
        _showSolution = true;
      });
    } else {
      setState(() {
        _feedback = 'wrong';
        if (_settings.timerEnabled) {
          _timeLeft = max(0, _timeLeft - _penaltySeconds);
          if (_timeLeft == 0) {
            _timer?.cancel();
            _phase = _Phase.result;
            _feedback = 'timeout';
            _showSolution = true;
          }
        }
      });
    }
  }

  void _nextRound() {
    if (_feedback == 'timeout' || _feedback == 'gaveup') {
      HighScoreService.instance.saveScore('arithmetic_threads', _score);
      setState(() => _phase = _Phase.setup);
      return;
    }
    if (_solved) {
      setState(() => _round++);
      _newRound();
      return;
    }
    // retry same puzzle after wrong (no timer reset unless already handled)
    setState(() {
      _feedback = '';
      for (final k in _startCorrect.keys) {
        _startCorrect[k] = null;
      }
    });
  }

  void _giveUp() {
    _timer?.cancel();
    HighScoreService.instance.saveScore('arithmetic_threads', _score);
    setState(() {
      _phase = _Phase.result;
      _feedback = 'gaveup';
      _showSolution = true;
    });
  }

  String _formatTime(int s) {
    final m = s ~/ 60;
    final sec = s % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }

  // -------------------- UI --------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final primary = theme.colorScheme.primary;

    return Scaffold(
      appBar: GameScaffold.appBar(
        title: l10n.arithmeticThreads,
        onSettings: _phase == _Phase.playing ? _openSettings : null,
        settingsTooltip: l10n.settings,
        actions: [
          if (_phase == _Phase.playing)
            GameScaffold.scoreAction(context: context, primary: primary, text: l10n.scoreLabel(_score)),
        ],
      ),
      body: Container(
        decoration: GameScaffold.background(isLight),
        child: SafeArea(
          child: GameScaffold.constrained(
            maxWidth: 980,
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
    switch (_phase) {
      case _Phase.setup:
        return _buildSetup(l10n, theme, isLight, primary);
      case _Phase.playing:
        return _buildPlaying(l10n, theme, isLight, primary);
      case _Phase.result:
        return _buildResult(l10n, theme, isLight, primary);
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
              colors: [Color(0xFF22D3EE), Color(0xFF818CF8), Color(0xFFF472B6)],
            ).createShader(b),
            child: Text(
              l10n.arithmeticThreads,
              style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.arithmeticThreadsDesc,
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
                GameSettingsWidgets.sectionLabel(theme, primary, l10n.threads, icon: Icons.account_tree_outlined),
                GameSettingsWidgets.sliderTile(
                  theme: theme,
                  isLight: isLight,
                  primary: primary,
                  label: l10n.threadsCount(_draft.threadCount),
                  value: _draft.threadCount.toDouble(),
                  min: 1,
                  max: _maxThreads.toDouble(),
                  divisions: _maxThreads - 1,
                  displayValue: '${_draft.threadCount}',
                  onChanged: (v) => setState(() {
                    final count = v.round();
                    _draft = _draft.copyWith(
                      threadCount: count,
                      intersecting: count > 1 ? _draft.intersecting : false,
                    );
                  }),
                ),
                const SizedBox(height: 6),
                GameSettingsWidgets.sliderTile(
                  theme: theme,
                  isLight: isLight,
                  primary: primary,
                  label: l10n.stepsPerThread(_draft.stepsPerThread),
                  value: _draft.stepsPerThread.toDouble(),
                  min: 2,
                  max: _maxSteps.toDouble(),
                  divisions: _maxSteps - 2,
                  displayValue: '${_draft.stepsPerThread}',
                  onChanged: (v) => setState(() => _draft = _draft.copyWith(stepsPerThread: v.round())),
                ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: _draft.threadCount > 1 ? 1.0 : 0.45,
                  child: IgnorePointer(
                    ignoring: _draft.threadCount <= 1,
                    child: GameSettingsWidgets.switchTile(
                      theme: theme,
                      isLight: isLight,
                      primary: primary,
                      title: l10n.intersectingThreads,
                      subtitle: l10n.intersectingThreadsHint,
                      value: _draft.intersecting && _draft.threadCount > 1,
                      onChanged: (v) => setState(() => _draft = _draft.copyWith(intersecting: v)),
                    ),
                  ),
                ),
                if (_draft.intersecting && _draft.threadCount > 1) ...[
                  const SizedBox(height: 10),
                  GameSettingsWidgets.sliderTile(
                    theme: theme,
                    isLight: isLight,
                    primary: primary,
                    label: l10n.sharedNodes(_draft.sharedNodes),
                    value: _draft.sharedNodes.toDouble(),
                    min: 1,
                    max: _maxShared.toDouble(),
                    divisions: _maxShared - 1,
                    displayValue: '${_draft.sharedNodes}',
                    onChanged: (v) => setState(() => _draft = _draft.copyWith(sharedNodes: v.round())),
                  ),
                ],
                const SizedBox(height: 16),
                Divider(color: primary.withOpacity(0.15), height: 1),
                const SizedBox(height: 14),
                GameSettingsWidgets.sectionLabel(theme, primary, l10n.timer, icon: Icons.timer_outlined),
                GameTimerSettings(
                  theme: theme,
                  isLight: isLight,
                  primary: primary,
                  enabled: _draft.timerEnabled,
                  seconds: _draft.timerSeconds,
                  onEnabledChanged: (v) => setState(() => _draft = _draft.copyWith(timerEnabled: v)),
                  onSecondsChanged: (v) => setState(() => _draft = _draft.copyWith(timerSeconds: v)),
                  timerLabel: l10n.timerEnabled,
                  timerHint: l10n.timerEnabledHint,
                  secondsLabel: l10n.timerSeconds,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.lightbulb_outline, color: primary, size: 18),
                  const SizedBox(width: 8),
                  Text(l10n.discoMathHowTo, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
                ]),
                const SizedBox(height: 10),
                Text(l10n.arithmeticThreadsHowTo,
                    style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black87 : Colors.white70, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          GameScaffold.primaryButton(
            label: l10n.startGame,
            icon: Icons.play_arrow_rounded,
            primary: primary,
            onPressed: _startGame,
          ),
        ],
      ),
    );
  }

  Widget _buildPlaying(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final puzzle = _puzzle!;
    final danger = _settings.timerEnabled && _timeLeft <= 10;
    return SingleChildScrollView(
      key: const ValueKey('playing'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (_settings.timerEnabled)
                _pill(
                  isLight: isLight,
                  color: danger ? Colors.redAccent : primary,
                  icon: Icons.timer_outlined,
                  label: _formatTime(_timeLeft),
                  bold: true,
                ),
              if (_settings.timerEnabled) const SizedBox(width: 8),
              _pill(isLight: isLight, color: primary, icon: Icons.flag_outlined, label: l10n.roundN(_round)),
              const SizedBox(width: 8),
              _pill(isLight: isLight, color: Colors.tealAccent.shade700, icon: Icons.account_tree_outlined, label: '${puzzle.startIds.length}'),
              const Spacer(),
              _pill(isLight: isLight, color: Colors.amber, icon: Icons.stars_rounded, label: '$_score'),
            ],
          ),
          const SizedBox(height: 14),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_tree_outlined, color: primary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l10n.arithmeticThreadsFindStart,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    Text(l10n.arithmeticThreadsTapNode,
                        style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 10),
                _buildGraph(l10n, theme, isLight, primary, puzzle),
                if (puzzle.nodes.length > 18) ...[
                  const SizedBox(height: 8),
                  Text('Pinch/drag to pan & zoom',
                      style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black45 : Colors.white54, fontSize: 11)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          GameScaffold.glass(
            isLight: isLight,
            primary: primary,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.arithmeticThreadsYourAnswer,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
                const SizedBox(height: 4),
                Text(l10n.arithmeticThreadsEnterStart,
                    style: theme.textTheme.bodySmall?.copyWith(color: isLight ? Colors.black54 : Colors.white60)),
                const SizedBox(height: 14),
                ...puzzle.startIds.map((id) => _startInputRow(l10n, theme, isLight, primary, puzzle, id)),
                if (_feedback == 'wrong')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _settings.timerEnabled
                              ? l10n.arithmeticThreadsWrongPenalty(_penaltySeconds)
                              : l10n.wrong,
                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ]),
                  ),
                if (_feedback == 'fill')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(l10n.arithmeticThreadsFillAll,
                        style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GameScaffold.secondaryButton(
                  label: l10n.arithmeticThreadsGiveUp,
                  icon: Icons.flag_outlined,
                  isLight: isLight,
                  onPressed: _giveUp,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: GameScaffold.primaryButton(
                  label: l10n.submit,
                  icon: Icons.check_circle_outline,
                  primary: primary,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill({required bool isLight, required Color color, required IconData icon, required String label, bool bold = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(isLight ? 0.12 : 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.6)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontWeight: bold ? FontWeight.w900 : FontWeight.w700, fontSize: bold ? 16 : 13)),
      ]),
    );
  }

  Widget _startInputRow(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Puzzle puzzle, String id) {
    final node = puzzle.node(id);
    final ctrl = _startCtrls[id]!;
    final correct = _startCorrect[id];
    final color = correct == true ? Colors.greenAccent : (correct == false ? Colors.redAccent : primary);
    final label = node.label.isNotEmpty ? node.label : id.toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.7)),
            ),
            child: Center(
              child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 13)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                hintText: '?',
                filled: true,
                fillColor: isLight ? Colors.white : const Color(0xFF0F172A).withOpacity(0.5),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color.withOpacity(0.3))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color.withOpacity(0.4))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: 2)),
                suffixIcon: correct == null
                    ? null
                    : Icon(correct ? Icons.check_circle : Icons.cancel, color: correct ? Colors.greenAccent : Colors.redAccent),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGraph(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Puzzle puzzle) {
    final nodeCount = puzzle.nodes.length;
    final threadCount = puzzle.startIds.length;
    final height = (threadCount <= 2)
        ? 200.0
        : (threadCount <= 6)
            ? 300.0
            : (threadCount <= 12)
                ? 420.0
                : min(1000.0, 220.0 + threadCount * 22.0);
    return LayoutBuilder(builder: (context, constraints) {
      final baseW = max(constraints.maxWidth, 320.0);
      final w = nodeCount > 20 ? max(baseW, nodeCount * 48.0) : baseW;
      final h = height;
      final nodeR = nodeCount > 30 ? 24.0 : (nodeCount > 15 ? 28.0 : 34.0);
      Offset toCanvas(Offset p) {
        final padX = nodeR + 18;
        final padY = nodeR + 16;
        return Offset(
          padX + p.dx * (w - padX * 2),
          padY + p.dy * (h - padY * 2),
        );
      }

      final positions = <String, Offset>{};
      for (final n in puzzle.nodes) {
        positions[n.id] = toCanvas(n.pos);
      }

      final graph = SizedBox(
        width: w,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _GraphPainter(
                  edges: puzzle.edges,
                  positions: positions,
                  nodeRadius: nodeR,
                  lineColor: isLight ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  arrowColor: primary,
                  badgeBg: isLight ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                  badgeBorder: primary.withOpacity(0.6),
                  badgeText: isLight ? const Color(0xFF0F172A) : Colors.white,
                ),
              ),
            ),
            ...puzzle.nodes.map((n) {
              final pos = positions[n.id]!;
              return Positioned(
                left: pos.dx - nodeR,
                top: pos.dy - nodeR,
                width: nodeR * 2,
                height: nodeR * 2,
                child: _nodeWidget(l10n, theme, isLight, primary, n, nodeR),
              );
            }),
          ],
        ),
      );

      if (nodeCount > 18 || threadCount > 6) {
        return SizedBox(
          height: min(h, 420),
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 2.5,
            boundaryMargin: const EdgeInsets.all(80),
            constrained: false,
            child: graph,
          ),
        );
      }
      return graph;
    });
  }

  Widget _nodeWidget(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Node node, double nodeR) {
    final isStart = node.isStart;
    final isEnd = node.isEnd;
    final showValue = isEnd || _showSolution || (_solved && isStart);
    Color bg;
    Color border;
    Color text;
    if (isEnd) {
      bg = const Color(0xFF22D3EE).withOpacity(0.18);
      border = const Color(0xFF22D3EE);
      text = const Color(0xFF22D3EE);
    } else if (isStart) {
      final correct = _startCorrect[node.id];
      if (correct == true || (_showSolution && _solved)) {
        bg = Colors.greenAccent.withOpacity(0.18);
        border = Colors.greenAccent;
        text = Colors.greenAccent;
      } else if (correct == false) {
        bg = Colors.redAccent.withOpacity(0.15);
        border = Colors.redAccent;
        text = Colors.redAccent;
      } else {
        bg = primary.withOpacity(0.12);
        border = primary;
        text = primary;
      }
    } else {
      final revealed = _showSolution;
      bg = revealed ? Colors.amber.withOpacity(0.12) : (isLight ? Colors.white : const Color(0xFF111827));
      border = revealed ? Colors.amber : (isLight ? Colors.black26 : Colors.white24);
      text = revealed ? Colors.amber : (isLight ? Colors.black38 : Colors.white38);
    }

    final display = showValue ? '${node.value}' : '?';
    final note = _noteCtrls[node.id]?.text.trim() ?? '';
    final absVal = node.value.abs();
    final fontSize = nodeR < 28
        ? (showValue && absVal > 999 ? 8.0 : (showValue && absVal > 99 ? 10.0 : 13.0))
        : (showValue && absVal > 999 ? 11.0 : (showValue && absVal > 99 ? 14.0 : 18.0));

    return GestureDetector(
      onTap: (!isStart && !isEnd) ? () => _openNoteDialog(l10n, theme, isLight, primary, node) : null,
      child: Tooltip(
        message: isEnd
            ? l10n.arithmeticThreadsEnd
            : (isStart ? (node.label.isNotEmpty ? node.label : l10n.arithmeticThreadsStart) : l10n.arithmeticThreadsTapToNote),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bg,
            border: Border.all(color: border, width: nodeR < 28 ? 2 : 2.5),
            boxShadow: [BoxShadow(color: border.withOpacity(0.25), blurRadius: 8, spreadRadius: 1)],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isEnd && nodeR >= 28)
                    Text(l10n.arithmeticThreadsEnd, style: TextStyle(color: text.withOpacity(0.8), fontSize: 7, fontWeight: FontWeight.w800)),
                  if (isStart && nodeR >= 28)
                    Text(node.label.isNotEmpty ? node.label : 'S', style: TextStyle(color: text.withOpacity(0.8), fontSize: 7, fontWeight: FontWeight.w800)),
                  Text(display, style: TextStyle(color: text, fontWeight: FontWeight.w900, fontSize: fontSize)),
                ],
              ),
              if (!isStart && !isEnd && note.isNotEmpty && !_showSolution)
                Positioned(
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    decoration: BoxDecoration(color: Colors.amber.withOpacity(0.9), borderRadius: BorderRadius.circular(6)),
                    child: Text(note.length > 4 ? '${note.substring(0, 4)}…' : note,
                        style: const TextStyle(fontSize: 6, fontWeight: FontWeight.bold, color: Colors.black)),
                  ),
                ),
              if (!isStart && !isEnd && note.isEmpty && !_showSolution && nodeR >= 28)
                Positioned(
                  bottom: 2,
                  child: Icon(Icons.edit_note, size: 10, color: isLight ? Colors.black26 : Colors.white24),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openNoteDialog(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Node node) async {
    final ctrl = _noteCtrls[node.id] ??= TextEditingController(text: node.note);
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isLight ? Colors.white : const Color(0xFF0F172A),
          title: Text(l10n.arithmeticThreadsScratchpad, style: TextStyle(color: isLight ? Colors.black87 : Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.arithmeticThreadsScratchpadHint,
                  style: TextStyle(fontSize: 12, color: isLight ? Colors.black54 : Colors.white60)),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                decoration: InputDecoration(
                  hintText: l10n.arithmeticThreadsNotePlaceholder,
                  filled: true,
                  fillColor: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
            ElevatedButton(
              onPressed: () {
                node.note = ctrl.text.trim();
                setState(() {});
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
  }

  Widget _buildResult(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final puzzle = _puzzle;
    final solved = _solved;
    final timeout = _feedback == 'timeout';
    final title = solved ? l10n.arithmeticThreadsCorrect : (timeout ? l10n.timeUp : l10n.arithmeticThreadsRoundOver);
    final icon = solved ? Icons.celebration : (timeout ? Icons.timer_off_outlined : Icons.flag_outlined);
    final color = solved ? Colors.greenAccent : (timeout ? Colors.redAccent : Colors.orangeAccent);

    return SingleChildScrollView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameScaffold.glass(
            isLight: isLight,
            primary: color,
            child: Column(
              children: [
                Icon(icon, color: color, size: 52),
                const SizedBox(height: 10),
                Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(l10n.scoreLabel(_score), style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                if (solved) ...[
                  const SizedBox(height: 6),
                  Text('+${100 + _puzzle!.edges.length * 10 + (_settings.timerEnabled ? _timeLeft * 2 : 0)}',
                      style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          if (puzzle != null) ...[
            const SizedBox(height: 16),
            GameScaffold.glass(
              isLight: isLight,
              primary: primary,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.visibility_outlined, color: primary, size: 18),
                      const SizedBox(width: 8),
                      Text(l10n.arithmeticThreadsSolution, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildGraph(l10n, theme, isLight, primary, puzzle),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildSolutionSteps(l10n, theme, isLight, primary, puzzle),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: GameScaffold.secondaryButton(
                  label: l10n.backToMenu,
                  icon: Icons.settings_outlined,
                  isLight: isLight,
                  onPressed: () {
                    HighScoreService.instance.saveScore('arithmetic_threads', _score);
                    _timer?.cancel();
                    setState(() => _phase = _Phase.setup);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: GameScaffold.primaryButton(
                  label: solved ? l10n.next : l10n.tryAgain,
                  icon: solved ? Icons.arrow_forward_rounded : Icons.refresh,
                  primary: primary,
                  onPressed: () {
                    if (solved) {
                      _nextRound();
                    } else {
                      _startGame();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSolutionSteps(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Puzzle puzzle) {
    final lines = <Widget>[];
    for (final startId in puzzle.startIds) {
      final path = _pathFrom(startId, puzzle);
      if (path.nodes.length < 2) continue;
      final startNode = puzzle.node(startId);
      final header = puzzle.startIds.length > 1
          ? (startNode.label.isNotEmpty ? startNode.label : startId.toUpperCase())
          : l10n.arithmeticThreadsThread;
      lines.add(Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 4),
        child: Text(header, style: TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 13)),
      ));
      final forward = StringBuffer();
      forward.write('${path.nodes.first.value}');
      for (int i = 0; i < path.edges.length; i++) {
        forward.write(' ${path.edges[i].opLabel} ');
        forward.write('${path.nodes[i + 1].value}');
      }
      lines.add(_stepLine(isLight, Icons.arrow_forward, l10n.arithmeticThreadsForward, forward.toString(), Colors.blueGrey));
      final rev = StringBuffer();
      rev.write('${path.nodes.last.value}');
      for (int i = path.edges.length - 1; i >= 0; i--) {
        final inv = _inverseLabel(path.edges[i].opLabel);
        rev.write(' $inv ');
        rev.write('${path.nodes[i].value}');
      }
      lines.add(_stepLine(isLight, Icons.arrow_back, l10n.arithmeticThreadsReverse, rev.toString(), Colors.greenAccent));
    }

    return GameScaffold.glass(
      isLight: isLight,
      primary: primary,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.school_outlined, color: primary, size: 18),
            const SizedBox(width: 8),
            Text(l10n.arithmeticThreadsStepByStep, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: primary)),
          ]),
          const SizedBox(height: 10),
          ...lines,
        ],
      ),
    );
  }

  Widget _stepLine(bool isLight, IconData icon, String label, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 12, color: isLight ? Colors.black87 : Colors.white70, height: 1.4),
                children: [
                  TextSpan(text: '$label: ', style: TextStyle(fontWeight: FontWeight.bold, color: color)),
                  TextSpan(text: text, style: const TextStyle(fontFamily: 'monospace')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  _PathResult _pathFrom(String startId, _Puzzle puzzle) {
    final nodes = <_Node>[puzzle.node(startId)];
    final pathEdges = <_Edge>[];
    var cur = startId;
    final visited = <String>{cur};
    for (int guard = 0; guard < 40; guard++) {
      final nextEdges = puzzle.edges.where((e) => e.from == cur && !visited.contains(e.to)).toList();
      if (nextEdges.isEmpty) break;
      nextEdges.sort((a, b) {
        final aMain = a.to.startsWith('m_') ? 0 : 1;
        final bMain = b.to.startsWith('m_') ? 0 : 1;
        return aMain.compareTo(bMain);
      });
      final e = nextEdges.first;
      pathEdges.add(e);
      nodes.add(puzzle.node(e.to));
      cur = e.to;
      visited.add(cur);
    }
    return _PathResult(nodes: nodes, edges: pathEdges);
  }

  String _inverseLabel(String op) {
    const pctInverse = {
      '+25%': '×4/5',
      '-25%': '×4/3',
      '+50%': '×2/3',
      '-50%': '×2',
    };
    if (pctInverse.containsKey(op)) return pctInverse[op]!;
    if (op.startsWith('+')) return '-${op.substring(1)}';
    if (op.startsWith('-')) return '+${op.substring(1)}';
    if (op.startsWith('×')) {
      final rest = op.substring(1);
      if (rest.contains('/')) {
        final parts = rest.split('/');
        if (parts.length == 2) return '×${parts[1]}/${parts[0]}';
      }
      return '÷$rest';
    }
    if (op.startsWith('÷')) return '×${op.substring(1)}';
    if (op == '^2') return '√';
    if (op == '^3') return '∛';
    if (op == '√') return '^2';
    return 'inv($op)';
  }
}

// ---------- helpers / data classes ----------

class _ChainResult {
  _ChainResult({required this.nodes, required this.edges, required this.startId, required this.endId});
  final List<_Node> nodes;
  final List<_Edge> edges;
  final String startId;
  final String endId;
}

class _StartOpPair {
  _StartOpPair(this.start, this.op);
  final int start;
  final _FwdOp op;
}

class _PathResult {
  _PathResult({required this.nodes, required this.edges});
  final List<_Node> nodes;
  final List<_Edge> edges;
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.edges,
    required this.positions,
    required this.nodeRadius,
    required this.lineColor,
    required this.arrowColor,
    required this.badgeBg,
    required this.badgeBorder,
    required this.badgeText,
  });

  final List<_Edge> edges;
  final Map<String, Offset> positions;
  final double nodeRadius;
  final Color lineColor;
  final Color arrowColor;
  final Color badgeBg;
  final Color badgeBorder;
  final Color badgeText;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final e in edges) {
      final from = positions[e.from];
      final to = positions[e.to];
      if (from == null || to == null) continue;
      _drawArrow(canvas, from, to, linePaint);
      _drawBadge(canvas, from, to, e.opLabel);
    }
  }

  void _drawArrow(Canvas canvas, Offset from, Offset to, Paint paint) {
    final dir = to - from;
    final len = dir.distance;
    if (len < 0.001) return;
    final u = Offset(dir.dx / len, dir.dy / len);
    final start = from + u * (nodeRadius + 2);
    final end = to - u * (nodeRadius + 8);
    canvas.drawLine(start, end, paint);
    const headLen = 10.0;
    const headAngle = 0.45;
    final angle = atan2(u.dy, u.dx);
    final p1 = end - Offset(cos(angle - headAngle), sin(angle - headAngle)) * headLen;
    final p2 = end - Offset(cos(angle + headAngle), sin(angle + headAngle)) * headLen;
    final headPath = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(headPath, Paint()..color = arrowColor..style = PaintingStyle.fill);
  }

  void _drawBadge(Canvas canvas, Offset from, Offset to, String label) {
    final mid = Offset((from.dx + to.dx) / 2, (from.dy + to.dy) / 2);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(color: badgeText, fontSize: 11, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    const padH = 7.0;
    const padV = 3.0;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: mid, width: tp.width + padH * 2, height: tp.height + padV * 2),
      const Radius.circular(9),
    );
    canvas.drawRRect(rect, Paint()..color = badgeBg);
    canvas.drawRRect(rect, Paint()..color = badgeBorder..style = PaintingStyle.stroke..strokeWidth = 1.1);
    tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.edges != edges || old.positions != positions || old.nodeRadius != nodeRadius;
}
