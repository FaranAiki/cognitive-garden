import 'dart:async';
import 'dart:math';

import 'package:cognitivegarden/core/game_scaffold.dart';
import 'package:cognitivegarden/core/high_score_service.dart';
import 'package:cognitivegarden/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Arithmetic Threads - reverse-calculation mental math puzzle.
/// Inspired by the "Arithmetic Threads" challenge.
///
/// Generator logic (forward-to-backward):
/// 1. Pick random starting integer(s) in a safe range.
/// 2. Apply N random unary operations forward, only choosing operations that
///    keep every intermediate value an exact integer (valid divisors for /,
///    perfect squares for sqrt, small bases for powers, divisible for %/fractions).
/// 3. Record the full node values and edge operations.
/// 4. Reveal only the final End node; hide Start + intermediates.
/// 5. Player mentally reverses operations to recover Start value(s).
/// For Hard mode, generate a main chain, then attach 1-2 side branches that
/// start from fresh random values and are forced to land on an existing middle
/// node by computing the required last operation in reverse from that middle.
class ArithmeticThreadsScreen extends StatefulWidget {
  const ArithmeticThreadsScreen({super.key});

  @override
  State<ArithmeticThreadsScreen> createState() => _ArithmeticThreadsScreenState();
}

enum _Phase { setup, playing, result }
enum _Difficulty { easy, medium, hard }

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
  String note = ''; // scratchpad
  Offset pos = Offset.zero; // layout position (normalized 0..1)
}

class _Edge {
  _Edge({required this.from, required this.to, required this.opLabel});
  final String from; // node id
  final String to;
  final String opLabel; // forward operation display, e.g. "+7", "×3", "√"
}

class _Puzzle {
  _Puzzle({required this.nodes, required this.edges, required this.startIds, required this.endId});
  final List<_Node> nodes;
  final List<_Edge> edges;
  final List<String> startIds; // ordered
  final String endId;

  _Node node(String id) => nodes.firstWhere((n) => n.id == id);
}

// An operation with forward apply and display. We generate forward so result is always int.
class _FwdOp {
  const _FwdOp(this.label, this.apply);
  final String label;
  final int Function(int) apply;
}

class _ArithmeticThreadsScreenState extends State<ArithmeticThreadsScreen> {
  _Phase _phase = _Phase.setup;
  _Difficulty _difficulty = _Difficulty.easy;

  _Puzzle? _puzzle;
  final Map<String, TextEditingController> _startCtrls = {};
  final Map<String, TextEditingController> _noteCtrls = {};
  final Map<String, bool?> _startCorrect = {}; // null = unchecked

  int _score = 0;
  int _round = 1;
  int _timeLeft = 90;
  Timer? _timer;
  bool _solved = false;
  bool _showSolution = false;
  String _feedback = '';

  static const int _penaltySeconds = 15;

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

  int _totalTimeFor(_Difficulty d) {
    switch (d) {
      case _Difficulty.easy:
        return 60;
      case _Difficulty.medium:
        return 90;
      case _Difficulty.hard:
        return 150;
    }
  }

  void _startGame() {
    _timer?.cancel();
    setState(() {
      _score = 0;
      _round = 1;
      _phase = _Phase.playing;
    });
    _newRound();
  }

  void _newRound() {
    _timer?.cancel();
    _disposeCtrls();
    final puzzle = _generatePuzzle(_difficulty);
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
      _timeLeft = _totalTimeFor(_difficulty);
      _solved = false;
      _showSolution = false;
      _feedback = '';
    });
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

  // -------------------- PUZZLE GENERATION --------------------
  // Forward generation guarantees integer results at every node.

  final Random _rng = Random();

  _Puzzle _generatePuzzle(_Difficulty d) {
    switch (d) {
      case _Difficulty.easy:
        return _generateLinear(steps: 4, allowPowers: false, allowRoots: false, allowPercent: false);
      case _Difficulty.medium:
        return _generateLinear(steps: 6, allowPowers: true, allowRoots: true, allowPercent: true);
      case _Difficulty.hard:
        return _generateBranching();
    }
  }

  _Puzzle _generateLinear({
    required int steps,
    required bool allowPowers,
    required bool allowRoots,
    required bool allowPercent,
  }) {
    final startVal = _rng.nextInt(25) + 1;
    final values = <int>[startVal];
    final ops = <_FwdOp>[];
    int cur = startVal;
    for (int i = 0; i < steps; i++) {
      final op = _pickOp(cur,
          allowPowers: allowPowers, allowRoots: allowRoots, allowPercent: allowPercent, preferSimple: i < 1);
      cur = op.apply(cur);
      // keep values in a sane range; if it blows up, bias down next
      if (cur.abs() > 500) {
        // redo this step with a shrinking op
        cur = values.last;
        final shrink = _pickShrinkOp(cur);
        cur = shrink.apply(cur);
        ops.add(shrink);
        values.add(cur);
        continue;
      }
      if (cur == 0) cur = 1; // avoid zero traps
      ops.add(op);
      values.add(cur);
    }

    // Build nodes: n0=start ... nN=end
    final nodes = <_Node>[];
    for (int i = 0; i < values.length; i++) {
      final isStart = i == 0;
      final isEnd = i == values.length - 1;
      nodes.add(_Node(
        id: 'n$i',
        value: values[i],
        isStart: isStart,
        isEnd: isEnd,
        label: isStart ? 'START' : (isEnd ? 'END' : ''),
      ));
    }
    final edges = <_Edge>[];
    for (int i = 0; i < ops.length; i++) {
      edges.add(_Edge(from: 'n$i', to: 'n${i + 1}', opLabel: ops[i].label));
    }
    _layoutLinear(nodes);
    return _Puzzle(nodes: nodes, edges: edges, startIds: ['n0'], endId: 'n${values.length - 1}');
  }

  // Hard: main chain of 5 steps (6 nodes) with 1-2 side branches joining at a middle node.
  // Total edges = 5 (main) + 2 (branch1) + (optional 1-2 branch2) = 7-9 steps.
  _Puzzle _generateBranching() {
    // Main chain: S1 -> A -> M -> B -> C -> E  (5 edges)
    final startVal = _rng.nextInt(20) + 2;
    final mainValues = <int>[startVal];
    final mainOps = <_FwdOp>[];
    int cur = startVal;
    for (int i = 0; i < 5; i++) {
      final op = _pickOp(cur, allowPowers: true, allowRoots: true, allowPercent: true, preferSimple: i == 0);
      int next = op.apply(cur);
      if (next.abs() > 400 || next == 0) {
        final shrink = _pickShrinkOp(cur);
        next = shrink.apply(cur);
        mainOps.add(shrink);
      } else {
        mainOps.add(op);
      }
      if (next == 0) next = 1;
      cur = next;
      mainValues.add(cur);
    }

    // Middle node index in main chain (intersection point) - pick index 2 or 3.
    final midIndex = 2 + _rng.nextInt(2); // 2 or 3
    final midValue = mainValues[midIndex];

    // Build main nodes
    final nodes = <_Node>[];
    for (int i = 0; i < mainValues.length; i++) {
      final isStart = i == 0;
      final isEnd = i == mainValues.length - 1;
      nodes.add(_Node(
        id: 'm$i',
        value: mainValues[i],
        isStart: isStart,
        isEnd: isEnd,
        label: isStart ? 'S1' : (isEnd ? 'END' : (i == midIndex ? 'MID' : '')),
      ));
    }
    final edges = <_Edge>[];
    for (int i = 0; i < mainOps.length; i++) {
      edges.add(_Edge(from: 'm$i', to: 'm${i + 1}', opLabel: mainOps[i].label));
    }

    final startIds = <String>['m0'];

    // Side branch 1: S2 -> X -> MID (2 edges landing on midValue)
    final branch1 = _buildBranchTo(midValue, 'b1', 'S2');
    nodes.addAll(branch1.nodes);
    edges.addAll(branch1.edges);
    startIds.add(branch1.startId);

    // Optionally side branch 2 (50%): S3 -> MID (1 edge) or 2 edges
    if (_rng.nextBool()) {
      final branch2 = _buildBranchTo(midValue, 'b2', 'S3');
      nodes.addAll(branch2.nodes);
      edges.addAll(branch2.edges);
      startIds.add(branch2.startId);
    }

    _layoutBranching(nodes, edges, midIndex: midIndex, mainLen: mainValues.length);
    return _Puzzle(nodes: nodes, edges: edges, startIds: startIds, endId: 'm${mainValues.length - 1}');
  }

  _BranchResult _buildBranchTo(int targetValue, String prefix, String startLabel) {
    // Build a small chain that ends exactly at targetValue.
    // Strategy: pick a random start, apply 1 op forward to get an intermediate,
    // then choose a final op that lands exactly on targetValue (by reverse-picking).
    // To guarantee integer: pick final op as one of the valid forward ops from some
    // intermediate that yields targetValue. Easier: generate forward 1 step from a
    // random start to get intermediate V, then see if we can reach targetValue from V
    // in 1 step; if not, set intermediate so that targetValue is reachable.
    final steps = 1 + _rng.nextInt(2); // 1 or 2 edges
    if (steps == 1) {
      // Single edge: find a start value s and op such that op(s) == targetValue.
      final pair = _pickForwardToTarget(targetValue);
      final sNode = _Node(id: '${prefix}_s', value: pair.start, isStart: true, isEnd: false, label: startLabel);
      final edge = _Edge(from: sNode.id, to: _midIdForPrefix(prefix), opLabel: pair.op.label);
      // edge.to will be fixed by caller (we use placeholder, then replace)
      return _BranchResult(nodes: [sNode], edges: [edge], startId: sNode.id);
    } else {
      // Two edges: s -> midB -> target
      final pair2 = _pickForwardToTarget(targetValue); // midB -> target
      final midBVal = pair2.start;
      final pair1 = _pickForwardToTarget(midBVal); // s -> midB
      final sNode = _Node(id: '${prefix}_s', value: pair1.start, isStart: true, isEnd: false, label: startLabel);
      final bNode = _Node(id: '${prefix}_a', value: midBVal, isStart: false, isEnd: false, label: '');
      final e1 = _Edge(from: sNode.id, to: bNode.id, opLabel: pair1.op.label);
      final e2 = _Edge(from: bNode.id, to: _midIdForPrefix(prefix), opLabel: pair2.op.label);
      return _BranchResult(nodes: [sNode, bNode], edges: [e1, e2], startId: sNode.id);
    }
  }

  // Placeholder target id used during branch construction; replaced during assembly.
  String _midIdForPrefix(String prefix) => '__MID__$prefix';

  _StartOpPair _pickForwardToTarget(int target) {
    // Find a (start, op) with op.apply(start) == target, integers only, sane start.
    final candidates = <_StartOpPair>[];
    // +n  => start + n = target => start = target-n
    for (int n = 1; n <= 20; n++) {
      final s = target - n;
      if (s >= 1 && s <= 200) candidates.add(_StartOpPair(s, _FwdOp('+$n', (v) => v + n)));
    }
    // -n => start - n = target => start = target+n
    for (int n = 1; n <= 20; n++) {
      final s = target + n;
      if (s >= 1 && s <= 200) candidates.add(_StartOpPair(s, _FwdOp('-$n', (v) => v - n)));
    }
    // *n => start*n = target
    for (int n = 2; n <= 9; n++) {
      if (target % n == 0) {
        final s = target ~/ n;
        if (s >= 1 && s <= 200) candidates.add(_StartOpPair(s, _FwdOp('×$n', (v) => v * n)));
      }
    }
    // /n => start/n = target => start = target*n
    for (int n = 2; n <= 9; n++) {
      final s = target * n;
      if (s >= 1 && s <= 300) candidates.add(_StartOpPair(s, _FwdOp('÷$n', (v) => v ~/ n)));
    }
    // ^2 => start^2 = target
    final sqrtT = _intSqrt(target);
    if (sqrtT != null && sqrtT >= 2 && sqrtT <= 20) {
      final s = sqrtT;
      candidates.add(_StartOpPair(s, _FwdOp('^2', (v) => v * v)));
    }
    // ^3
    final cbrtT = _intCbrt(target);
    if (cbrtT != null && cbrtT >= 2 && cbrtT <= 10) {
      candidates.add(_StartOpPair(cbrtT, _FwdOp('^3', (v) => v * v * v)));
    }
    // sqrt => sqrt(start) = target => start = target^2
    if (target >= 2 && target <= 20) {
      final s = target * target;
      candidates.add(_StartOpPair(s, _FwdOp('√', (v) => _intSqrt(v) ?? v)));
    }
    // +25% => start*5/4 = target
    if (target % 5 == 0) {
      final s = (target ~/ 5) * 4;
      if (s >= 4 && s % 4 == 0 && (s * 5 ~/ 4) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('+25%', (v) => v * 5 ~/ 4)));
      }
    }
    // -25% => start*3/4 = target
    if (target % 3 == 0) {
      final s = (target ~/ 3) * 4;
      if (s >= 4 && s % 4 == 0 && (s * 3 ~/ 4) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('-25%', (v) => v * 3 ~/ 4)));
      }
    }
    // +50% => start*3/2 = target
    if (target % 3 == 0) {
      final s = (target ~/ 3) * 2;
      if (s >= 2 && s % 2 == 0 && (s * 3 ~/ 2) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('+50%', (v) => v * 3 ~/ 2)));
      }
    }
    // x 3/4
    if (target % 3 == 0) {
      final s = (target ~/ 3) * 4;
      if (s >= 4 && s % 4 == 0 && (s * 3 ~/ 4) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('×3/4', (v) => v * 3 ~/ 4)));
      }
    }
    // x 2/3
    if (target % 2 == 0) {
      final s = (target ~/ 2) * 3;
      if (s >= 3 && s % 3 == 0 && (s * 2 ~/ 3) == target) {
        candidates.add(_StartOpPair(s, _FwdOp('×2/3', (v) => v * 2 ~/ 3)));
      }
    }

    if (candidates.isEmpty) {
      // Fallback: +n
      final s = target - 5;
      final start = s >= 1 ? s : target + 5;
      final op = s >= 1 ? _FwdOp('+5', (v) => v + 5) : _FwdOp('-5', (v) => v - 5);
      return _StartOpPair(start, op);
    }
    // Prefer starts in a friendly range
    final friendly = candidates.where((c) => c.start >= 1 && c.start <= 120).toList();
    final pool = friendly.isNotEmpty ? friendly : candidates;
    return pool[_rng.nextInt(pool.length)];
  }

  // ---- op picking for forward generation ----

  _FwdOp _pickOp(
    int cur, {
    required bool allowPowers,
    required bool allowRoots,
    required bool allowPercent,
    bool preferSimple = false,
  }) {
    final candidates = <_FwdOp>[];
    // +
    for (int i = 0; i < 4; i++) {
      final n = _rng.nextInt(18) + 2;
      candidates.add(_FwdOp('+$n', (v) => v + n));
    }
    // -
    if (cur > 5) {
      final maxN = min(18, cur - 1);
      if (maxN >= 2) {
        for (int i = 0; i < 3; i++) {
          final n = _rng.nextInt(maxN - 1) + 2;
          candidates.add(_FwdOp('-$n', (v) => v - n));
        }
      }
    }
    // *
    for (final m in [2, 3, 4, 5, 6, 7, 8, 9]) {
      if (cur * m <= 350) candidates.add(_FwdOp('×$m', (v) => v * m));
    }
    // /
    for (int d = 2; d <= 12; d++) {
      if (cur % d == 0 && cur ~/ d >= 1) {
        candidates.add(_FwdOp('÷$d', (v) => v ~/ d));
      }
    }

    if (allowPowers) {
      if (cur >= 2 && cur <= 12) candidates.add(_FwdOp('^2', (v) => v * v));
      if (cur >= 2 && cur <= 5) candidates.add(_FwdOp('^3', (v) => v * v * v));
    }
    if (allowRoots) {
      final r = _intSqrt(cur);
      if (r != null && r >= 2) {
        candidates.add(_FwdOp('√', (v) => _intSqrt(v) ?? v));
        if (cur >= 36) candidates.add(_FwdOp('√', (v) => _intSqrt(v) ?? v));
      }
    }
    if (allowPercent) {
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
    }

    if (preferSimple) {
      final simple = candidates.where((c) => c.label.startsWith('+') || c.label.startsWith('-') || c.label.startsWith('×')).toList();
      if (simple.isNotEmpty) return simple[_rng.nextInt(simple.length)];
    }
    // Avoid runaway growth
    if (cur > 200) {
      final shrink = candidates.where((c) => c.label.startsWith('-') || c.label.startsWith('÷') || c.label == '√' || c.label.contains('%') && c.label.startsWith('-') || c.label == '×3/4' || c.label == '×2/3').toList();
      if (shrink.isNotEmpty) return shrink[_rng.nextInt(shrink.length)];
    }
    if (candidates.isEmpty) return _FwdOp('+${_rng.nextInt(9) + 1}', (v) => v + (_rng.nextInt(9) + 1));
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

  void _layoutLinear(List<_Node> nodes) {
    // Horizontal chain: left (start) to right (end)
    final n = nodes.length;
    for (int i = 0; i < n; i++) {
      final x = n == 1 ? 0.5 : i / (n - 1);
      nodes[i].pos = Offset(x, 0.5);
    }
  }

  void _layoutBranching(List<_Node> nodes, List<_Edge> edges, {required int midIndex, required int mainLen}) {
    // Main chain along middle row y=0.5, x spread 0..1
    for (int i = 0; i < mainLen; i++) {
      final x = mainLen == 1 ? 0.5 : i / (mainLen - 1);
      final node = nodes.firstWhere((n) => n.id == 'm$i');
      node.pos = Offset(x, 0.5);
    }
    final midNode = nodes.firstWhere((n) => n.id == 'm$midIndex');
    final midX = midNode.pos.dx;

    // Place branch nodes. Branches that end at __MID__<prefix> go above/below mid.
    // Collect branch prefixes.
    final prefixes = <String>{};
    for (final e in edges) {
      if (e.to.startsWith('__MID__')) {
        prefixes.add(e.to.replaceFirst('__MID__', ''));
      } else if (e.from.startsWith('b') && e.from.contains('_')) {
        prefixes.add(e.from.split('_').first);
      }
    }
    // But better: infer from node ids
    final branchPrefixes = nodes
        .map((n) => n.id)
        .where((id) => id.startsWith('b') && id.contains('_'))
        .map((id) => id.split('_').first)
        .toSet()
        .toList()
      ..sort();

    // Fix edges pointing to placeholder mid
    final midId = 'm$midIndex';
    for (int i = 0; i < edges.length; i++) {
      final e = edges[i];
      if (e.to.startsWith('__MID__')) {
        edges[i] = _Edge(from: e.from, to: midId, opLabel: e.opLabel);
      }
    }

    // Position each branch. Alternate above/below.
    for (int bi = 0; bi < branchPrefixes.length; bi++) {
      final prefix = branchPrefixes[bi];
      final bNodes = nodes.where((n) => n.id.startsWith('${prefix}_')).toList();
      // order: *_s then *_a etc
      bNodes.sort((a, b) => a.id.compareTo(b.id));
      final y = bi.isEven ? 0.15 : 0.85;
      // Spread horizontally from left side toward midX
      for (int j = 0; j < bNodes.length; j++) {
        final t = bNodes.length == 1 ? 0.0 : j / (bNodes.length); // end before mid
        final x = 0.05 + t * (midX - 0.15);
        bNodes[j].pos = Offset(x.clamp(0.05, midX - 0.08), y);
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
      final gain = 100 + _timeLeft * 2 + (_puzzle!.edges.length * 10);
      setState(() {
        _solved = true;
        _score += gain;
        _feedback = 'correct';
        _phase = _Phase.result;
      });
    } else {
      // wrong: penalty
      setState(() {
        _timeLeft = max(0, _timeLeft - _penaltySeconds);
        _feedback = 'wrong';
        if (_timeLeft == 0) {
          _timer?.cancel();
          _phase = _Phase.result;
          _feedback = 'timeout';
        }
      });
    }
  }

  void _nextRound() {
    if (_feedback == 'timeout' || (!_solved && _timeLeft == 0)) {
      // game over -> back to setup
      HighScoreService.instance.saveScore('arithmetic_threads', _score);
      setState(() => _phase = _Phase.setup);
      return;
    }
    setState(() => _round++);
    _newRound();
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
      appBar: AppBar(
        title: Text(l10n.arithmeticThreads),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_phase == _Phase.playing)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(l10n.scoreLabel(_score),
                    style: theme.textTheme.titleMedium?.copyWith(color: primary, fontWeight: FontWeight.bold)),
              ),
            ),
        ],
      ),
      body: Container(
        decoration: GameScaffold.background(isLight),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _buildPhase(l10n, theme, isLight, primary),
              ),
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
                Text(l10n.difficulty,
                    style: theme.textTheme.titleSmall?.copyWith(color: primary, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                _difficultyOption(l10n, theme, isLight, primary, _Difficulty.easy,
                    l10n.arithmeticThreadsEasy, l10n.arithmeticThreadsEasyDesc, Icons.looks_one_outlined),
                const SizedBox(height: 8),
                _difficultyOption(l10n, theme, isLight, primary, _Difficulty.medium,
                    l10n.arithmeticThreadsMedium, l10n.arithmeticThreadsMediumDesc, Icons.looks_two_outlined),
                const SizedBox(height: 8),
                _difficultyOption(l10n, theme, isLight, primary, _Difficulty.hard,
                    l10n.arithmeticThreadsHard, l10n.arithmeticThreadsHardDesc, Icons.hub_outlined),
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
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _startGame,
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

  Widget _difficultyOption(
    AppLocalizations l10n,
    ThemeData theme,
    bool isLight,
    Color primary,
    _Difficulty d,
    String title,
    String desc,
    IconData icon,
  ) {
    final selected = _difficulty == d;
    return GestureDetector(
      onTap: () => setState(() => _difficulty = d),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? primary.withOpacity(0.16) : (isLight ? Colors.black.withOpacity(0.03) : Colors.white.withOpacity(0.04)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? primary : (isLight ? Colors.black12 : Colors.white12), width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? primary : (isLight ? Colors.black45 : Colors.white54)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: selected ? primary : (isLight ? Colors.black87 : Colors.white))),
                const SizedBox(height: 2),
                Text(desc, style: TextStyle(fontSize: 12, color: isLight ? Colors.black54 : Colors.white60)),
              ]),
            ),
            if (selected) Icon(Icons.check_circle, color: primary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaying(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary) {
    final puzzle = _puzzle!;
    final danger = _timeLeft <= 10;
    return SingleChildScrollView(
      key: const ValueKey('playing'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top bar: timer + round + score
          Row(
            children: [
              _pill(
                isLight: isLight,
                color: danger ? Colors.redAccent : primary,
                icon: Icons.timer_outlined,
                label: _formatTime(_timeLeft),
                bold: true,
                pulse: danger,
              ),
              const SizedBox(width: 8),
              _pill(isLight: isLight, color: primary, icon: Icons.flag_outlined, label: l10n.roundN(_round)),
              const Spacer(),
              _pill(isLight: isLight, color: Colors.amber, icon: Icons.stars_rounded, label: '${l10n.score}: $_score'),
            ],
          ),
          const SizedBox(height: 14),
          // Graph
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
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Start inputs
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
                      Expanded(child: Text(l10n.arithmeticThreadsWrongPenalty(_penaltySeconds),
                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 13))),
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
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _giveUp,
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(l10n.arithmeticThreadsGiveUp),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isLight ? Colors.black54 : Colors.white70,
                      side: BorderSide(color: isLight ? Colors.black26 : Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(l10n.submit, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill({required bool isLight, required Color color, required IconData icon, required String label, bool bold = false, bool pulse = false}) {
    final child = Container(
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
    if (!pulse) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.95, end: 1.05),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      builder: (context, v, c) => Transform.scale(scale: v, child: c),
      onEnd: () {},
      child: child,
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
    // Compute layout size
    final isHard = _difficulty == _Difficulty.hard;
    final height = isHard ? 280.0 : 180.0;
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final h = height;
      const nodeR = 34.0;
      // Map normalized pos to canvas coords with padding
      Offset toCanvas(Offset p) {
        const padX = 50.0;
        const padY = 40.0;
        return Offset(
          padX + p.dx * (w - padX * 2),
          padY + p.dy * (h - padY * 2),
        );
      }

      final positions = <String, Offset>{};
      for (final n in puzzle.nodes) {
        positions[n.id] = toCanvas(n.pos);
      }

      return SizedBox(
        width: w,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // edges
            Positioned.fill(
              child: CustomPaint(
                painter: _GraphPainter(
                  nodes: puzzle.nodes,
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
            // nodes
            ...puzzle.nodes.map((n) {
              final pos = positions[n.id]!;
              return Positioned(
                left: pos.dx - nodeR,
                top: pos.dy - nodeR,
                width: nodeR * 2,
                height: nodeR * 2,
                child: _nodeWidget(l10n, theme, isLight, primary, n),
              );
            }),
          ],
        ),
      );
    });
  }

  Widget _nodeWidget(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Node node) {
    final isStart = node.isStart;
    final isEnd = node.isEnd;
    final showValue = isEnd || (_showSolution) || (_solved && isStart);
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
      // intermediate
      final revealed = _showSolution;
      bg = revealed
          ? Colors.amber.withOpacity(0.12)
          : (isLight ? Colors.white : const Color(0xFF111827));
      border = revealed ? Colors.amber : (isLight ? Colors.black26 : Colors.white24);
      text = revealed ? Colors.amber : (isLight ? Colors.black38 : Colors.white38);
    }

    final display = showValue ? '${node.value}' : '?';
    final note = _noteCtrls[node.id]?.text.trim() ?? '';

    return GestureDetector(
      onTap: (!isStart && !isEnd) ? () => _openNoteDialog(l10n, theme, isLight, primary, node) : null,
      child: Tooltip(
        message: isEnd
            ? l10n.arithmeticThreadsEnd
            : (isStart ? l10n.arithmeticThreadsStart : l10n.arithmeticThreadsTapToNote),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bg,
            border: Border.all(color: border, width: 2.5),
            boxShadow: [BoxShadow(color: border.withOpacity(0.25), blurRadius: 10, spreadRadius: 1)],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isEnd)
                    Text(l10n.arithmeticThreadsEnd, style: TextStyle(color: text.withOpacity(0.8), fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                  if (isStart)
                    Text(node.label.isNotEmpty ? node.label : 'START', style: TextStyle(color: text.withOpacity(0.8), fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                  Text(
                    display,
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w900,
                      fontSize: showValue && node.value.abs() > 999 ? 12 : 18,
                    ),
                  ),
                ],
              ),
              if (!isStart && !isEnd && note.isNotEmpty && !_showSolution)
                Positioned(
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(color: Colors.amber.withOpacity(0.9), borderRadius: BorderRadius.circular(6)),
                    child: Text(note.length > 5 ? '${note.substring(0, 5)}…' : note,
                        style: const TextStyle(fontSize: 7, fontWeight: FontWeight.bold, color: Colors.black)),
                  ),
                ),
              if (!isStart && !isEnd && note.isEmpty && !_showSolution)
                Positioned(
                  bottom: 2,
                  child: Icon(Icons.edit_note, size: 12, color: isLight ? Colors.black26 : Colors.white24),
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
                  Text('+${100 + _timeLeft * 2 + (puzzle?.edges.length ?? 0) * 10}',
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
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      HighScoreService.instance.saveScore('arithmetic_threads', _score);
                      setState(() {
                        _phase = _Phase.setup;
                        _timer?.cancel();
                      });
                    },
                    icon: const Icon(Icons.settings_outlined),
                    label: Text(l10n.backToMenu),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isLight ? Colors.black54 : Colors.white70,
                      side: BorderSide(color: isLight ? Colors.black26 : Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (solved) {
                        _nextRound();
                      } else {
                        // new game (fresh score) after fail/timeout
                        _startGame();
                      }
                    },
                    icon: Icon(solved ? Icons.arrow_forward_rounded : Icons.refresh),
                    label: Text(solved ? l10n.next : l10n.tryAgain,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSolutionSteps(AppLocalizations l10n, ThemeData theme, bool isLight, Color primary, _Puzzle puzzle) {
    // Explain reverse solution per thread/path ending at start nodes.
    // For each start node, walk forward edges to end and show reverse reasoning.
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
      // Forward description
      final forward = StringBuffer();
      forward.write('${path.nodes.first.value}');
      for (int i = 0; i < path.edges.length; i++) {
        forward.write(' ${path.edges[i].opLabel} ');
        forward.write('${path.nodes[i + 1].value}');
      }
      lines.add(_stepLine(isLight, Icons.arrow_forward, l10n.arithmeticThreadsForward, forward.toString(), Colors.blueGrey));
      // Reverse description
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
    // Follow edges forward from startId until no outgoing edge
    final nodes = <_Node>[puzzle.node(startId)];
    final pathEdges = <_Edge>[];
    var cur = startId;
    final visited = <String>{cur};
    for (int guard = 0; guard < 20; guard++) {
      final nextEdges = puzzle.edges.where((e) => e.from == cur && !visited.contains(e.to)).toList();
      if (nextEdges.isEmpty) break;
      // pick the edge that continues toward the main end (prefer main chain)
      nextEdges.sort((a, b) => a.to.startsWith('m') ? -1 : 1);
      final e = nextEdges.first;
      pathEdges.add(e);
      nodes.add(puzzle.node(e.to));
      cur = e.to;
      visited.add(cur);
    }
    return _PathResult(nodes: nodes, edges: pathEdges);
  }

  String _inverseLabel(String op) {
    // Percent/fraction ops: show reciprocal multiply for clarity.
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

class _BranchResult {
  _BranchResult({required this.nodes, required this.edges, required this.startId});
  final List<_Node> nodes;
  final List<_Edge> edges;
  final String startId;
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

// ---------- Graph painter ----------

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.nodes,
    required this.edges,
    required this.positions,
    required this.nodeRadius,
    required this.lineColor,
    required this.arrowColor,
    required this.badgeBg,
    required this.badgeBorder,
    required this.badgeText,
  });

  final List<_Node> nodes;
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
    final dir = (to - from);
    final len = dir.distance;
    if (len < 0.001) return;
    final u = Offset(dir.dx / len, dir.dy / len);
    final start = from + u * (nodeRadius + 2);
    final end = to - u * (nodeRadius + 8);

    canvas.drawLine(start, end, paint);

    // arrow head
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
        style: TextStyle(color: badgeText, fontSize: 12, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final padH = 8.0;
    final padV = 4.0;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: mid, width: tp.width + padH * 2, height: tp.height + padV * 2),
      const Radius.circular(10),
    );
    final bgPaint = Paint()..color = badgeBg..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = badgeBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(rect, bgPaint);
    canvas.drawRRect(rect, borderPaint);
    tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) => old.nodes != nodes || old.edges != edges || old.positions != positions;
}
