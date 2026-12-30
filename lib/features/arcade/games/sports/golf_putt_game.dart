import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Golf Putt: six greens. Drag back from the ball and let go to putt; the green's slope (the
/// arrows) bends the roll, and a ball going too fast lips out. A hole in one is 10, two putts
/// 6, three 3, four 1; after four the hole is given up.
class GolfPuttGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const GolfPuttGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<GolfPuttGame> createState() => _GolfPuttGameState();
}

/// Points for holing out in [strokes] putts.
int golfPoints(int strokes) => switch (strokes) {
  1 => 10,
  2 => 6,
  3 => 3,
  4 => 1,
  _ => 0,
};

/// Whether a ball at [distance] from the cup's centre, rolling at [speed], drops in.
bool golfDrops(double distance, double speed) => distance < 11 && speed < 330;

class _Hole {
  final Offset tee, cup, slope;
  final List<Rect> blocks;
  const _Hole(this.tee, this.cup, this.slope, [this.blocks = const []]);
}

class _GolfPuttGameState extends State<GolfPuttGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'golf-putt', maxStrokes = 4, maxPull = 140.0;
  // The greens are laid out on a 390 × 560 board and squeezed to fit a shorter one.
  static const _top = 40.0, _bottom = 560.0;
  Rect get green => Rect.fromLTRB(30, _top, 360, _vb.ready ? min(_bottom, _vb.height - 80) : _bottom);
  double get _k => (green.bottom - _top) / (_bottom - _top);
  Offset _fit(Offset p) => Offset(p.dx, _top + (p.dy - _top) * _k);
  Offset get _cup => _fit(_h.cup);
  List<Rect> get _blocks => [for (final b in _h.blocks) Rect.fromPoints(_fit(b.topLeft), _fit(b.bottomRight))];

  // Six greens, from a straight putt to a sloped dog-leg round a bunker.
  static const _holes = [
    _Hole(Offset(195, 500), Offset(195, 130), Offset.zero),
    _Hole(Offset(110, 500), Offset(270, 140), Offset(-60, 0)),
    _Hole(Offset(280, 500), Offset(120, 160), Offset(50, 30)),
    _Hole(Offset(195, 510), Offset(195, 110), Offset(0, 40), [Rect.fromLTWH(150, 290, 90, 26)]),
    _Hole(Offset(90, 500), Offset(300, 120), Offset(-40, -40), [Rect.fromLTWH(60, 250, 170, 24)]),
    _Hole(Offset(300, 510), Offset(90, 120), Offset(70, 0), [Rect.fromLTWH(170, 200, 24, 170)]),
  ];

  ArcadePhase _phase = ArcadePhase.intro;
  int _hole = 0, _strokes = 0, _points = 0, _holed = 0;
  Offset _ball = _holes[0].tee, _v = Offset.zero;
  Offset? _pull;
  bool _rolling = false;
  double? _nextIn;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  _Hole get _h => _holes[_hole];

  void _setHole(int i) {
    _hole = i;
    _strokes = 0;
    _ball = _fit(_holes[i].tee);
    _v = Offset.zero;
    _rolling = false;
    _pull = null;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _points = _holed = 0;
      _nextIn = null;
      _floats.clear();
      _setHole(0);
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  bool get _ready => _phase == ArcadePhase.playing && !_rolling && _nextIn == null;

  void _down(Offset raw) {
    if (_ready && (_vb.toV(raw) - _ball).distance < 60) _pull = _vb.toV(raw);
  }

  void _move(Offset raw) {
    if (_pull != null) _pull = _vb.toV(raw);
  }

  void _up(Offset raw) {
    final pull = _pull;
    _pull = null;
    if (pull == null || !_ready) return;
    final d = _ball - pull;
    final length = min(maxPull, d.distance);
    if (length < 8) return;
    _v = d / d.distance * length * 6;
    _strokes++;
    _rolling = true;
  }

  void _holeDone(int strokes, String note, Color colour) {
    final add = golfPoints(strokes);
    _points += add;
    if (add > 0) _holed++;
    _floats.add(WemeFloat(add > 0 ? '$note +$add' : note, _cup + const Offset(0, 50), colour));
    _nextIn = 1.2;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing) return;
    ageFloats(_floats, dt);
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        _nextIn = null;
        if (_hole + 1 >= _holes.length) return _finish();
        _setHole(_hole + 1);
      }
      refresh();
      return;
    }
    if (_rolling) {
      for (var k = 0; k < 4; k++) {
        final step = dt / 4;
        _v += _h.slope * step * 4;
        _v *= max(0.0, 1 - 1.15 * step);
        var next = _ball + _v * step;
        if (next.dx < green.left + 7 || next.dx > green.right - 7) {
          _v = Offset(-_v.dx * .7, _v.dy);
          next = Offset(next.dx.clamp(green.left + 7, green.right - 7), next.dy);
        }
        if (next.dy < green.top + 7 || next.dy > green.bottom - 7) {
          _v = Offset(_v.dx, -_v.dy * .7);
          next = Offset(next.dx, next.dy.clamp(green.top + 7, green.bottom - 7));
        }
        for (final b in _blocks) {
          if (!b.inflate(7).contains(next)) continue;
          final fromSide = _ball.dx <= b.left - 7 || _ball.dx >= b.right + 7;
          _v = fromSide ? Offset(-_v.dx * .7, _v.dy) : Offset(_v.dx, -_v.dy * .7);
          next = _ball;
        }
        _ball = next;
        if (golfDrops((_ball - _cup).distance, _v.distance)) {
          _rolling = false;
          _ball = _cup;
          _v = Offset.zero;
          _holeDone(_strokes, _strokes == 1 ? 'HOLE IN ONE!' : 'IN!', _strokes == 1 ? AfterHours.gold : AfterHours.good);
          break;
        }
        if (_v.distance < 9) {
          _rolling = false;
          _v = Offset.zero;
          if (_strokes >= maxStrokes) _holeDone(maxStrokes + 1, 'PICKED UP', AfterHours.bad);
          break;
        }
      }
    }
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Golf Putt',
      eyebrow: 'PUTT',
      howTo:
          'Six greens. Drag back from the ball and let go to putt. The arrows show the slope, which bends your roll, and a ball rolling too fast lips out. Hole in one 10, two putts 6, three 3, four 1.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'HOLE ${_hole + 1}/${_holes.length}  ·  $score',
      message: _phase == ArcadePhase.playing ? 'putt ${min(maxStrokes, _strokes + 1)} of $maxStrokes · read the slope' : 'Sink it',
      score: score,
      resultLine: '$_holed of ${_holes.length} holed · $_points points',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('golf-board'),
        onSize: (s) {
          // The board can change height after the game starts: keep the ball where it was on
          // the green, squeezed or stretched with it.
          final was = _k;
          _vb = VBoard(s);
          if (_k != was) _ball = Offset(_ball.dx, _top + (_ball.dy - _top) * _k / was);
        },
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _GolfPainter(this),
      ),
    );
  }
}

class _GolfPainter extends VBoardPainter {
  final _GolfPuttGameState s;
  _GolfPainter(this.s) : super(repaint: s.frame);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    final g = s.green;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = AfterHours.page);
    canvas.drawRRect(RRect.fromRectAndRadius(g.inflate(10), const Radius.circular(40)), Paint()..color = const Color(0xFF3A3152));
    canvas.drawRRect(RRect.fromRectAndRadius(g, const Radius.circular(32)), Paint()..color = AfterHours.floor);
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(Rect.fromLTWH(g.left, g.top + i * 52, g.width, 26), Paint()..color = Colors.white.withValues(alpha: .035));
    }
    final hole = s._h;
    if (hole.slope != Offset.zero) {
      final dir = hole.slope / hole.slope.distance;
      final arrow = Paint()..color = Colors.white.withValues(alpha: .22);
      for (var x = g.left + 50; x < g.right; x += 90) {
        for (var y = g.top + 60; y < g.bottom; y += 110) {
          final c = Offset(x, y), tip = c + dir * 16, side = Offset(-dir.dy, dir.dx) * 6;
          canvas.drawPath(
            Path()
              ..moveTo(tip.dx, tip.dy)
              ..lineTo((c - dir * 6 + side).dx, (c - dir * 6 + side).dy)
              ..lineTo((c - dir * 6 - side).dx, (c - dir * 6 - side).dy)
              ..close(),
            arrow,
          );
        }
      }
    }
    for (final b in s._blocks) {
      canvas.drawRRect(RRect.fromRectAndRadius(b, const Radius.circular(10)), Paint()..color = AfterHours.steel);
    }
    canvas.drawCircle(s._cup, 11, Paint()..color = AfterHours.violet);
    canvas.drawCircle(s._cup, 9, Paint()..color = AfterHours.page);
    limb(canvas, s._cup, s._cup - const Offset(0, 46), Colors.white, 2);
    canvas.drawPath(
      Path()
        ..moveTo(s._cup.dx, s._cup.dy - 46)
        ..lineTo(s._cup.dx + 22, s._cup.dy - 39)
        ..lineTo(s._cup.dx, s._cup.dy - 32)
        ..close(),
      Paint()..color = AfterHours.magenta,
    );
    final pull = s._pull;
    if (pull != null) {
      final d = s._ball - pull;
      if (d.distance > 0) {
        final length = min(_GolfPuttGameState.maxPull, d.distance), dir = d / d.distance;
        final aim =
            Paint()
              ..color = Colors.white70
              ..strokeWidth = 3;
        for (var t = 0.0; t < length * 1.8; t += 14) {
          canvas.drawLine(s._ball + dir * t, s._ball + dir * min(t + 7, length * 1.8), aim);
        }
        sportsLabel(canvas, '${(length / _GolfPuttGameState.maxPull * 100).round()}%', s._ball + const Offset(0, 30), Colors.white);
      }
    }
    canvas.drawCircle(s._ball + const Offset(2, 3), 7, Paint()..color = Colors.black26);
    AfterHours.paintBall(canvas, s._ball, 7);
    if (s._ready) sportsLabel(canvas, 'drag back from the ball · let go', Offset(w / 2, g.bottom + 34), Colors.white70);
    sportsLabel(canvas, 'STROKES ${s._strokes}', Offset(w / 2, g.bottom + 60), AfterHours.mute, size: 12);
    paintFloats(canvas, s._floats);
  }
}
