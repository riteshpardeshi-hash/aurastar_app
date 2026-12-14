import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Colour Clash: a colour's name, painted in a colour. Does the paint match the word? +10 a
/// right answer, plus a streak bonus; −20 a wrong one, so guessing loses points. 30 seconds.
class ColorClashGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const ColorClashGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<ColorClashGame> createState() => _ColorClashGameState();
}

class _ColorClashGameState extends State<ColorClashGame> with ArcadeClock {
  static const _accent = Color(0xFFFF9F43);
  static const _colours = <String, Color>{
    'RED': Color(0xFFFF5A6A),
    'BLUE': Color(0xFF4D8DFF),
    'GREEN': Color(0xFF36DCA2),
    'YELLOW': Color(0xFFFFD84D),
    'PINK': Color(0xFFFF62B7),
  };

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  String _word = 'RED';
  String _ink = 'BLUE';
  int _score = 0;
  int _right = 0;
  int _wrong = 0;
  int _streak = 0;
  String _message = 'Does the colour match the word?';

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _score = 0;
      _right = 0;
      _wrong = 0;
      _streak = 0;
      _message = 'Match?';
      _next();
    });
    startClock(30, _end);
  }

  void _next() {
    final names = _colours.keys.toList();
    _word = names[_rng.nextInt(names.length)];
    if (_rng.nextBool()) {
      _ink = _word;
    } else {
      final others = names.where((n) => n != _word).toList();
      _ink = others[_rng.nextInt(others.length)];
    }
  }

  void _answer(bool saysMatch) {
    if (_phase != ArcadePhase.playing) return;
    setState(() {
      if (saysMatch == (_word == _ink)) {
        _right++;
        _streak++;
        final bonus = min(_streak ~/ 3, 5);
        final before = _score;
        _score += 10 + bonus;
        _message = arcadeChangeLabel(bonus > 0 ? 'Streak $_streak' : 'Right', 'color-clash', before, _score);
      } else {
        _wrong++;
        _streak = 0;
        final before = _score;
        _score -= 20;
        _message = arcadeChangeLabel('Wrong', 'color-clash', before, _score);
      }
      _next();
    });
  }

  void _end() {
    setState(() {
      _phase = ArcadePhase.result;
      _message = 'Time!';
    });
    widget.onFinish(arcadeAura('color-clash', _score));
  }

  @override
  Widget build(BuildContext context) {
    final playing = _phase == ArcadePhase.playing;
    return ArcadeGameShell(
      title: 'Colour Clash',
      eyebrow: 'FOCUS',
      howTo:
          'Read the word, look at its colour. Tap MATCH if they agree, NO MATCH if not: +10 right, −20 wrong, streaks earn a bonus.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  ${arcadeAura('color-clash', _score)}',
      message: _message,
      score: arcadeAura('color-clash', _score),
      resultLine: '$_right right, $_wrong wrong',
      onBack: widget.onBack,
      onStart: _start,
      board: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            playing ? _word : 'BLUE',
            key: const Key('color-clash-word'),
            style: TextStyle(
              color: playing ? _colours[_ink] : _colours['RED'],
              fontSize: 56,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
              fontFamily: 'ClashDisplay', wordSpacing: 12.3,
            ),
          ),
          const SizedBox(height: 32),
          if (playing)
            Row(
              children: [
                Expanded(
                  child: ArcadeChoiceButton(
                    key: const Key('color-clash-match'),
                    label: 'MATCH',
                    color: ArcadeColors.good,
                    onTap: () => _answer(true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ArcadeChoiceButton(
                    key: const Key('color-clash-nomatch'),
                    label: 'NO MATCH',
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
