import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Long Jump: three jumps. Tap RUN as fast as you can to build speed, then hold JUMP at the
/// board: you take off where you pressed it, and the angle climbs while you hold (let go near
/// 45°). Past the board is a foul. Points are tenths of a metre: a 7.4 m jump is 74.
class LongJumpGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const LongJumpGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<LongJumpGame> createState() => _LongJumpGameState();
}

/// How far a jump goes, in metres: [speed] 0–1 of a sprinter's best, taking off at [degrees].
double longJumpMetres(double speed, double degrees) {
  final v = 9.5 * speed.clamp(0.0, 1.0);
  return v * v * sin(2 * degrees * pi / 180) / 9.8;
}

class _LongJumpGameState extends State<LongJumpGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'long-jump', jumps = 3, startX = 14.0, boardX = 210.0, runPx = 170.0, pxPerM = 17.0;

  ArcadePhase _phase = ArcadePhase.intro;
  int _jumped = 0;
  final List<double> _marks = [];
  double _x = startX, _speed = 0, _angle = 0, _metres = 0, _air = 0, _airFor = 1, _takeoffX = 0, _clock = 0;
  bool _holding = false, _flying = false, _foul = false;
  double? _nextIn;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _ground => _vb.height * .58;
  Rect get _runPad => Rect.fromLTWH(20, _vb.height - 150, 165, 110);
  Rect get _jumpPad => Rect.fromLTWH(205, _vb.height - 150, 165, 110);
  int get points => (_marks.fold(0.0, (a, b) => a + b) * 10).round();

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _jumped = 0;
      _marks.clear();
      _floats.clear();
      _ready();
    });
    startTicker();
  }

  void _ready() {
    _x = startX;
    _speed = _angle = _metres = _air = 0;
    _holding = _flying = _foul = false;
    _nextIn = null;
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, points));
  }

  bool get _running => _phase == ArcadePhase.playing && !_flying && _nextIn == null && _vb.ready;

  void _down(Offset raw) {
    if (!_running) return;
    final p = _vb.toV(raw);
    if (p.dx >= VBoard.width / 2 && p.dy > _ground) {
      if (_holding) return;
      _holding = true;
      _angle = 0;
      _takeoffX = _x;
    } else if (!_holding) {
      _speed = min(1.0, _speed + .085);
    }
  }

  void _up(Offset raw) {
    if (!_holding || !_running) return;
    _holding = false;
    _foul = _takeoffX > boardX + 4;
    final lost = max(0.0, (boardX - _takeoffX) / pxPerM);
    _metres = _foul ? 0 : max(0.0, longJumpMetres(_speed, _angle) - lost);
    _flying = true;
    _air = 0;
    _airFor = .5 + _metres / 14;
  }

  void _land() {
    _flying = false;
    _jumped++;
    final m = _foul ? 0.0 : double.parse(_metres.toStringAsFixed(2));
    _marks.add(m);
    _floats.add(
      WemeFloat(
        _foul ? 'FOUL' : '${m.toStringAsFixed(2)} m',
        Offset(VBoard.width / 2, _ground - 110),
        _foul ? const Color(0xFFFF6577) : (m >= 8 ? const Color(0xFFF59E0B) : Colors.white),
      ),
    );
    _nextIn = 1.3;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _clock += dt;
    ageFloats(_floats, dt);
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        if (_jumped >= jumps) return _finish();
        _ready();
      }
    } else if (_flying) {
      _air += dt;
      if (_air >= _airFor) _land();
    } else {
      if (_holding) {
        // Planted on the take-off foot: the speed is kept while the angle climbs.
        _angle = min(70, _angle + 55 * dt);
      } else {
        _speed = max(0, _speed - .32 * dt);
        _x += _speed * runPx * dt;
      }
      if (_x > boardX + 40) {
        // Ran into the pit without jumping.
        _holding = false;
        _foul = true;
        _metres = 0;
        _land();
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, points);
    return ArcadeGameShell(
      title: 'Long Jump',
      eyebrow: 'LEAP',
      howTo:
          'Three jumps. Tap RUN fast to build speed, then hold JUMP right at the white board: you take off where you pressed, and the angle climbs while you hold. Let go near 45°. Past the board is a FOUL. A 7.4 m jump scores 74.',
      accent: const Color(0xFFEAB308),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'JUMP ${min(jumps, _jumped + 1)}/$jumps  ·  $score',
      message: _phase == ArcadePhase.playing ? 'tap RUN fast · hold JUMP at the board' : 'Fly far',
      score: score,
      resultLine: _marks.map((m) => m == 0 ? 'foul' : '${m.toStringAsFixed(2)}m').join(' · '),
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('long-jump-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onUp: _up,
        painter: _LongJumpPainter(this),
      ),
    );
  }
}

class _LongJumpPainter extends VBoardPainter {
  final _LongJumpGameState s;
  _LongJumpPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const board = _LongJumpGameState.boardX, m = _LongJumpGameState.pxPerM;
    final g = s._ground;
    final sky = Rect.fromLTWH(0, 0, w, g);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F172A), Color(0xFF7C3AED)],
        ).createShader(sky),
    );
    canvas.drawRect(Rect.fromLTWH(0, g, w, h - g), Paint()..color = const Color(0xFF14532D));
    canvas.drawRect(Rect.fromLTWH(0, g, board, 12), Paint()..color = const Color(0xFFB91C1C));
    canvas.drawRect(Rect.fromLTWH(board, g, w - board, 12), Paint()..color = const Color(0xFFFDE68A));
    canvas.drawRect(Rect.fromLTWH(board - 4, g - 1, 8, 13), Paint()..color = Colors.white);
    for (var d = 2; d <= 10; d += 2) {
      final x = board + d * m;
      if (x > w) break;
      sportsLabel(canvas, '${d}m', Offset(x, g + 26), Colors.white60, size: 11);
    }
    for (final mark in s._marks) {
      if (mark > 0) canvas.drawCircle(Offset(board + mark * m, g + 6), 4, Paint()..color = const Color(0xFFF59E0B));
    }
    Offset feet;
    if (s._flying) {
      final p = min(1.0, s._air / s._airFor);
      final dist = s._metres * m + (board - s._takeoffX);
      feet = Offset(s._takeoffX + dist * p, g - sin(p * pi) * (18 + s._angle * 1.3));
    } else if (s._nextIn != null && !s._foul) {
      feet = Offset(board + s._metres * m, g + 4);
    } else {
      feet = Offset(s._x, g);
    }
    _athlete(canvas, feet, s._clock * (2 + s._speed * 14), s._flying);
    if (s._holding) {
      final at = Offset(s._x + 10, g - 70), a = -s._angle * pi / 180;
      limb(canvas, at, at + Offset(cos(a), sin(a)) * 46, const Color(0xFFF59E0B), 4);
      sportsLabel(canvas, '${s._angle.round()}°', at + const Offset(56, -16), const Color(0xFFF59E0B));
    }
    // Speed bar.
    final bar = Rect.fromLTWH(20, g + 50, w - 40, 12);
    canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(6)), Paint()..color = Colors.white12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * s._speed, bar.height), const Radius.circular(6)),
      Paint()..color = Color.lerp(const Color(0xFF36DCA2), const Color(0xFFF59E0B), s._speed)!,
    );
    sportsLabel(canvas, 'SPEED', Offset(w / 2, g + 76), Colors.white54, size: 11);
    if (s._phase == ArcadePhase.playing) {
      _pad(canvas, s._runPad, 'RUN', 'tap fast', const Color(0xFF36DCA2));
      _pad(canvas, s._jumpPad, 'JUMP', 'hold · let go', s._holding ? const Color(0xFFF59E0B) : const Color(0xFFEAB308));
    }
    paintFloats(canvas, s._floats);
  }

  void _pad(Canvas canvas, Rect r, String label, String hint, Color colour) {
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(22)), Paint()..color = colour.withValues(alpha: .18));
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(22)),
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    sportsText(canvas, label, r.center - const Offset(0, 10), 26, colour);
    sportsLabel(canvas, hint, r.center + const Offset(0, 22), Colors.white60, size: 11);
  }

  void _athlete(Canvas canvas, Offset feet, double t, bool air) {
    final k = air ? .8 : sin(t);
    final hip = feet - const Offset(0, 26), neck = feet - const Offset(0, 50);
    const skin = Color(0xFFFFD8B0), kit = Color(0xFFEAB308);
    limb(canvas, hip, feet + Offset(k * 10, air ? -6 : 0), skin, 4);
    limb(canvas, hip, feet + Offset(-k * 10, air ? -10 : 0), skin, 4);
    limb(canvas, hip, neck, kit, 8);
    limb(canvas, neck, neck + Offset(k * 12, air ? -14 : 12), skin, 3);
    canvas.drawCircle(neck - const Offset(0, 8), 7, Paint()..color = skin);
  }
}
