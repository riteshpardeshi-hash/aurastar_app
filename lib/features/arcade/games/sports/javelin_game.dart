import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Javelin: three throws. The athlete sprints at the foul line on their own; swipe up and
/// forward to throw. The swipe's angle is the release angle (45° flies furthest), a longer
/// swipe throws harder, and the later you throw the faster you're running, but over the line
/// is a foul. A metre is a point.
class JavelinGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const JavelinGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<JavelinGame> createState() => _JavelinGameState();
}

/// How far a javelin flies, in metres: released at [speed] m/s and [degrees] above the ground.
double javelinMetres(double speed, double degrees) => speed * speed * sin(2 * degrees * pi / 180) / 9.8;

class _JavelinGameState extends State<JavelinGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'javelin', throws = 3, runFor = 2.2, startX = 14.0, lineX = 96.0, topSpeed = 30.0;

  ArcadePhase _phase = ArcadePhase.intro;
  int _thrown = 0;
  final List<double> _marks = [];
  double _t = 0, _flightT = 0, _flightFor = 1, _metres = 0, _angle = 0;
  bool _flying = false, _foul = false;
  double? _nextIn;
  Offset? _swipeFrom;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _ground => _vb.height * .62;
  double get _pxPerM => (VBoard.width - lineX - 16) / 100;
  double get _runnerX => startX + (lineX - startX) * pow(min(_t, runFor + .4) / runFor, 1.3);
  double get _speed => min(1.0, _t / runFor);
  int get points => _marks.fold(0.0, (a, b) => a + b).round();

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _thrown = 0;
      _marks.clear();
      _floats.clear();
      _ready();
    });
    startTicker();
  }

  void _ready() {
    _t = _flightT = 0;
    _flying = _foul = false;
    _nextIn = null;
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, points));
  }

  bool get _canThrow => _phase == ArcadePhase.playing && !_flying && _nextIn == null && _vb.ready;

  void _down(Offset raw) => _swipeFrom = _canThrow ? _vb.toV(raw) : null;

  void _up(Offset raw) {
    final a = _swipeFrom;
    _swipeFrom = null;
    if (a == null || !_canThrow) return;
    final b = _vb.toV(raw);
    final up = a.dy - b.dy, fwd = b.dx - a.dx, length = (b - a).distance;
    if (up < 20 || length < 40) return;
    _angle = (atan2(up, max(fwd, 1.0)) * 180 / pi).clamp(5.0, 85.0);
    final power = (length / 260).clamp(.5, 1.0);
    final over = _runnerX > lineX;
    final speed = topSpeed * _speed * power;
    // The run-up is drawn short: throwing from the very start loses 12 m, at the line nothing.
    final behind = max(0.0, (lineX - _runnerX) / (lineX - startX) * 12);
    _metres = over ? 0 : max(0.0, javelinMetres(speed, _angle) - behind);
    _foul = over;
    _flying = true;
    _flightT = 0;
    _flightFor = .8 + _metres / 100;
  }

  void _land() {
    _flying = false;
    _thrown++;
    _marks.add(_foul ? 0 : double.parse(_metres.toStringAsFixed(1)));
    _floats.add(
      WemeFloat(
        _foul ? 'FOUL' : '${_metres.toStringAsFixed(1)} m',
        Offset(VBoard.width / 2, _ground - 120),
        _foul ? const Color(0xFFFF6577) : (_metres >= 70 ? const Color(0xFFF59E0B) : Colors.white),
      ),
    );
    _nextIn = 1.3;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        if (_thrown >= throws) return _finish();
        _ready();
      }
    } else if (_flying) {
      _flightT += dt;
      if (_flightT >= _flightFor) _land();
    } else {
      _t += dt;
      if (_t > runFor + .4) {
        // Ran through the line without throwing.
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
      title: 'Javelin',
      eyebrow: 'THROW',
      howTo:
          'Three throws. Your athlete sprints at the line; swipe up and forward to throw. The swipe\'s angle is the release angle (45° goes furthest), a longer swipe throws harder, and later means faster, but over the line is a FOUL. A metre is a point.',
      accent: const Color(0xFFF97316),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'THROW ${min(throws, _thrown + 1)}/$throws  ·  $score',
      message: _phase == ArcadePhase.playing ? '${points}m so far · swipe before the line' : 'Launch it',
      score: score,
      resultLine: _marks.map((m) => m == 0 ? 'foul' : '${m.toStringAsFixed(1)}m').join(' · '),
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('javelin-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onUp: _up,
        painter: _JavelinPainter(this),
      ),
    );
  }
}

class _JavelinPainter extends VBoardPainter {
  final _JavelinGameState s;
  _JavelinPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const line = _JavelinGameState.lineX;
    final g = s._ground, m = s._pxPerM;
    final sky = Rect.fromLTWH(0, 0, w, g);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E1B4B), Color(0xFFF97316)],
        ).createShader(sky),
    );
    canvas.drawRect(Rect.fromLTWH(0, g, w, h - g), Paint()..color = const Color(0xFF166534));
    canvas.drawRect(Rect.fromLTWH(0, g, line, 10), Paint()..color = const Color(0xFFB45309));
    canvas.drawRect(Rect.fromLTWH(line - 2, g - 2, 4, 14), Paint()..color = Colors.white);
    for (var d = 20; d <= 100; d += 20) {
      final x = line + d * m;
      canvas.drawLine(
        Offset(x, g),
        Offset(x, g + 40),
        Paint()
          ..color = Colors.white24
          ..strokeWidth = 2,
      );
      sportsLabel(canvas, '${d}m', Offset(x, g + 54), Colors.white60, size: 11);
    }
    for (final mark in s._marks) {
      if (mark > 0) canvas.drawCircle(Offset(line + mark * m, g + 4), 4, Paint()..color = const Color(0xFFF59E0B));
    }
    final rx = s._flying || s._nextIn != null ? min(s._runnerX, line + 4) : s._runnerX;
    _athlete(canvas, Offset(rx, g), s._t);
    if (s._flying) {
      final p = min(1.0, s._flightT / s._flightFor);
      final x = line + s._metres * m * p;
      final peak = s._metres * m * tan(s._angle * pi / 180) / 4;
      final y = g - 40 - 4 * peak * p * (1 - p) * (1 - p * .2);
      final tilt = -atan(4 * peak * (1 - 2 * p) / max(1.0, s._metres * m));
      _javelin(canvas, Offset(x, y), tilt);
    } else if (s._nextIn != null && !s._foul) {
      _javelin(canvas, Offset(line + s._metres * m, g - 8), .5);
    } else if (!s._flying && s._nextIn == null) {
      _javelin(canvas, Offset(rx + 4, g - 52), -.25);
    }
    if (s._canThrow) {
      sportsLabel(canvas, 'swipe ↗ to throw · ${(s._speed * 100).round()}% speed', Offset(w / 2, h - 50), Colors.white70);
    }
    paintFloats(canvas, s._floats);
  }

  void _athlete(Canvas canvas, Offset feet, double t) {
    final k = sin(t * 18);
    final hip = feet - const Offset(0, 26), neck = feet - const Offset(0, 50);
    const skin = Color(0xFFFFD8B0), kit = Color(0xFFF97316);
    limb(canvas, hip, feet + Offset(k * 8, 0), skin, 4);
    limb(canvas, hip, feet + Offset(-k * 8, 0), skin, 4);
    limb(canvas, hip, neck, kit, 8);
    limb(canvas, neck, neck + Offset(-10, 12 + k * 3), skin, 3);
    canvas.drawCircle(neck - const Offset(0, 8), 7, Paint()..color = skin);
  }

  void _javelin(Canvas canvas, Offset mid, double tilt) {
    final d = Offset(cos(tilt), sin(tilt)) * 26;
    limb(canvas, mid - d, mid + d, const Color(0xFFE5E7EB), 3);
    limb(canvas, mid + d * .8, mid + d, const Color(0xFFF59E0B), 3);
  }
}
