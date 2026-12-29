import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_demo.dart';
import '../../widgets/arcade_game_shell.dart';
import '../sports/sports_common.dart';
import 'xmas_common.dart';
import 'xmas_game_shell.dart';

/// Sleigh Dash (Christmas, 18 Dec 2026): an endless flight across the night sky. Tap anywhere
/// on the board to lift the sleigh; gravity pulls it down. Chimneys rise from the rooftops and
/// snow clouds hang from the sky, with a gap between them to fly through. Hitting either, or
/// the ground, ends the run. Points: a metre each, 15 a present floating in the gaps. It keeps
/// speeding up.
class SleighDashGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const SleighDashGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<SleighDashGame> createState() => SleighDashGameState();
}

class _Gate {
  double x; // the chimney's left edge
  final double gapTop, gapBottom;
  final Color roof;
  bool present = true;
  _Gate(this.x, this.gapTop, this.gapBottom, this.roof);

  double get centre => (gapTop + gapBottom) / 2;
}

class SleighDashGameState extends State<SleighDashGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'sleigh-dash';
  static const _accent = Color(0xFFF5C451);
  static const sleighX = 110.0;
  static const _chimneyW = 56.0;
  static const _cloudW = 76.0;
  static const _spacing = 240.0;
  static const _gravity = 1400.0;
  static const _flap = -430.0;
  static const _roofs = [XmasColors.redDark, Color(0xFF2E6B4F), Color(0xFF3B4FA8), Color(0xFF7A3E9D)];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  final List<_Gate> _gates = [];
  final List<WemeFloat> _floats = [];
  double _y = 0, _vy = 0, _dist = 0, _speed = 170, _deadFor = 0;
  bool _dead = false;
  int _presents = 0;
  String _message = 'Tap to fly';
  VBoard _vb = VBoard(Size.zero);

  int get _metres => (_dist / 10).floor();
  int get points => _metres + _presents * 15;
  double get _ground => _vb.height - 44;

  /// The sleigh's height on the board (board units, 0 at the top), for tests that fly it.
  @visibleForTesting
  double get sleighY => _y;

  /// The sleigh's vertical speed (board units a second, negative is up).
  @visibleForTesting
  double get sleighVy => _vy;

  /// The middle of the next gap ahead of the sleigh, or null when none is in sight.
  @visibleForTesting
  double? get nextGapCentre {
    for (final g in _gates) {
      if (g.x + _chimneyW > sleighX - 30) return g.centre;
    }
    return null;
  }

  double _rnd(double a, double b) => a + _rng.nextDouble() * (b - a);

  void _addGate(double x) {
    final h = _vb.height;
    final gap = max(176.0, 230 - _dist / 120);
    final prev = _gates.isEmpty ? h * .45 : _gates.last.centre;
    final highest = h * .22 + gap / 2 - 60;
    // On a short board the two limits cross; clamp would throw, and START RUN did nothing.
    final centre = (prev + _rnd(-150, 150)).clamp(highest, max(highest, _ground - 90 - gap / 2));
    _gates.add(_Gate(x, centre - gap / 2, centre + gap / 2, _roofs[_rng.nextInt(_roofs.length)]));
  }

  void _layOut() {
    _gates.clear();
    // About three seconds of open sky before the first chimney.
    var x = VBoard.width + 260;
    while (x < VBoard.width * 3) {
      _addGate(x);
      x += _spacing;
    }
    _y = _vb.height * .42;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _vy = -260; // a little hop, so the run starts in the air
      _dist = _deadFor = 0;
      _speed = 170;
      _dead = false;
      _presents = 0;
      _message = 'Tap to fly · lock in 🛷';
      _floats.clear();
      _gates.clear();
      if (_vb.ready) _layOut();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() {
      _phase = ArcadePhase.result;
      _message = _metres >= 300 ? 'Santa’s GOAT pilot 🐐' : 'Crashed. Run it back';
    });
    widget.onFinish(arcadeAura(id, points));
  }

  void _flapUp() {
    if (_phase != ArcadePhase.playing || _dead) return;
    _vy = _flap;
  }

  void _crash(String what) {
    _dead = true;
    _message = what;
    _floats.add(WemeFloat('OOF!', Offset(sleighX, _y - 30), const Color(0xFFFF6577)));
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    if (_gates.isEmpty) _layOut();
    if (_dead) {
      _deadFor += dt;
      _vy += _gravity * dt;
      _y = min(_ground, _y + _vy * dt);
      ageFloats(_floats, dt);
      if (_deadFor > .8) return _finish();
      setState(() {});
      return;
    }
    _speed = min(340, _speed + 4 * dt);
    final dx = _speed * dt;
    _dist += dx;
    for (final g in _gates) {
      g.x -= dx;
    }
    _gates.removeWhere((g) => g.x + _cloudW < -40);
    while (_gates.last.x < VBoard.width * 2) {
      _addGate(_gates.last.x + _spacing);
    }

    _vy = min(_vy + _gravity * dt, 700);
    _y += _vy * dt;
    if (_y < 24) {
      _y = 24;
      _vy = max(_vy, 0);
    }
    final body = Rect.fromLTRB(sleighX - 30, _y - 14, sleighX + 30, _y + 12);
    if (body.bottom >= _ground) {
      _y = _ground - 12;
      _crash('Face-planted the snow. L');
    }
    for (final g in _gates) {
      final chimney = Rect.fromLTRB(g.x, g.gapBottom, g.x + _chimneyW, _vb.height);
      // The house under the chimney: its roof starts a little below the chimney's top.
      final house = Rect.fromLTRB(g.x + _chimneyW / 2 - _chimneyW * 1.3, g.gapBottom + 70, g.x + _chimneyW / 2 + _chimneyW * 1.3, _vb.height);
      final cloud = Rect.fromLTRB(g.x + _chimneyW / 2 - _cloudW / 2, -100, g.x + _chimneyW / 2 + _cloudW / 2, g.gapTop);
      if (!_dead && (body.overlaps(chimney.deflate(3)) || body.overlaps(house.deflate(8)) || body.overlaps(cloud.deflate(6)))) {
        _crash(body.overlaps(chimney) || body.overlaps(house) ? 'Chimney said no. L' : 'Lost in the clouds. L');
      }
      final gift = Offset(g.x + _chimneyW / 2, g.centre);
      if (g.present && (gift - Offset(sleighX, _y)).distance < 36) {
        g.present = false;
        final before = points;
        _presents++;
        _floats.add(WemeFloat('+15', gift, XmasColors.gold));
        _message = arcadeChangeLabel('Present!', id, before, points);
      }
    }
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, points);
    return XmasGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.tap(Offset(.5, .5), 'Tap to fly up'),
        ArcadeDemoStep.tap(Offset(.5, .5), 'Grab the presents'),
      ]),
      title: 'Sleigh Dash',
      eyebrow: 'XMAS · FLY',
      howTo:
          'Tap anywhere to lift the sleigh; let go and it drops. Fly through the gaps between chimneys and clouds, grab presents (+15). It keeps getting faster. One crash ends it.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${_metres}M  ·  $score',
      message: _message,
      score: score,
      resultLine: '$_metres m flown · $_presents presents',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        edge: Colors.transparent,
        boardKey: const Key('sleigh-dash-board'),
        onSize: (s) {
          final board = VBoard(s);
          // The board grows once "how to play" is gone: the gaps are laid out again to fit it. Only
          // before the sleigh moves: an emoji in the message alone changes the height by a pixel.
          if (_dist == 0 && board.height != _vb.height) _gates.clear();
          _vb = board;
        },
        onDown: (_) => _flapUp(),
        painter: _SleighPainter(this),
      ),
    );
  }
}

class _SleighPainter extends VBoardPainter {
  final SleighDashGameState s;
  _SleighPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    paintNightSky(canvas, Size(w, h));
    canvas.drawCircle(Offset(w * .78, h * .14), 34, Paint()..color = const Color(0xFFFFF3C4));
    // Far hills drift slower than the chimneys.
    final hill = Paint()..color = const Color(0xFF22346E);
    for (var i = 0; i < 6; i++) {
      final x = ((i * 120 - s._dist * .2) % (w + 240) + w + 240) % (w + 240) - 120;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, h - 40), width: 220, height: 120), hill);
    }
    paintSnowDots(canvas, Size(w, h), s.clock, speed: 30);
    final ground = h - 44;
    for (final g in s._gates) {
      final cx = g.x + SleighDashGameState._chimneyW / 2;
      paintStormCloud(canvas, cx, SleighDashGameState._cloudW, g.gapTop);
      paintChimneyHouse(canvas, Rect.fromLTRB(g.x, g.gapBottom, g.x + SleighDashGameState._chimneyW, g.gapBottom + 60), ground,
          roof: g.roof);
      if (g.present) paintGoldGift(canvas, Offset(cx, g.centre), 30, t: s.clock);
    }
    paintSnowGround(canvas, w, ground, h);
    final y = s._phase == ArcadePhase.intro ? h * .42 : s._y;
    paintSleigh(canvas, Offset(SleighDashGameState.sleighX, y), tilt: (s._vy / 1400).clamp(-.35, .5), t: s.clock);
    paintFloats(canvas, s._floats);
  }
}
