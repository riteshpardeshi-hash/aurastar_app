import 'dart:math';

import 'package:flutter/material.dart';

import '../after_hours/after_hours.dart';
import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Target Sum: pick the two numbers that add up to the target. +15 a pair, −5 a wrong pair.
/// Targets grow as you go. 40 seconds.
class TargetSumGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const TargetSumGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  /// A target and six numbers, at least two of which add up to it.
  static (int, List<int>) puzzle(Random rng, int level) {
    final target = 10 + rng.nextInt(10 + level * 5);
    final a = 1 + rng.nextInt(target - 1);
    final numbers = [a, target - a];
    while (numbers.length < 6) {
      numbers.add(1 + rng.nextInt(target - 1));
    }
    return (target, numbers..shuffle(rng));
  }

  @override
  State<TargetSumGame> createState() => _TargetSumGameState();
}

class _TargetSumGameState extends State<TargetSumGame> with ArcadeClock {
  static const _accent = AfterHours.gold;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _target = 20;
  List<int> _numbers = [4, 11, 16, 7, 9, 13];
  int? _first;
  int _level = 0;
  int _score = 0;
  int _pairs = 0;
  int _wrong = 0;
  String _message = 'Two numbers, one target';

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _level = 0;
      _score = 0;
      _pairs = 0;
      _wrong = 0;
      _message = 'Pick two';
      _next();
    });
    startClock(40, _end);
  }

  void _next() {
    final (target, numbers) = TargetSumGame.puzzle(_rng, _level);
    _target = target;
    _numbers = numbers;
    _first = null;
  }

  void _tap(int i) {
    if (_phase != ArcadePhase.playing) return;
    setState(() {
      if (_first == null) {
        _first = i;
        return;
      }
      if (_first == i) {
        _first = null;
        return;
      }
      if (_numbers[_first!] + _numbers[i] == _target) {
        _pairs++;
        _level++;
        final before = _score;
        _score += 15;
        _message = arcadeChangeLabel('Yes!', 'target-sum', before, _score);
        _next();
      } else {
        _wrong++;
        final before = _score;
        _score = max(0, _score - 5);
        _message = arcadeChangeLabel(
            '${_numbers[_first!]} + ${_numbers[i]} = ${_numbers[_first!] + _numbers[i]}', 'target-sum', before, _score);
        _first = null;
      }
    });
  }

  void _end() {
    setState(() {
      _phase = ArcadePhase.result;
      _message = 'Time!';
    });
    widget.onFinish(arcadeAura('target-sum', _score));
  }

  @override
  Widget build(BuildContext context) {
    final playing = _phase == ArcadePhase.playing;
    return ArcadeGameShell(
      title: 'Target Sum',
      eyebrow: 'MATHS',
      howTo: 'Tap the two numbers that add up to the target. +15 a pair, −5 a wrong one. Forty seconds.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  ${arcadeAura('target-sum', _score)}',
      message: _message,
      score: arcadeAura('target-sum', _score),
      resultLine: '$_pairs pairs, $_wrong wrong',
      onBack: widget.onBack,
      onStart: _start,
      // Shrinks on a small phone, so no number is cut off.
      board: LayoutBuilder(
        builder: (_, box) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: box.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'TARGET',
                  style: TextStyle(
                    color: ArcadeColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
                Text(
                  '$_target',
                  key: const Key('target-sum-target'),
                  style: const TextStyle(
                    color: _accent,
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'ClashDisplay', wordSpacing: 12.3,
                  ),
                ),
                const SizedBox(height: 18),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.4,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var i = 0; i < _numbers.length; i++)
                      GestureDetector(
                        key: Key('target-sum-$i'),
                        onTapDown: (_) => _tap(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _first == i ? ArcadeColors.text : ArcadeColors.surfaceHigh,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: ArcadeColors.border),
                          ),
                          child: Text(
                            playing || _phase == ArcadePhase.result ? '${_numbers[i]}' : '?',
                            style: TextStyle(
                              color: _first == i ? ArcadeColors.bg : ArcadeColors.text,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'SpaceGrotesk',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
