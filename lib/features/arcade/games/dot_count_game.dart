import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../after_hours/after_hours.dart';
import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Dot Count: dots flash for a moment; pick how many there were. Ten rounds, more dots and
/// shorter flashes as it goes. 50 a right answer plus up to 50 for answering fast.
class DotCountGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const DotCountGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<DotCountGame> createState() => _DotCountGameState();
}

class _DotCountGameState extends State<DotCountGame> {
  static const _accent = AfterHours.ice;
  static const _rounds = 10;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _round = 1;
  List<Offset> _dots = [];
  bool _visible = false;
  List<int> _options = [];
  int _score = 0;
  int _right = 0;
  final _answerWatch = Stopwatch();
  Timer? _hide;
  String _message = 'Count the dots';

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _round = 1;
      _score = 0;
      _right = 0;
    });
    _newRound();
  }

  void _newRound() {
    final count = 4 + _round + _rng.nextInt(3);
    // Non-overlapping dots in a unit square (positions as fractions of the board).
    final dots = <Offset>[];
    var guard = 0;
    while (dots.length < count && guard++ < 2000) {
      final p = Offset(0.08 + _rng.nextDouble() * 0.84, 0.08 + _rng.nextDouble() * 0.84);
      if (dots.every((d) => (d - p).distance > 0.15)) dots.add(p);
    }
    final n = dots.length;
    final options = {n};
    while (options.length < 4) {
      final o = n + _rng.nextInt(7) - 3;
      if (o > 0) options.add(o);
    }
    setState(() {
      _dots = dots;
      _options = options.toList()..sort();
      _visible = true;
      _message = 'Round $_round: count!';
    });
    _hide?.cancel();
    _hide = Timer(Duration(milliseconds: max(600, 1400 - _round * 80)), () {
      if (!mounted) return;
      setState(() {
        _visible = false;
        _message = 'How many?';
      });
      _answerWatch
        ..reset()
        ..start();
    });
  }

  void _answer(int n) {
    if (_phase != ArcadePhase.playing || _visible) return;
    _answerWatch.stop();
    final right = n == _dots.length;
    setState(() {
      if (right) {
        _right++;
        final bonus = max(0, 50 - _answerWatch.elapsedMilliseconds ~/ 60);
        final before = _score;
        _score += 50 + bonus;
        _message = arcadeChangeLabel('Right', 'dot-count', before, _score);
      } else {
        // Four choices: a wrong pick costs more than a lucky one earns, so guessing loses.
        final before = _score;
        _score -= 50;
        _message = arcadeChangeLabel('It was ${_dots.length}', 'dot-count', before, _score);
      }
      _visible = true; // show the dots again while the result sinks in
      _options = [];
    });
    Future<void>.delayed(const Duration(milliseconds: 800), () {
      if (!mounted || _phase != ArcadePhase.playing) return;
      if (_round == _rounds) {
        setState(() {
          _phase = ArcadePhase.result;
          _message = 'Run complete';
        });
        widget.onFinish(arcadeAura('dot-count', _score));
      } else {
        _round++;
        _newRound();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Dot Count',
      eyebrow: 'ESTIMATE',
      howTo:
          'Dots flash for a moment. Pick how many you saw. Faster answers score more; a wrong one costs 50. Ten rounds.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'ROUND $_round / $_rounds',
      message: _message,
      score: arcadeAura('dot-count', _score),
      resultLine: '$_right of $_rounds right',
      onBack: widget.onBack,
      onStart: _start,
      board: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = min(box.maxWidth, box.maxHeight).clamp(0.0, 320.0);
                return Center(
                  child: Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      color: ArcadeColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: ArcadeColors.border),
                    ),
                    child: Stack(
                      children: [
                        if (_visible)
                          for (final d in _dots)
                            Positioned(
                              left: d.dx * side - 11,
                              top: d.dy * side - 11,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(color: _accent, shape: BoxShape.circle),
                              ),
                            ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_phase == ArcadePhase.playing && !_visible && _options.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                for (final o in _options)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ArcadeChoiceButton(
                        key: Key('dot-count-$o'),
                        label: '$o',
                        color: _accent,
                        height: 56,
                        onTap: () => _answer(o),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
