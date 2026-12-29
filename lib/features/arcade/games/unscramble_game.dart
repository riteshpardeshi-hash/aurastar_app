import 'dart:math';

import 'package:flutter/material.dart';

import '../after_hours/after_hours.dart';
import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Unscramble: tap the letters in order to spell the hidden word. 5 points a letter; SKIP
/// moves on for nothing. 45 seconds.
class UnscrambleGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const UnscrambleGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  /// Words with no other common anagram, so the letters only spell one answer.
  static const words = [
    'BRAVE',
    'CANDY',
    'CHAIR',
    'FLAME',
    'FRUIT',
    'HAPPY',
    'HONEY',
    'JUICE',
    'KNIFE',
    'LIGHT',
    'MAGIC',
    'MUSIC',
    'PIANO',
    'PIZZA',
    'QUEEN',
    'RIVER',
    'STORM',
    'TIGER',
    'TRAIN',
    'VOICE',
    'WATER',
    'YOUTH',
    'ZEBRA',
    'BRIDGE',
    'BUTTON',
    'CAMERA',
    'CIRCLE',
    'DOCTOR',
    'DRAGON',
    'FAMOUS',
    'GOLDEN',
    'GUITAR',
    'HAMMER',
    'ISLAND',
    'JACKET',
    'JUNGLE',
    'KITTEN',
    'LADDER',
    'MARKET',
    'MONKEY',
    'NATURE',
    'PENCIL',
    'POCKET',
    'PURPLE',
    'PUZZLE',
    'RABBIT',
    'ROCKET',
    'SCHOOL',
    'SUMMER',
    'TOMATO',
    'VIOLIN',
    'WALLET',
    'WINTER',
    'YELLOW',
  ];

  /// [word]'s letters in a new order (never the word itself).
  static List<String> scramble(String word, Random rng) {
    final letters = word.split('');
    for (var tries = 0; tries < 20; tries++) {
      letters.shuffle(rng);
      if (letters.join() != word) break;
    }
    return letters;
  }

  @override
  State<UnscrambleGame> createState() => _UnscrambleGameState();
}

class _UnscrambleGameState extends State<UnscrambleGame> with ArcadeClock {
  static const _accent = AfterHours.violet;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  List<String> _deck = [];
  String _word = 'AURA';
  List<String> _tiles = 'RAUA'.split('');
  final List<int> _picked = [];
  int _score = 0;
  int _solved = 0;
  String _message = 'Spell the hidden word';

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _deck = List.of(UnscrambleGame.words)..shuffle(_rng);
      _score = 0;
      _solved = 0;
      _message = 'Tap the letters in order';
      _next();
    });
    startClock(45, _end);
  }

  void _next() {
    if (_deck.isEmpty) _deck = List.of(UnscrambleGame.words)..shuffle(_rng);
    _word = _deck.removeLast();
    _tiles = UnscrambleGame.scramble(_word, _rng);
    _picked.clear();
  }

  void _pick(int i) {
    if (_phase != ArcadePhase.playing || _picked.contains(i)) return;
    setState(() {
      _picked.add(i);
      if (_picked.length < _word.length) return;
      final guess = _picked.map((p) => _tiles[p]).join();
      if (guess == _word) {
        _solved++;
        final before = _score;
        _score += _word.length * 5;
        _message = arcadeChangeLabel('$_word!', 'unscramble', before, _score);
        _next();
      } else {
        _message = 'Not quite, try again';
        _picked.clear();
      }
    });
  }

  void _undo() {
    if (_picked.isEmpty) return;
    setState(() => _picked.removeLast());
  }

  void _skip() {
    if (_phase != ArcadePhase.playing) return;
    setState(() {
      _message = 'It was $_word';
      _next();
    });
  }

  void _end() {
    setState(() {
      _phase = ArcadePhase.result;
      _message = 'Time! The last one was $_word';
    });
    widget.onFinish(arcadeAura('unscramble', _score));
  }

  @override
  Widget build(BuildContext context) {
    final playing = _phase == ArcadePhase.playing;
    final spelled = _picked.map((p) => _tiles[p]).join();
    return ArcadeGameShell(
      title: 'Unscramble',
      eyebrow: 'WORDS',
      howTo: 'Tap the letters in the right order to spell the word. Five points a letter. Forty-five seconds.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  ${arcadeAura('unscramble', _score)}',
      message: _message,
      score: arcadeAura('unscramble', _score),
      resultLine: '$_solved words solved',
      onBack: widget.onBack,
      onStart: _start,
      board: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const Key('unscramble-answer'),
            height: 60,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ArcadeColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: ArcadeColors.border),
            ),
            child: Text(
              playing ? spelled.padRight(_word.length, '_').split('').join(' ') : 'A U R A',
              style: const TextStyle(
                color: ArcadeColors.text,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < _tiles.length; i++)
                GestureDetector(
                  key: Key('unscramble-tile-$i'),
                  onTap: () => _pick(i),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: _picked.contains(i) ? 0.2 : 1,
                    child: Container(
                      width: 48,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _accent.withValues(alpha: 0.7)),
                      ),
                      child: Text(
                        _tiles[i],
                        style: const TextStyle(
                          color: ArcadeColors.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'SpaceGrotesk',
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (playing) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ArcadeChoiceButton(
                    key: const Key('unscramble-undo'),
                    label: 'UNDO',
                    color: ArcadeColors.muted,
                    height: 48,
                    onTap: _undo,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ArcadeChoiceButton(
                    key: const Key('unscramble-skip'),
                    label: 'SKIP',
                    color: AfterHours.ice,
                    height: 48,
                    onTap: _skip,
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
