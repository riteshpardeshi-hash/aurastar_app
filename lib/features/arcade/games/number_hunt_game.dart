import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Number Hunt: tap 1 to 16 in order on a shuffled 4×4 grid, three boards in a row. A wrong
/// tap adds a second. The faster the total, the higher the score.
class NumberHuntGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const NumberHuntGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  /// Total time (penalties included) → score: 30 s scores 600, never below 50.
  static int scoreFor(int totalMs) => ((60000 - totalMs) / 50).round().clamp(50, 1200);

  @override
  State<NumberHuntGame> createState() => _NumberHuntGameState();
}

class _NumberHuntGameState extends State<NumberHuntGame> {
  static const _accent = Color(0xFFFF62B7);
  static const _boards = 3;

  late final Random _rng = widget.random ?? Random();
  final _watch = Stopwatch();
  Timer? _ticker;
  ArcadePhase _phase = ArcadePhase.intro;
  List<int> _numbers = List.generate(16, (i) => i + 1);
  int _next = 1;
  int _board = 1;
  int _penaltyMs = 0;
  int _wrong = 0;
  int _score = 0;
  int? _flashWrong;

  int get _totalMs => _watch.elapsedMilliseconds + _penaltyMs;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    _watch
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() {});
    });
    setState(() {
      _phase = ArcadePhase.playing;
      _board = 1;
      _penaltyMs = 0;
      _wrong = 0;
      _newBoard();
    });
  }

  void _newBoard() {
    _numbers = List.generate(16, (i) => i + 1)..shuffle(_rng);
    _next = 1;
  }

  void _tap(int n) {
    if (_phase != ArcadePhase.playing || n < _next) return;
    setState(() {
      if (n != _next) {
        _wrong++;
        _penaltyMs += 1000;
        _flashWrong = n;
        Future.delayed(const Duration(milliseconds: 250), () {
          if (mounted) setState(() => _flashWrong = null);
        });
        return;
      }
      _next++;
      if (_next <= 16) return;
      if (_board < _boards) {
        _board++;
        _newBoard();
        return;
      }
      _watch.stop();
      _ticker?.cancel();
      _score = NumberHuntGame.scoreFor(_totalMs);
      _phase = ArcadePhase.result;
    });
    if (_phase == ArcadePhase.result) widget.onFinish(arcadeAura('number-hunt', _score));
  }

  @override
  Widget build(BuildContext context) {
    final secs = (_totalMs / 1000).toStringAsFixed(1);
    return ArcadeGameShell(
      title: 'Number Hunt',
      eyebrow: 'SPEED',
      howTo: 'Tap 1 to 16 in order, as fast as you can. Three boards. A wrong tap adds a second.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'BOARD $_board / $_boards',
      message: switch (_phase) {
        ArcadePhase.intro => 'Find 1, then 2, then 3…',
        ArcadePhase.playing => 'Next: $_next   ·   ${secs}s',
        ArcadePhase.result => 'Done in ${secs}s',
      },
      score: arcadeAura('number-hunt', _score),
      points: _score,
      resultLine: '${secs}s total, $_wrong wrong taps',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          final side = min(box.maxWidth, box.maxHeight).clamp(0.0, 340.0);
          return SizedBox(
            width: side,
            height: side,
            child: GridView.count(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final n in _numbers)
                  GestureDetector(
                    key: Key('number-hunt-$n'),
                    onTapDown: (_) => _tap(n),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            _flashWrong == n
                                ? ArcadeColors.bad.withValues(alpha: 0.35)
                                : n < _next && _phase == ArcadePhase.playing
                                ? Colors.transparent
                                : ArcadeColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: n < _next && _phase == ArcadePhase.playing ? Colors.transparent : ArcadeColors.border,
                        ),
                      ),
                      child: Text(
                        _phase == ArcadePhase.intro ? '' : '$n',
                        style: TextStyle(
                          color: n < _next && _phase == ArcadePhase.playing ? ArcadeColors.border : ArcadeColors.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'SpaceGrotesk',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
