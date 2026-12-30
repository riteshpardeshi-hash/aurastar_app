import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import '../../widgets/arcade_demo.dart';
import 'sports_common.dart';

/// Basketball: 45 seconds. Flick the ball up into the hoop. A basket is 2, a clean swish (no
/// rim) 3, and three in a row puts you on fire for double points. Once you reach 10 points the
/// hoop starts moving. A tap without a flick does nothing.
class BasketballGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const BasketballGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<BasketballGame> createState() => _BasketballGameState();
}

/// Points for a basket: 2, or 3 for a swish; doubled from the third basket in a row.
int basketPoints({required bool swish, required int streak}) => (swish ? 3 : 2) * (streak >= 3 ? 2 : 1);

class _BasketballGameState extends State<BasketballGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'basketball';
  static const _length = 45.0, rimHalf = 34.0, gravity = 1500.0;

  ArcadePhase _phase = ArcadePhase.intro;
  double _left = _length, _hoopX = VBoard.width / 2;
  int _points = 0, _streak = 0, _made = 0, _shots = 0;
  Offset _ball = Offset.zero, _v = Offset.zero;
  bool _live = false, _scored = false, _rim = false;
  Offset? _flickFrom;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _rimY => _vb.height * .28;
  Offset get _hand => Offset(VBoard.width / 2, _vb.height - 150);

  void _newBall() {
    _ball = _hand;
    _v = Offset.zero;
    _live = _scored = false;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _left = _length;
      _points = _streak = _made = _shots = 0;
      _hoopX = VBoard.width / 2;
      _floats.clear();
      _newBall();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _down(Offset p) {
    if (_phase == ArcadePhase.playing && !_live) _flickFrom = _vb.toV(p);
  }

  void _up(Offset p) {
    final from = _flickFrom;
    _flickFrom = null;
    if (from == null || _live || _phase != ArcadePhase.playing) return;
    final d = _vb.toV(p) - from;
    if (d.dy > -40) return;
    _v = Offset(d.dx * 2.2, (d.dy * 4.6).clamp(-1650.0, -1000.0));
    _live = true;
    _rim = false;
    _shots++;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _left -= dt;
    if (_left <= 0) return _finish();
    if (_ball == Offset.zero) _newBall();
    if (_points >= 10) _hoopX = VBoard.width / 2 + sin(clock / .9) * 90;
    if (_live) {
      final prevY = _ball.dy;
      _v = Offset(_v.dx, _v.dy + gravity * dt);
      _ball += _v * dt;
      for (final edge in [_hoopX - rimHalf, _hoopX + rimHalf]) {
        if ((_ball.dx - edge).abs() < 16 && (_ball.dy - _rimY).abs() < 14 && _v.dy > 0) {
          _v = Offset((_ball.dx - edge) * 12 + (_ball.dx < edge ? -60 : 60), _v.dy * -.45);
          _rim = true;
        }
      }
      if (!_scored && prevY < _rimY && _ball.dy >= _rimY && _v.dy > 0 && (_ball.dx - _hoopX).abs() < rimHalf - 6) {
        _scored = true;
        _made++;
        _streak++;
        final g = basketPoints(swish: !_rim, streak: _streak);
        _points += g;
        _floats.add(WemeFloat(
          '${_rim ? '+' : 'SWISH +'}$g${_streak >= 3 ? ' 🔥' : ''}',
          Offset(_hoopX, _rimY - 40),
          _streak >= 3 ? AfterHours.gold : Colors.white,
        ));
      }
      if (_ball.dy > _vb.height + 40 || _ball.dx < -40 || _ball.dx > VBoard.width + 40) {
        if (!_scored) _streak = 0;
        _newBall();
      }
    }
    ageFloats(_floats, dt);
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.swipe(Offset(.5, .86), Offset(.5, .3), 'Flick the ball up to shoot'),
        ArcadeDemoStep.swipe(Offset(.5, .86), Offset(.62, .3), 'Aim with the angle of your flick'),
      ]),
      title: 'Basketball',
      eyebrow: 'FLICK',
      howTo:
          '45 seconds. Flick the ball up into the hoop. A clean swish earns a bonus, and 3 in a row puts you on fire for double points. Once you have 10 points, the hoop starts moving.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(_left)}  ·  $score',
      message: _phase == ArcadePhase.playing ? (_streak >= 3 ? '🔥 ON FIRE · double points' : 'Flick up to shoot') : 'Nothing but net',
      score: score,
      resultLine: '$_made baskets from $_shots shots',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('basketball-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onUp: _up,
        painter: _BasketPainter(this),
      ),
    );
  }
}

class _BasketPainter extends VBoardPainter {
  final _BasketballGameState s;
  _BasketPainter(this.s) : super(repaint: s.frame);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    final all = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: AfterHours.field,
          stops: [0, .62, .63, 1],
        ).createShader(all),
    );
    final board = Paint()..color = Colors.white.withValues(alpha: .05)..strokeWidth = 1;
    for (var y = h * .63; y < h; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(w, y), board);
    }
    final hx = s._hoopX, ry = s._rimY;
    const rw = _BasketballGameState.rimHalf;
    // Dark with a silver edge: the ball is silver.
    final glass = RRect.fromRectAndRadius(Rect.fromLTWH(hx - 70, ry - 110, 140, 90), const Radius.circular(8));
    canvas.drawRRect(glass, Paint()..color = AfterHours.gun);
    canvas.drawRRect(
      glass,
      Paint()
        ..color = AfterHours.silver
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawRect(
      Rect.fromLTWH(hx - 30, ry - 70, 60, 46),
      Paint()
        ..color = AfterHours.magenta
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    final net = Paint()
      ..color = Colors.white70
      ..strokeWidth = 2;
    for (var i = 0; i < 7; i++) {
      canvas.drawLine(Offset(hx - rw + i * (rw * 2 / 6), ry), Offset(hx - rw * .6 + i * (rw * 1.2 / 6), ry + 44), net);
    }
    // The ball shrinks a little as it flies away from you.
    final k = s._live ? 1 - ((s._hand.dy - s._ball.dy) / 900).clamp(0.0, .45) : 1.0;
    canvas.save();
    canvas.translate(s._ball.dx, s._ball.dy);
    canvas.scale(k);
    canvas.rotate(s._ball.dx / 40);
    AfterHours.paintBall(canvas, Offset.zero, 20);
    final seam = Paint()
      ..color = const Color(0xFF4A2A8C)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset.zero, 20, seam);
    canvas.drawLine(const Offset(-20, 0), const Offset(20, 0), seam);
    canvas.drawLine(const Offset(0, -20), const Offset(0, 20), seam);
    canvas.restore();
    // The front of the rim, over the ball.
    limb(canvas, Offset(hx - rw, ry), Offset(hx + rw, ry), AfterHours.magenta, 6);
    if (s._phase == ArcadePhase.playing && !s._live) {
      sportsLabel(canvas, 'flick up to shoot', Offset(w / 2, h - 80), Colors.white70);
    }
    paintFloats(canvas, s._floats);
  }
}
