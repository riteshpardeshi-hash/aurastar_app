import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Free Kick: 8 kicks over a wall. Swipe up from the ball: the end of the swipe aims, a curved
/// swipe bends the shot round the wall, a longer one lifts it. A goal is 10, a top corner 15.
class FreeKickGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const FreeKickGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<FreeKickGame> createState() => _FreeKickGameState();
}

/// How much a swipe bends: how far its middle strays from the straight line between its ends
/// (a swipe bowed to the left curls the ball right, like the inside of the foot).
double swipeCurl(List<Offset> swipe) {
  if (swipe.length < 3) return 0;
  final a = swipe.first, b = swipe.last, m = swipe[swipe.length ~/ 2];
  return ((m.dx - (a.dx + b.dx) / 2) * -2.2).clamp(-120.0, 120.0);
}

class _Kick {
  final Offset from, to;
  final double curl, lift;
  double t = 0;
  bool blocked = false, wallChecked = false, done = false;
  _Kick(this.from, this.to, this.curl, this.lift);

  Offset groundAt(double p) => Offset.lerp(from, to, p)! + Offset(sin(p * pi) * curl, 0);
  double heightAt(double p) => sin(p * pi) * lift;
}

class _FreeKickGameState extends State<FreeKickGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'free-kick';
  static const kicks = 8, goalLeft = 75.0, goalWidth = 240.0, goalTop = 80.0, goalHeight = 90.0, wallY = 330.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _taken = 0, _points = 0, _goals = 0;
  Offset _ball = Offset.zero;
  double _keeper = VBoard.width / 2, _keeperTo = VBoard.width / 2;
  double? _nextIn;
  _Kick? _kick;
  List<Offset>? _swipe;
  final List<double> _wall = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  void _setUp() {
    _ball = Offset(120 + _rng.nextDouble() * 150, _vb.height - 150);
    _kick = null;
    _keeper = _keeperTo = VBoard.width / 2;
    final centre = ((_ball.dx + VBoard.width / 2) / 2).clamp(goalLeft + 50, goalLeft + goalWidth - 50);
    _wall
      ..clear()
      ..addAll([for (var i = 0; i < 4; i++) centre - 45 + i * 30]);
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _taken = _points = _goals = 0;
      _nextIn = null;
      _floats.clear();
      _setUp();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _down(Offset raw) {
    if (_phase == ArcadePhase.playing && _kick == null && _nextIn == null) _swipe = [_vb.toV(raw)];
  }

  void _move(Offset raw) => _swipe?.add(_vb.toV(raw));

  void _up(Offset raw) {
    final swipe = _swipe;
    _swipe = null;
    if (swipe == null || _kick != null) return;
    swipe.add(_vb.toV(raw));
    final a = swipe.first, b = swipe.last;
    final dy = b.dy - a.dy;
    if (dy > -50) return;
    final length = -dy;
    final to = Offset(_ball.dx + (b.dx - a.dx) * 1.4, goalTop + goalHeight - ((length - 80) * .5).clamp(0.0, 150.0));
    _kick = _Kick(_ball, to, swipeCurl(swipe), (length * .35).clamp(40.0, 140.0));
    _keeperTo = (_ball.dx + (VBoard.width / 2 - _ball.dx) * .3 + _rng.nextDouble() * 80 - 40).clamp(goalLeft + 30, goalLeft + goalWidth - 30);
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    if (_ball == Offset.zero) _setUp();
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        _nextIn = null;
        if (_taken >= kicks) return _finish();
        _setUp();
      }
    }
    final k = _kick;
    if (k != null && !k.done) {
      k.t += dt / .9;
      // The keeper reads the shot late: he sets himself, then goes for where it's headed.
      final late = k.t > .45;
      _keeper += ((late ? k.to.dx : _keeperTo) - _keeper) * min(1, dt * (late ? 3.2 : 5));
      final p = min(1.0, k.t);
      if (!k.wallChecked && k.groundAt(p).dy <= wallY) {
        k.wallChecked = true;
        final x = k.groundAt(p).dx;
        if (k.heightAt(p) < 70 && _wall.any((w) => (w - x).abs() < 20)) k.blocked = true;
      }
      if (k.t >= 1) {
        k.done = true;
        _taken++;
        final inX = k.to.dx > goalLeft + 6 && k.to.dx < goalLeft + goalWidth - 6, inY = k.to.dy > goalTop + 5;
        final corner = (k.to.dx < goalLeft + 50 || k.to.dx > goalLeft + goalWidth - 50) && k.to.dy < goalTop + 40;
        final String note;
        var good = false;
        if (k.blocked) {
          note = 'HIT THE WALL';
        } else if (!inX) {
          note = 'WIDE';
        } else if (!inY) {
          note = 'OVER THE BAR';
        } else if ((k.to.dx - _keeper).abs() < 44 && !corner) {
          note = 'SAVED!';
        } else {
          good = true;
          _goals++;
          _points += corner ? 15 : 10;
          note = corner ? 'TOP BINS! +15' : 'GOAL! +10';
        }
        _floats.add(WemeFloat(note, const Offset(VBoard.width / 2, goalTop + goalHeight + 90), good ? const Color(0xFF36DCA2) : const Color(0xFFFF6577)));
        _nextIn = 1;
      }
    }
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Free Kick',
      eyebrow: 'CURL',
      howTo:
          '8 free kicks over the wall. Swipe up from the ball: the end of your swipe aims, a curved swipe bends the shot round the wall, and a longer swipe lifts it. 10 a goal, 15 in a top corner.',
      accent: const Color(0xFF06B6D4),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'KICK ${min(kicks, _taken + 1)}/$kicks  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_goals goal${_goals == 1 ? '' : 's'} · bend it round the wall' : 'Bend it like a pro',
      score: score,
      resultLine: '$_goals goals from $_taken free kicks',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('free-kick-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _FreeKickPainter(this),
      ),
    );
  }
}

class _FreeKickPainter extends VBoardPainter {
  final _FreeKickGameState s;
  _FreeKickPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const gx = _FreeKickGameState.goalLeft, gw = _FreeKickGameState.goalWidth, gy = _FreeKickGameState.goalTop, gh = _FreeKickGameState.goalHeight;
    const wallY = _FreeKickGameState.wallY;
    final all = Rect.fromLTWH(0, 0, w, h);
    final grass = (gy + gh * .9) / h;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFF0B1A3A), Color(0xFF1B3D7A), Color(0xFF2F8F3A), Color(0xFF1F6B2A)],
          stops: [0, grass, grass + .001, 1],
        ).createShader(all),
    );
    for (var i = 0; i < 12; i++) {
      canvas.drawRect(Rect.fromLTWH(0, gy + gh + i * 60, w, 30), Paint()..color = Colors.white.withValues(alpha: .05));
    }
    canvas.drawRect(const Rect.fromLTWH(gx, gy, gw, gh), Paint()..color = Colors.white.withValues(alpha: .12));
    canvas.drawPath(
      Path()..moveTo(gx, gy + gh)..lineTo(gx, gy)..lineTo(gx + gw, gy)..lineTo(gx + gw, gy + gh),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s._keeper - 14, gy + gh - 52, 28, 44), const Radius.circular(9)),
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.drawCircle(Offset(s._keeper, gy + gh - 60), 8, Paint()..color = const Color(0xFFFFD8B0));
    for (final x in s._wall) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 12, wallY - 46, 24, 46), const Radius.circular(8)), Paint()..color = const Color(0xFFE11D48));
      canvas.drawCircle(Offset(x, wallY - 54), 8, Paint()..color = const Color(0xFFFFD8B0));
    }
    var at = s._ball, lift = 0.0, k = 1.0;
    final kick = s._kick;
    if (kick != null) {
      final p = min(1.0, kick.t);
      at = kick.groundAt(p);
      lift = kick.heightAt(p);
      k = 1 - p * .55;
      if (kick.blocked && at.dy < wallY) at = Offset(at.dx, wallY + 10);
    }
    if (at != Offset.zero) {
      canvas.drawOval(Rect.fromCenter(center: at + const Offset(0, 8), width: 24 * k, height: 10 * k), Paint()..color = Colors.black26);
      final ball = at - Offset(0, lift * .35);
      canvas.drawCircle(ball, 14 * k, Paint()..color = Colors.white);
      canvas.drawCircle(ball, 4 * k, Paint()..color = const Color(0xFF111111));
    }
    final swipe = s._swipe;
    if (swipe != null && swipe.length > 1) {
      final path = Path()..moveTo(swipe.first.dx, swipe.first.dy);
      for (final q in swipe) {
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path, Paint()..color = Colors.white60..style = PaintingStyle.stroke..strokeWidth = 3);
    }
    if (s._phase == ArcadePhase.playing && kick == null) sportsLabel(canvas, 'swipe up · curve it to bend the ball', Offset(w / 2, h - 50), Colors.white70);
    paintFloats(canvas, s._floats);
  }
}
