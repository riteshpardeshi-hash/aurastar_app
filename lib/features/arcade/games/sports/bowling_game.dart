import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Bowling: 6 frames, two balls each. Swipe up the lane: where the swipe goes sets the line,
/// and a sideways flick at the end adds hook. A pin a point; a strike adds 5, a spare 2.
class BowlingGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const BowlingGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<BowlingGame> createState() => _BowlingGameState();
}

/// Points for one ball: the pins it knocked down, plus 5 for a strike (all ten with the first
/// ball) or 2 for a spare (the rest with the second).
int bowlingPoints({required int knocked, required int standing, required bool firstBall}) =>
    knocked + (standing == 0 ? (firstBall ? 5 : 2) : 0);

class _BowlingGameState extends State<BowlingGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'bowling';
  static const frames = 6, laneLeft = 105.0, laneWidth = 180.0, pinsTop = 80.0;

  ArcadePhase _phase = ArcadePhase.intro;
  int _frame = 1, _ball = 1, _points = 0, _strikes = 0;
  final List<Body> _pins = [];
  late Body _bowl;
  double _hook = 0;
  bool _rolling = false, _gutter = false;
  double? _nextIn;
  List<Offset>? _swipe;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  void _rack() {
    _pins.clear();
    const cx = laneLeft + laneWidth / 2;
    for (var row = 0; row < 4; row++) {
      for (var i = 0; i <= row; i++) {
        // Knocked pins skid to a stop within a couple of seconds, so the next ball isn't kept waiting.
        _pins.add(Body(cx + (i - row / 2) * 30, pinsTop + 60 + (3 - row) * 26, 9, m: .6, friction: 2.5));
      }
    }
  }

  void _newBall() {
    _bowl = Body(laneLeft + laneWidth / 2, _vb.ready ? _vb.height - 150 : 560, 15, m: 3, friction: .05);
    _hook = 0;
    _rolling = _gutter = false;
  }

  @override
  void initState() {
    super.initState();
    _rack();
    _newBall();
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _frame = _ball = 1;
      _points = _strikes = 0;
      _nextIn = null;
      _floats.clear();
      _rack();
      _newBall();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  bool get _canRoll => _phase == ArcadePhase.playing && !_rolling && _nextIn == null;

  void _down(Offset raw) {
    if (_canRoll) _swipe = [_vb.toV(raw)];
  }

  void _move(Offset raw) => _swipe?.add(_vb.toV(raw));

  void _up(Offset raw) {
    final swipe = _swipe;
    _swipe = null;
    if (swipe == null || !_canRoll) return;
    swipe.add(_vb.toV(raw));
    final a = swipe.first, b = swipe.last, tail = swipe[max(0, swipe.length - 4)];
    final dy = b.dy - a.dy;
    if (dy > -60) return;
    final speed = (-dy * 4).clamp(500.0, 1100.0);
    _bowl.x = a.dx.clamp(laneLeft + 16, laneLeft + laneWidth - 16);
    _bowl.vy = -speed;
    _bowl.vx = (b.dx - a.dx) / -dy * speed * .9;
    _hook = ((b.dx - tail.dx) * 6).clamp(-160.0, 160.0);
    _rolling = true;
  }

  void _settle() {
    final knocked = _pins.where((p) => p.down && !p.cleared).length;
    for (final p in _pins) {
      if (p.down) p.cleared = true;
    }
    final standing = _pins.where((p) => !p.cleared).length;
    final first = _ball == 1;
    final add = bowlingPoints(knocked: knocked, standing: standing, firstBall: first);
    _points += add;
    final String msg;
    if (standing == 0 && first) {
      msg = 'STRIKE! 🎳';
      _strikes++;
    } else if (standing == 0) {
      msg = 'SPARE!';
    } else {
      msg = knocked == 0 ? 'GUTTER' : '$knocked PIN${knocked > 1 ? 'S' : ''}';
    }
    _floats.add(WemeFloat(add > 0 ? '$msg +$add' : msg, Offset(VBoard.width / 2, _vb.height * .45), standing == 0 ? const Color(0xFFF59E0B) : Colors.white));
    _nextIn = 1.1;
    _strikeOrSpare = standing == 0;
  }

  bool _strikeOrSpare = false;

  void _next() {
    if (_ball == 1 && !_strikeOrSpare) {
      _ball = 2;
    } else {
      _frame++;
      _ball = 1;
      if (_frame > frames) return _finish();
      _rack();
    }
    _newBall();
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        _nextIn = null;
        _next();
        if (_phase != ArcadePhase.playing) return;
      }
    } else if (_rolling) {
      // The hook bites in the back half of the lane.
      _bowl.vx += _hook * dt * (_bowl.y < _vb.height * .5 ? 2.2 : .4);
      if (!_gutter && (_bowl.x < laneLeft + _bowl.r || _bowl.x > laneLeft + laneWidth - _bowl.r)) {
        _gutter = true;
        _hook = 0;
        _bowl.vx = 0;
        _bowl.x = _bowl.x < laneLeft + laneWidth / 2 ? laneLeft - 6 : laneLeft + laneWidth + 6;
      }
      if (_gutter) {
        _bowl.y += _bowl.vy * dt;
        stepBodies(_pins, dt, 2.5);
      } else {
        stepBodies([_bowl, ..._pins], dt, .9);
      }
      for (final p in _pins) {
        if (!p.down && p.vx * p.vx + p.vy * p.vy > 900) p.down = true;
        // A pin knocked off the lane drops into the pit (seen on the phone: they flew across the
        // whole screen).
        if (!p.gone && (p.x < laneLeft - 4 || p.x > laneLeft + laneWidth + 4 || p.y < pinsTop - 40)) {
          p.down = p.gone = true;
          p.vx = p.vy = 0;
        }
      }
      if ((_bowl.y < pinsTop - 30 || !_bowl.moving) && !anyMoving(_pins)) {
        _rolling = false;
        _settle();
      }
    }
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Bowling',
      eyebrow: 'SWIPE',
      howTo:
          '6 frames. Swipe up the lane to roll: your swipe sets the line, and a sideways flick at the end adds hook. Knock down all 10 for a STRIKE (+5); clear the rest with your second ball for a SPARE (+2).',
      accent: const Color(0xFFB46CFF),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'FRAME ${min(frames, _frame)}/$frames · $score',
      message: _phase == ArcadePhase.playing ? (_ball == 2 ? '2nd ball: clear the rest' : 'Swipe up the lane') : 'Go for a strike',
      score: score,
      resultLine: '$_points pins & bonus · $_strikes strike${_strikes == 1 ? '' : 's'}',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('bowling-board'),
        onSize: (s) {
          final first = !_vb.ready;
          _vb = VBoard(s);
          if (first && !_rolling) _bowl.y = _vb.height - 150;
        },
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _BowlingPainter(this),
      ),
    );
  }
}

class _BowlingPainter extends VBoardPainter {
  final _BowlingGameState s;
  _BowlingPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const lx = _BowlingGameState.laneLeft, lw = _BowlingGameState.laneWidth, top = _BowlingGameState.pinsTop;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF120A1E));
    for (var i = 0; i < 14; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * 60.0, w, 30),
        Paint()..color = HSLColor.fromAHSL(.08, 280 + i * 6.0, .8, .6).toColor(),
      );
    }
    canvas.drawRect(Rect.fromLTWH(lx - 22, top - 40, lw + 44, h), Paint()..color = const Color(0xFF2A2140));
    final lane = Rect.fromLTWH(lx, top - 40, lw, h);
    canvas.drawRect(
      lane,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFFC99158), Color(0xFFE7B97C), Color(0xFFC99158)]).createShader(lane),
    );
    final board = Paint()
      ..color = const Color(0x405A3214)
      ..strokeWidth = 1;
    for (var x = lx; x < lx + lw; x += 12) {
      canvas.drawLine(Offset(x, top - 40), Offset(x, h), board);
    }
    final arrow = Paint()..color = const Color(0xFF7A4A24);
    for (var i = 0; i < 5; i++) {
      final x = lx + 30 + i * 30, y = h * .62;
      canvas.drawPath(Path()..moveTo(x, y)..lineTo(x - 6, y + 16)..lineTo(x + 6, y + 16)..close(), arrow);
    }
    for (final p in s._pins) {
      if (p.cleared || p.gone) continue;
      canvas.save();
      canvas.translate(p.x, p.y);
      if (p.down) canvas.rotate(atan2(p.vy, p.vx));
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: p.r * 2, height: p.down ? p.r * 3.2 : p.r * 2), Paint()..color = Colors.white);
      canvas.drawRect(Rect.fromLTWH(-p.r * .7, -2, p.r * 1.4, 3), Paint()..color = const Color(0xFFE11D48));
      canvas.restore();
    }
    final b = s._bowl;
    canvas.drawCircle(b.at, b.r, Paint()..color = const Color(0xFF7B2FF7));
    for (final hole in const [Offset(-4, -4), Offset(3, -6), Offset(0, 2)]) {
      canvas.drawCircle(b.at + hole, 2.2, Paint()..color = const Color(0xFF1A0838));
    }
    final swipe = s._swipe;
    if (swipe != null && swipe.length > 1) {
      final path = Path()..moveTo(swipe.first.dx, swipe.first.dy);
      for (final q in swipe) {
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path, Paint()..color = Colors.white60..style = PaintingStyle.stroke..strokeWidth = 3);
    }
    if (s._canRoll) sportsLabel(canvas, 'swipe up the lane · flick to hook', Offset(w / 2, h - 50), Colors.white70);
    paintFloats(canvas, s._floats);
  }
}
