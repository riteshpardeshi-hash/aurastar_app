import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// True or False: is the sum right? Additions first, then subtractions, then times tables.
/// +10 a right call, −20 a wrong one, so guessing (or mashing one button) loses points:
/// only reading the sums pays. 30 seconds.
class TrueOrFalseGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const TrueOrFalseGame({
    super.key,
    required this.bestScore,
    required this.onBack,
    required this.onFinish,
    this.random,
  });

  /// One equation for the [level]-th question: (text, isTrue). A false one is off by 1–3 (or
  /// by one times-table step), so it looks plausible.
  static (String, bool) equation(Random rng, int level) {
    final kind =
        level < 4
            ? 0
            : level < 9
            ? rng.nextInt(2)
            : rng.nextInt(3);
    late int a, b, answer;
    late String op;
    switch (kind) {
      case 0:
        a = 3 + rng.nextInt(10 + level * 4);
        b = 3 + rng.nextInt(10 + level * 4);
        answer = a + b;
        op = '+';
      case 1:
        a = 10 + rng.nextInt(20 + level * 4);
        b = 2 + rng.nextInt(a - 2);
        answer = a - b;
        op = '−';
      default:
        a = 2 + rng.nextInt(11);
        b = 2 + rng.nextInt(11);
        answer = a * b;
        op = '×';
    }
    final isTrue = rng.nextBool();
    var shown = answer;
    if (!isTrue) {
      final step = op == '×' ? (rng.nextBool() ? a : b) : 1 + rng.nextInt(3);
      shown = answer + (rng.nextBool() || answer - step < 0 ? step : -step);
    }
    return ('$a $op $b = $shown', isTrue);
  }

  @override
  State<TrueOrFalseGame> createState() => _TrueOrFalseGameState();
}

class _TrueOrFalseGameState extends State<TrueOrFalseGame> with ArcadeClock {
  static const _accent = Color(0xFF5B8CFF);

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  String _equation = '7 + 5 = 12';
  bool _isTrue = true;
  int _asked = 0;
  int _score = 0;
  int _right = 0;
  int _wrong = 0;
  String _message = 'Is it true?';

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _asked = 0;
      _score = 0;
      _right = 0;
      _wrong = 0;
      _message = 'True or false?';
      _next();
    });
    startClock(30, _end);
  }

  void _next() {
    final (equation, isTrue) = TrueOrFalseGame.equation(_rng, _asked);
    _equation = equation;
    _isTrue = isTrue;
    _asked++;
  }

  void _answer(bool saysTrue) {
    if (_phase != ArcadePhase.playing) return;
    setState(() {
      if (saysTrue == _isTrue) {
        _right++;
        final before = _score;
        _score += 10;
        _message = arcadeChangeLabel('Right', 'true-or-false', before, _score);
      } else {
        _wrong++;
        final before = _score;
        _score -= 20;
        _message = arcadeChangeLabel('Wrong', 'true-or-false', before, _score);
      }
      _next();
    });
  }

  void _end() {
    setState(() {
      _phase = ArcadePhase.result;
      _message = 'Time!';
    });
    widget.onFinish(arcadeAura('true-or-false', _score));
  }

  @override
  Widget build(BuildContext context) {
    final playing = _phase == ArcadePhase.playing;
    return ArcadeGameShell(
      title: 'True or False',
      eyebrow: 'MATHS',
      howTo:
          'A sum appears. Tap TRUE if it is right, FALSE if not: +10 right, −20 wrong. Thirty seconds, sums get harder.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  ${arcadeAura('true-or-false', _score)}',
      message: _message,
      score: arcadeAura('true-or-false', _score),
      resultLine: '$_right right, $_wrong wrong',
      onBack: widget.onBack,
      onStart: _start,
      board: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            child: Text(
              _equation,
              key: const Key('true-false-equation'),
              style: const TextStyle(
                color: ArcadeColors.text,
                fontSize: 48,
                fontWeight: FontWeight.w700,
                fontFamily: 'ClashDisplay', wordSpacing: 10.6,
              ),
            ),
          ),
          const SizedBox(height: 32),
          if (playing)
            Row(
              children: [
                Expanded(
                  child: ArcadeChoiceButton(
                    key: const Key('true-false-true'),
                    label: 'TRUE',
                    color: ArcadeColors.good,
                    onTap: () => _answer(true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ArcadeChoiceButton(
                    key: const Key('true-false-false'),
                    label: 'FALSE',
                    color: ArcadeColors.bad,
                    onTap: () => _answer(false),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
