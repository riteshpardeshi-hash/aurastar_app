import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/arcade_game_shell.dart';
import '../widgets/arcade_demo.dart';
import '../arcade_scoring.dart';

/// Odd Shade: one tile is a slightly different shade. Find it. The grid grows and the
/// difference fades each level; a wrong tap costs 3 seconds. 30 seconds.
class OddShadeGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const OddShadeGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<OddShadeGame> createState() => _OddShadeGameState();
}

class _OddShadeGameState extends State<OddShadeGame> with ArcadeClock {
  static const _accent = Color(0xFF48D7FF);

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _level = 0;
  int _score = 0;
  int _misses = 0;
  int _odd = 0;
  Color _base = const Color(0xFF8C6CFF);
  Color _oddColor = const Color(0xFFA48CFF);
  String _message = 'Spot the odd one out';

  int get _side => min(2 + _level ~/ 2, 6);

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _level = 0;
      _score = 0;
      _misses = 0;
      _message = 'Find it';
    });
    _newBoard();
    startClock(30, _end);
  }

  void _newBoard() {
    final hsl = HSLColor.fromAHSL(
      1,
      _rng.nextDouble() * 360,
      0.55 + _rng.nextDouble() * 0.25,
      0.42 + _rng.nextDouble() * 0.1,
    );
    final diff = max(0.035, 0.2 - _level * 0.012);
    _base = hsl.toColor();
    _oddColor = hsl.withLightness((hsl.lightness + diff).clamp(0.0, 1.0)).toColor();
    _odd = _rng.nextInt(_side * _side);
  }

  void _tap(int i) {
    if (_phase != ArcadePhase.playing) return;
    if (i != _odd) {
      // A wrong tap costs points, like every other game (it cost 3 seconds and the score never
      // moved, so it looked like nothing happened: Suhani, 11 Dec 2026). setState so the
      // message shows at once, not at the next clock tick.
      final before = _score;
      setState(() {
        _misses++;
        _score = max(0, _score - 15);
        _message = arcadeChangeLabel('Not that one', 'odd-shade', before, _score);
      });
      return;
    }
    setState(() {
      _level++;
      _score += 10 + _level * 2;
      _message = 'Level ${_level + 1}';
      _newBoard();
    });
  }

  void _end() {
    setState(() {
      _phase = ArcadePhase.result;
      _message = 'Time!';
    });
    widget.onFinish(arcadeAura('odd-shade', _score));
  }

  @override
  Widget build(BuildContext context) {
    final n = _side;
    return ArcadeGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.tap(Offset(.64, .42), 'Spot the tile that\'s a shade off'),
        ArcadeDemoStep.tap(Offset(.36, .58), 'Tap it before the clock runs out'),
      ]),
      title: 'Odd Shade',
      eyebrow: 'PERCEPTION',
      howTo: 'One tile is a shade off. Tap it. The grid grows, the difference shrinks. Wrong taps cost points.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  ${arcadeAura('odd-shade', _score)}',
      message: _message,
      score: arcadeAura('odd-shade', _score),
      resultLine: 'Reached level ${_level + 1}, $_misses misses',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          final side = min(box.maxWidth, box.maxHeight).clamp(0.0, 340.0);
          return SizedBox(
            width: side,
            height: side,
            child: GridView.count(
              crossAxisCount: n,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < n * n; i++)
                  GestureDetector(
                    key: Key('odd-shade-$i'),
                    onTapDown: (_) => _tap(i),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _phase == ArcadePhase.intro ? ArcadeColors.surface : (i == _odd ? _oddColor : _base),
                        borderRadius: BorderRadius.circular(n > 4 ? 10 : 16),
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
