import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Table Tennis: drag your bat. Every return is +1, and where the ball meets the bat sets the
/// angle (the edges send it wide). Get one past the opponent for +5. Three misses end the
/// match. Each return is a little faster, and the opponent gets quicker as the rally grows.
class TableTennisGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const TableTennisGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<TableTennisGame> createState() => _TableTennisGameState();
}

class _TableTennisGameState extends State<TableTennisGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'table-tennis';
  static const batHalf = 46.0, left = 45.0, right = 345.0, top = 70.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _lives = 3, _points = 0, _rally = 0, _best = 0;
  double _me = VBoard.width / 2, _target = VBoard.width / 2, _op = VBoard.width / 2, _serve = 0, _speed = 330;
  Offset _ball = Offset.zero, _v = Offset.zero;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _bottom => _vb.height - 120;

  void _serveBall() {
    _speed = 330;
    _ball = const Offset(VBoard.width / 2, top + 60);
    _v = Offset(_rng.nextDouble() * 180 - 90, _speed);
    _serve = .8;
    _rally = 0;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _lives = 3;
      _points = _best = 0;
      _me = _target = _op = VBoard.width / 2;
      _floats.clear();
      _serveBall();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _steer(Offset raw) {
    if (_phase == ArcadePhase.playing) _target = _vb.toV(raw).dx;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    if (_serve > 0) {
      _serve -= dt;
      setState(() {});
      return;
    }
    _me += (_target.clamp(left, right) - _me) * min(1, dt * 18);
    final opSpeed = 150 + _rally * 12.0;
    _op += (_ball.dx - _op).clamp(-opSpeed * dt, opSpeed * dt);
    _ball += _v * dt;
    if (_ball.dx < left - 30 || _ball.dx > right + 30) {
      _v = Offset(-_v.dx, _v.dy);
      _ball = Offset(_ball.dx.clamp(left - 30, right + 30), _ball.dy);
    }
    final bottom = _bottom;
    if (_v.dy > 0 && _ball.dy >= bottom - 14 && _ball.dy <= bottom + 8 && (_ball.dx - _me).abs() < batHalf) {
      final off = (_ball.dx - _me) / batHalf;
      _speed = min(760, _speed + 22);
      _v = Offset(off * _speed * .75, -_speed);
      _rally++;
      _best = max(_best, _rally);
      _points++;
      _floats.add(WemeFloat('+1', Offset(_ball.dx, bottom - 40), const Color(0xFF7FF3FF)));
    }
    if (_v.dy < 0 && _ball.dy <= top + 14 && _ball.dy >= top - 8 && (_ball.dx - _op).abs() < 42) {
      _v = Offset((_rng.nextDouble() * 2 - 1) * _speed * .45, _speed);
    }
    if (_ball.dy > _vb.height + 20) {
      _lives--;
      _floats.add(WemeFloat('MISSED', Offset(VBoard.width / 2, bottom - 60), const Color(0xFFFF6577)));
      if (_lives <= 0) return _finish();
      _serveBall();
    } else if (_ball.dy < 10) {
      _points += 5;
      _floats.add(WemeFloat('WINNER! +5', const Offset(VBoard.width / 2, top + 60), const Color(0xFFF59E0B)));
      _serveBall();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Table Tennis',
      eyebrow: 'REFLEX',
      howTo:
          'Drag to move your bat. Every return is +1, and where the ball hits your bat sets the angle: the edges send it wide. Get one past the opponent for +5. Three misses and the match is over.',
      accent: const Color(0xFF48D7FF),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${'♥' * _lives}  ·  $score',
      message: _phase == ArcadePhase.playing ? (_serve > 0 ? 'Get ready…' : 'Rally $_rally') : 'Ping. Pong. Win.',
      score: score,
      resultLine: '$_points points · longest rally $_best',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('table-tennis-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _steer,
        onMove: _steer,
        painter: _TablePainter(this),
      ),
    );
  }
}

class _TablePainter extends VBoardPainter {
  final _TableTennisGameState s;
  _TablePainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const l = _TableTennisGameState.left, r = _TableTennisGameState.right, t = _TableTennisGameState.top;
    final b = s._bottom;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF0A1430));
    final table = Rect.fromLTRB(l - 10, t, r + 10, b);
    canvas.drawRRect(RRect.fromRectAndRadius(table, const Radius.circular(10)), Paint()..color = const Color(0xFF1D4ED8));
    final chalk = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(RRect.fromRectAndRadius(table, const Radius.circular(10)), chalk);
    canvas.drawLine(Offset(w / 2, t), Offset(w / 2, b), chalk);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(l - 18, (t + b) / 2 - 3, r + 18, (t + b) / 2 + 3), const Radius.circular(3)),
      Paint()..color = Colors.white.withValues(alpha: .85),
    );
    void bat(double x, double y, Color colour) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 92, height: 16), const Radius.circular(8)),
      Paint()..color = colour,
    );
    bat(s._op, t - 6, const Color(0xFF111111));
    bat(s._me, b + 6, const Color(0xFFEF4444));
    if (s._ball != Offset.zero) {
      canvas.drawOval(Rect.fromCenter(center: s._ball + const Offset(6, 8), width: 14, height: 8), Paint()..color = Colors.black26);
      canvas.drawCircle(s._ball, 8, Paint()..color = const Color(0xFFFFF7D6));
    }
    if (s._phase == ArcadePhase.playing) sportsLabel(canvas, 'drag to move your bat', Offset(w / 2, b + 60), Colors.white70);
    paintFloats(canvas, s._floats);
  }
}
