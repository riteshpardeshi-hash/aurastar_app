import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_demo.dart';
import '../../widgets/arcade_game_shell.dart';
import 'xmas_common.dart';
import 'xmas_game_shell.dart';

/// Light the Tree (Christmas, 18 Dec 2026): six big bulbs on a Christmas tree flash a sequence;
/// tap them back in the same order. The first round is one bulb and each round adds one. +10 a
/// right tap; a wrong tap ends the run (so guessing can't pay), and taps while the tree is
/// still flashing are ignored.
class LightTheTreeGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const LightTheTreeGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<LightTheTreeGame> createState() => LightTheTreeGameState();
}

class LightTheTreeGameState extends State<LightTheTreeGame> {
  static const id = 'light-the-tree';
  static const _accent = Color(0xFF1F8A5B);

  /// The bulbs, as fractions of the tree's box (0,0 top-left), one tier at a time.
  static const bulbSpots = [
    Offset(.42, .3),
    Offset(.6, .42),
    Offset(.3, .56),
    Offset(.68, .64),
    Offset(.4, .76),
    Offset(.62, .84),
  ];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  final List<int> _sequence = [];
  int _input = 0;
  int? _lit;
  bool _showing = false;
  int _points = 0, _rounds = 0, _taps = 0;
  int _token = 0; // bumps on every start, so an old playback stops
  String _message = 'Watch the lights, then copy them';

  /// The sequence the tree is asking for this round (for tests that play it perfectly).
  @visibleForTesting
  List<int> get sequence => List.unmodifiable(_sequence);

  /// Whether the tree is still flashing the sequence (taps are ignored meanwhile).
  @visibleForTesting
  bool get showing => _showing;

  void _start() {
    _token++;
    setState(() {
      _phase = ArcadePhase.playing;
      _sequence
        ..clear()
        ..add(_rng.nextInt(bulbSpots.length));
      _points = _rounds = _taps = 0;
    });
    _play();
  }

  Future<void> _play() async {
    final token = _token;
    setState(() {
      _showing = true;
      _input = 0;
      _lit = null;
      _message = 'Watch the tree 👀';
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final onMs = max(280, 560 - _sequence.length * 25);
    for (final bulb in List.of(_sequence)) {
      if (!mounted || token != _token) return;
      setState(() => _lit = bulb);
      await Future<void>.delayed(Duration(milliseconds: onMs));
      if (!mounted || token != _token) return;
      setState(() => _lit = null);
      await Future<void>.delayed(const Duration(milliseconds: 170));
    }
    if (!mounted || token != _token) return;
    setState(() {
      _showing = false;
      _message = 'Your turn: ${_sequence.length} ${_sequence.length == 1 ? 'light' : 'lights'}';
    });
  }

  void _tap(int bulb) {
    if (_phase != ArcadePhase.playing || _showing) return;
    if (bulb != _sequence[_input]) {
      _token++;
      setState(() {
        _phase = ArcadePhase.result;
        _message = 'Wrong light. Tree’s out';
        _lit = null;
      });
      widget.onFinish(arcadeAura(id, _points));
      return;
    }
    final before = _points;
    _input++;
    _taps++;
    _points += 10;
    _flash(bulb);
    if (_input < _sequence.length) {
      setState(() => _message = arcadeChangeLabel('Yes', id, before, _points));
      return;
    }
    setState(() {
      _rounds++;
      _message = arcadeChangeLabel(_rounds >= 6 ? 'Lit. You’re cooking 🔥' : 'Tree’s glowing ✦', id, before, _points);
      _sequence.add(_rng.nextInt(bulbSpots.length));
      _showing = true;
    });
    final token = _token;
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted && token == _token) _play();
    });
  }

  void _flash(int bulb) {
    setState(() => _lit = bulb);
    Future<void>.delayed(const Duration(milliseconds: 170), () {
      if (mounted && _lit == bulb && !_showing) setState(() => _lit = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return XmasGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.tap(Offset(.5, .3), 'Watch the lights'),
        ArcadeDemoStep.tap(Offset(.5, .7), 'Tap them back in order'),
      ]),
      title: 'Light the Tree',
      eyebrow: 'XMAS · MEMORY',
      howTo: 'The bulbs flash a pattern. Tap them back in the same order, +10 a light. One more each round. A wrong light ends it, so lock in.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: _phase == ArcadePhase.playing ? 'ROUND ${_sequence.length}  ·  $score' : 'ROUND ${_sequence.length}',
      message: _message,
      score: score,
      resultLine: '$_rounds rounds · $_taps lights right',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          final h = min(box.maxHeight, 460.0);
          final w = min(box.maxWidth, h * .86);
          final r = (w * .11).clamp(18.0, 36.0);
          return ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              width: w,
              height: h,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _TreePainter(starGlow: _lit != null || _phase == ArcadePhase.result ? 1 : 0)),
                  ),
                  for (var i = 0; i < bulbSpots.length; i++)
                    Positioned(
                      left: bulbSpots[i].dx * w - r * 1.3,
                      top: bulbSpots[i].dy * h - r * 1.3,
                      width: r * 2.6,
                      height: r * 2.6,
                      child: GestureDetector(
                        key: Key('tree-bulb-$i'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => _tap(i),
                        child: CustomPaint(painter: _BulbPainter(kXmasBulbColours[i], lit: _lit == i, r: r)),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TreePainter extends CustomPainter {
  final double starGlow;
  _TreePainter({required this.starGlow});

  @override
  void paint(Canvas canvas, Size size) {
    paintNightSky(canvas, size, top: XmasColors.night, bottom: XmasColors.pine);
    paintSnowDots(canvas, size, 0, count: 30);
    paintSnowGround(canvas, size.width, size.height * .9, size.height);
    paintTree(canvas, size, starGlow: starGlow);
  }

  @override
  bool shouldRepaint(_TreePainter old) => old.starGlow != starGlow;
}

class _BulbPainter extends CustomPainter {
  final Color colour;
  final bool lit;
  final double r;
  _BulbPainter(this.colour, {required this.lit, required this.r});

  @override
  void paint(Canvas canvas, Size size) => paintBulb(canvas, size.center(Offset.zero), r, colour, lit: lit);

  @override
  bool shouldRepaint(_BulbPainter old) => old.lit != lit || old.colour != colour || old.r != r;
}
