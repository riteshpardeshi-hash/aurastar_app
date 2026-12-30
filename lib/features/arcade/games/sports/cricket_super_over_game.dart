import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Cricket: Super Over. 12 balls, 2 wickets. Tap to swing as the ball reaches the bat: perfect
/// timing is a SIX, a bit off is 4, 2 or 1, way off is an edge that may be caught, and a
/// straight ball left alone is BOWLED. A tap during the run-up is too early and plays a dot,
/// so tapping all the time scores nothing. Points are runs.
class CricketSuperOverGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const CricketSuperOverGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<CricketSuperOverGame> createState() => _CricketSuperOverGameState();
}

enum _Ball { runUp, coming, shot }

/// The runs a swing scores, by how far it was from the perfect moment (0–1 of the ball's
/// flight; the bat is reached at .93). Null means an edge: caught half the time.
int? cricketRunsFor(double timingError) {
  final d = timingError.abs();
  if (d < .03) return 6;
  if (d < .055) return 4;
  if (d < .085) return 2;
  if (d < .12) return 1;
  if (d < .2) return null;
  return 0;
}

class _CricketSuperOverGameState extends State<CricketSuperOverGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'cricket-super-over';
  static const balls = 12, wickets = 2;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  _Ball _ball = _Ball.runUp;
  double _t = 0, _flight = .8, _line = 0, _swing = 0, _shotAngle = 0, _shotPower = 0;
  int _bowled = 0, _runs = 0, _out = 0;
  bool _played = false;
  final List<String> _log = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  void _next() {
    if (_bowled >= balls || _out >= wickets) return _finish();
    _ball = _Ball.runUp;
    _t = 0;
    _flight = .62 + _rng.nextDouble() * .38 - _bowled * .012;
    _line = _rng.nextDouble() * 92 - 46;
    _swing = (_rng.nextDouble() * 2 - 1) * (_bowled > 5 ? 26 : 12);
    _played = false;
    _shotPower = 0;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _bowled = _runs = _out = 0;
      _log.clear();
      _floats.clear();
      _next();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _runs));
  }

  Offset get _note => Offset(VBoard.width / 2, _vb.height * .45);

  void _swingBat() {
    if (_phase != ArcadePhase.playing || _ball != _Ball.coming || _played) return;
    setState(() {
      _played = true;
      _bowled++;
      var r = cricketRunsFor(_t - .93);
      if (r == null && _rng.nextBool()) {
        _out++;
        _log.add('W');
        _floats.add(WemeFloat('CAUGHT! OUT', _note, AfterHours.bad));
      } else {
        r ??= 0;
        _runs += r;
        _log.add('$r');
        _shotPower = switch (r) { 6 => 1.25, 4 => .95, 2 => .55, 1 => .4, _ => 0 };
        _floats.add(WemeFloat(
          switch (r) { 6 => 'SIX! 🔥', 4 => 'FOUR!', 0 => 'DOT', 1 => '1 RUN', _ => '$r RUNS' },
          _note,
          r >= 4 ? AfterHours.gold : Colors.white,
        ));
      }
      _shotAngle = _rng.nextDouble() * 2.4 - 1.2;
      _ball = _Ball.shot;
      _t = 0;
    });
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _t += dt / switch (_ball) { _Ball.runUp => .6, _Ball.coming => _flight, _Ball.shot => 1.1 };
    if (_ball == _Ball.runUp && _t >= 1) {
      _ball = _Ball.coming;
      _t = 0;
    } else if (_ball == _Ball.coming && _t >= 1.05 && !_played) {
      // Left alone: on the stumps it's bowled, outside them a dot.
      _bowled++;
      if (_line.abs() < 26) {
        _out++;
        _log.add('W');
        _floats.add(WemeFloat('BOWLED!', _note, AfterHours.bad));
      } else {
        _log.add('0');
        _floats.add(WemeFloat('LEFT · DOT', _note, Colors.white70));
      }
      _ball = _Ball.shot;
      _t = 0;
    } else if (_ball == _Ball.shot && _t >= 1) {
      _next();
      if (_phase != ArcadePhase.playing) return;
    }
    ageFloats(_floats, dt);
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _runs);
    return ArcadeGameShell(
      title: 'Cricket: Super Over',
      eyebrow: 'TIMING',
      howTo:
          '12 balls, 2 wickets. Tap to swing as the ball reaches your bat. Perfect timing is a SIX; a bit off is 4, 2 or 1. Way off is an edge that may be caught. Leave a straight ball and you\'re bowled.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$_runs/$_out  ·  ${balls - _bowled} BALLS',
      message: _phase == ArcadePhase.playing ? (_ball == _Ball.runUp ? 'Here he comes…' : 'Time your swing!') : 'Smash it for six',
      score: score,
      resultLine: '$_runs runs off $_bowled balls · ${_log.where((x) => x == '6').length} sixes',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('cricket-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: (_) => _swingBat(),
        painter: _CricketPainter(this),
      ),
    );
  }
}

class _CricketPainter extends VBoardPainter {
  final _CricketSuperOverGameState s;
  _CricketPainter(this.s) : super(repaint: s.frame);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    final top = h * .3, bat = h - 150;
    final field = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      field,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFF2E1B57), AfterHours.floorDeep], radius: 1).createShader(field),
    );
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(Rect.fromLTWH(0, i * 110.0, w, 55), Paint()..color = Colors.white.withValues(alpha: .04));
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h * .55), width: 500, height: h * .9),
      Paint()
        ..color = Colors.white.withValues(alpha: .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w / 2 - 48, top - 20, 96, bat - top + 70), const Radius.circular(6)),
      Paint()..color = const Color(0xFF3B3252),
    );
    final crease = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;
    canvas.drawLine(Offset(w / 2 - 48, bat - 10), Offset(w / 2 + 48, bat - 10), crease);
    canvas.drawLine(Offset(w / 2 - 48, top + 20), Offset(w / 2 + 48, top + 20), crease);
    _stumps(canvas, w / 2, top + 12, .7);

    // Bowler.
    final runY = s._ball == _Ball.runUp ? top - 60 + s._t * 60 : top;
    _figure(canvas, Offset(w / 2 + 14, runY), AfterHours.magenta, s._ball == _Ball.runUp ? sin(s.clock * 10) : 0);

    if (s._ball == _Ball.coming) {
      final p = s._t;
      final y = top + 30 + (bat + 10 - top - 30) * p;
      final x = w / 2 + s._line * p + s._swing * sin(p * pi);
      final bounce = p < .62 ? -(1 - pow(p / .62 * 2 - 1, 2)) * 40 : -(1 - pow((p - .62) / .38 * 2 - 1, 2)) * 22;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y + 6), width: 14, height: 6), Paint()..color = AfterHours.shadow);
      // The pink ball of a night match: the bat and stumps it reaches are silver.
      canvas.drawCircle(Offset(x, y + bounce), 8, Paint()..color = AfterHours.magenta);
    }
    if (s._ball == _Ball.shot && s._shotPower > 0) {
      final d = min(1.0, s._t) * 520 * s._shotPower;
      final lift = sin(min(1.0, s._t) * pi) * (s._shotPower > 1 ? 140 : 60);
      canvas.drawCircle(
        Offset(w / 2 + sin(s._shotAngle) * d, bat - cos(s._shotAngle) * d - lift),
        7 + lift / 40,
        Paint()..color = AfterHours.magenta,
      );
    }

    // Batter.
    _stumps(canvas, w / 2, bat + 30, 1);
    final swing = s._ball == _Ball.shot && s._played ? min(1.0, s._t * 5) : 0.0;
    canvas.save();
    canvas.translate(w / 2 - 26, bat + 20);
    limb(canvas, Offset.zero, const Offset(0, -34), Colors.white, 9);
    canvas.drawCircle(const Offset(0, -44), 9, Paint()..color = AfterHours.silver);
    canvas.drawArc(Rect.fromCircle(center: const Offset(0, -48), radius: 9), pi, pi, true, Paint()..color = AfterHours.violet);
    canvas.rotate(-1.1 + swing * 2.2);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -6, 11, 46), const Radius.circular(4)), Paint()..color = AfterHours.silver);
    canvas.restore();

    // This over, ball by ball.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(14, h - 66, w - 28, 50), const Radius.circular(16)),
      Paint()..color = const Color(0xCC05030A),
    );
    final log = s._log;
    for (var i = 0; i < _CricketSuperOverGameState.balls; i++) {
      final c = Offset(36 + i * 28.0, h - 41);
      final x = i < log.length ? log[i] : null;
      canvas.drawCircle(
        c,
        12,
        Paint()
          ..color = switch (x) {
            'W' => AfterHours.bad,
            '6' => AfterHours.gold,
            '4' => AfterHours.blue,
            null => Colors.white12,
            _ => AfterHours.line,
          },
      );
      if (x != null) sportsLabel(canvas, x == '0' ? '•' : x, c, x == '6' ? AfterHours.page : Colors.white, size: 12);
    }
    paintFloats(canvas, s._floats);
  }

  void _stumps(Canvas canvas, double x, double y, double k) {
    for (var i = -1; i <= 1; i++) {
      canvas.drawRect(Rect.fromLTWH(x + i * 9 * k - 2, y - 30 * k, 4 * k, 30 * k), Paint()..color = AfterHours.silver);
    }
    canvas.drawRect(Rect.fromLTWH(x - 12 * k, y - 32 * k, 24 * k, 3 * k), Paint()..color = AfterHours.magenta);
  }

  void _figure(Canvas canvas, Offset at, Color colour, double stride) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(.8);
    final a = stride * 10;
    limb(canvas, const Offset(0, -20), Offset(a, 0), colour, 7);
    limb(canvas, const Offset(0, -20), Offset(-a, 0), colour, 7);
    limb(canvas, const Offset(0, -20), const Offset(0, -46), colour, 7);
    canvas.drawCircle(const Offset(0, -54), 8, Paint()..color = AfterHours.silver);
    canvas.restore();
  }
}
