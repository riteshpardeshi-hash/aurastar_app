import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Goalkeeper: 40 seconds in goal. Drag to move along the line and get your gloves to each
/// shot. A save is +5, a goal −3. Shots come faster and curl later as the clock runs down.
class GoalkeeperGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const GoalkeeperGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<GoalkeeperGame> createState() => _GoalkeeperGameState();
}

class _Shot {
  final double fromX, toX, flight, curl;
  double t = 0;
  bool done = false;
  _Shot(this.fromX, this.toX, this.flight, this.curl);
}

class _GoalkeeperGameState extends State<GoalkeeperGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'goalkeeper';
  static const _length = 40.0, goalLeft = 40.0, goalWidth = VBoard.width - 80, reach = 52.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _left = _length, _keeperX = VBoard.width / 2, _spawn = .6;
  int _points = 0, _saves = 0, _conceded = 0;
  final List<_Shot> _shots = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _line => _vb.height - 150;
  double get _strikers => _vb.height * .2;

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _left = _length;
      _points = _saves = _conceded = 0;
      _keeperX = VBoard.width / 2;
      _spawn = .6;
      _shots.clear();
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _moveTo(Offset p) {
    if (_phase != ArcadePhase.playing) return;
    _keeperX = _vb.toV(p).dx.clamp(goalLeft + 30, goalLeft + goalWidth - 30);
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _left -= dt;
    if (_left <= 0) return _finish();
    final elapsed = _length - _left;
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = max(.55, 1.25 - elapsed * .018);
      _shots.add(_Shot(
        60 + _rng.nextDouble() * (VBoard.width - 120),
        goalLeft + 20 + _rng.nextDouble() * (goalWidth - 40),
        max(.55, 1.05 - elapsed * .012),
        (_rng.nextDouble() * 2 - 1) * (elapsed > 12 ? 90 : 30),
      ));
    }
    for (final s in _shots) {
      s.t += dt / s.flight;
      if (s.t >= 1 && !s.done) {
        s.done = true;
        final at = Offset(s.toX, _line - 40);
        if ((s.toX - _keeperX).abs() < reach) {
          _saves++;
          _points += 5;
          _floats.add(WemeFloat('SAVE! +5', at, const Color(0xFF36DCA2)));
        } else {
          _conceded++;
          _points = max(0, _points - 3);
          _floats.add(WemeFloat('GOAL −3', at, const Color(0xFFFF6577)));
        }
      }
    }
    _shots.removeWhere((s) => s.t > 1.15);
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Goalkeeper',
      eyebrow: 'REFLEX',
      howTo:
          '40 seconds in goal. Drag left and right to get your gloves to each shot. A save is +5, a goal costs 3. The shots get faster and curl later as you go.',
      accent: const Color(0xFFF107A3),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(_left)}  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_saves saves · $_conceded let in' : 'Keep a clean sheet',
      score: score,
      resultLine: '$_saves saves · $_conceded goals let in',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('goalkeeper-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _moveTo,
        onMove: _moveTo,
        painter: _KeeperPainter(this),
      ),
    );
  }
}

class _KeeperPainter extends VBoardPainter {
  final _GoalkeeperGameState s;
  _KeeperPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    final line = s._line, top = s._strikers;
    final all = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFF0B1A3A), Color(0xFF14305E), Color(0xFF2F8F3A), Color(0xFF1F6B2A)],
          stops: [0, (top - 30) / h, (top - 30) / h + .001, 1],
        ).createShader(all),
    );
    for (var i = 0; i < 12; i++) {
      canvas.drawRect(Rect.fromLTWH(0, top - 30 + i * 66, w, 33), Paint()..color = Colors.white.withValues(alpha: .05));
    }
    for (var i = 0; i < 3; i++) {
      final x = w * (.25 + i * .25);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 10, top - 26, 20, 26), const Radius.circular(6)), Paint()..color = const Color(0xFF06B6D4));
      canvas.drawCircle(Offset(x, top - 34), 7, Paint()..color = const Color(0xFFFFD8B0));
    }
    const gl = _GoalkeeperGameState.goalLeft, gw = _GoalkeeperGameState.goalWidth;
    canvas.drawRect(Rect.fromLTWH(gl, line + 10, gw, 70), Paint()..color = Colors.white.withValues(alpha: .12));
    limb(canvas, Offset(gl, line + 80), Offset(gl, line + 10), Colors.white, 7);
    limb(canvas, Offset(gl + gw, line + 80), Offset(gl + gw, line + 10), Colors.white, 7);
    canvas.drawLine(Offset(0, line + 10), Offset(w, line + 10), Paint()..color = Colors.white..strokeWidth = 3);

    for (final shot in s._shots) {
      final p = min(1.0, shot.t);
      final x = shot.fromX + (shot.toX - shot.fromX) * p + sin(p * pi) * shot.curl;
      final y = top + (line - top) * p;
      final k = .5 + p * .7;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y + 14 * k), width: 20 * k, height: 8 * k), Paint()..color = Colors.black26);
      canvas.save();
      canvas.translate(x, y - sin(p * pi) * 30);
      canvas.scale(k);
      canvas.drawCircle(Offset.zero, 14, Paint()..color = Colors.white);
      canvas.drawCircle(Offset.zero, 4, Paint()..color = const Color(0xFF111111));
      canvas.restore();
    }

    canvas.save();
    canvas.translate(s._keeperX, line);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -56, 40, 50), const Radius.circular(12)), Paint()..color = const Color(0xFFF107A3));
    canvas.drawCircle(const Offset(0, -66), 11, Paint()..color = const Color(0xFFFFD8B0));
    limb(canvas, const Offset(-18, -46), const Offset(-46, -36), const Color(0xFFF107A3), 9);
    limb(canvas, const Offset(18, -46), const Offset(46, -36), const Color(0xFFF107A3), 9);
    canvas.drawCircle(const Offset(-50, -35), 9, Paint()..color = const Color(0xFF22C55E));
    canvas.drawCircle(const Offset(50, -35), 9, Paint()..color = const Color(0xFF22C55E));
    canvas.restore();
    if (s._phase == ArcadePhase.playing) sportsLabel(canvas, 'drag to move', Offset(w / 2, h - 30), Colors.white70);
    paintFloats(canvas, s._floats);
  }
}
