import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'weme_common.dart';

/// WeMe Pass the Packet: the packet travels round a circle of friends and waits a moment at each.
/// Tap only while it waits in front of YOU to grab a chip (a quick grab earns a bonus); a tap on
/// anyone else's turn costs 5, so tapping all the time earns nothing. It speeds up. 30 seconds.
class PassThePacketGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const PassThePacketGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<PassThePacketGame> createState() => _PassThePacketGameState();
}

class _PassThePacketGameState extends State<PassThePacketGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'weme-pass-the-packet';
  static const _length = 30.0;
  static const seats = 6; // seat 0 is you, at the bottom
  static const faces = ['🫵', '😄', '🤓', '😜', '🥳', '😎'];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _left = _length, _angle = 0, _wait = 0, _waited = 0, _speed = 3.2, _shake = 0;
  int _target = 1, _points = 0, _grabs = 0, _fouls = 0;
  bool _waiting = false;
  final List<WemeFloat> _floats = [];
  Size _board = Size.zero;

  /// Whether the packet is waiting in front of the player right now.
  bool get yourTurn => _waiting && _target % seats == 0;

  static double seatAngle(int i) => pi / 2 + i * (pi * 2 / seats);

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _left = _length;
      _angle = seatAngle(1);
      _target = 2;
      _waiting = false;
      _speed = 3.2;
      _points = _grabs = _fouls = 0;
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _passOn() {
    _waiting = false;
    _target = (_target + 1 + _rng.nextInt(3)) % seats;
    _speed = min(8, _speed + .12);
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing) return;
    _left -= dt;
    if (_left <= 0) return _finish();
    _shake = max(0, _shake - dt * 3);
    if (!_waiting) {
      var d = seatAngle(_target) - _angle;
      while (d < -pi) {
        d += pi * 2;
      }
      while (d > pi) {
        d -= pi * 2;
      }
      final step = _speed * dt;
      if (d.abs() <= step) {
        _angle = seatAngle(_target);
        _waiting = true;
        _waited = 0;
        _wait = _target % seats == 0 ? max(.55, 1.15 - (_length - _left) * .02) : .35 + _rng.nextDouble() * .55;
      } else {
        _angle += d.sign * step;
      }
    } else {
      _wait -= dt;
      _waited += dt;
      if (_wait <= 0) {
        if (yourTurn) _floats.add(WemeFloat('TOO SLOW', _note, Colors.white70));
        _passOn();
      }
    }
    for (final f in _floats) {
      f.age += dt;
    }
    _floats.removeWhere((f) => f.age > .9);
    refresh();
  }

  Offset get _note => Offset(_board.width / 2, _board.height * .85);

  void _tap() {
    if (_phase != ArcadePhase.playing) return;
    setState(() {
      if (yourTurn) {
        final bonus = max(0, (6 - _waited * 6).round());
        _points += 4 + bonus;
        _grabs++;
        _floats.add(WemeFloat(bonus > 3 ? '+${4 + bonus} QUICK!' : '+${4 + bonus}', _note, WemeColors.yellow));
        _passOn();
      } else {
        _points = max(0, _points - 5);
        _fouls++;
        _shake = 1;
        _floats.add(WemeFloat('NOT YOUR TURN −5', _note, AfterHours.bad));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Pass the Packet',
      eyebrow: 'WEME · TIMING',
      howTo:
          'The packet goes round the friend circle. Tap only when it waits in front of YOU (bottom, glowing): a quick grab scores more. Tapping on anyone else\'s turn costs points. It gets faster. 30 seconds.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(_left)}  ·  ${arcadeAura(id, _points)}',
      message: _phase != ArcadePhase.playing ? 'Wait for your turn' : (yourTurn ? 'GRAB IT!' : 'Wait for your turn…'),
      score: arcadeAura(id, _points),
      resultLine: '$_grabs chips grabbed · $_fouls early grabs',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          _board = box.biggest;
          return GestureDetector(
            key: const Key('weme-pass-board'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _tap(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: RepaintBoundary(child: CustomPaint(size: box.biggest, painter: _PassPainter(this))),
            ),
          );
        },
      ),
    );
  }
}

class _PassPainter extends CustomPainter {
  final _PassThePacketGameState s;
  _PassPainter(this.s) : super(repaint: s.frame);

  @override
  void paint(Canvas canvas, Size size) {
    paintSunburst(canvas, size, WemeColors.teal, s.clock);
    final cx = size.width / 2 + sin(s.clock * 60) * s._shake * 6, cy = size.height * .48;
    final r = min(size.width, size.height) * .34;
    canvas.drawCircle(Offset(cx, cy), r + 34, Paint()..color = Colors.white.withValues(alpha: .18));
    for (var i = 0; i < _PassThePacketGameState.seats; i++) {
      final a = _PassThePacketGameState.seatAngle(i), at = Offset(cx + cos(a) * r, cy + sin(a) * r);
      final you = i == 0, glow = you && s.yourTurn;
      if (glow) {
        canvas.drawCircle(at, 46 + sin(s.clock * 12) * 4, Paint()..color = WemeColors.yellow.withValues(alpha: .6)..style = PaintingStyle.stroke..strokeWidth = 6);
      }
      canvas.drawCircle(at, you ? 38 : 30, Paint()..color = glow ? WemeColors.yellow : (you ? AfterHours.silver : const Color(0xFF2A2140)));
      paintCentredText(canvas, _PassThePacketGameState.faces[i], at, TextStyle(fontSize: you ? 36 : 28));
      if (you) {
        paintCentredText(canvas, 'YOU', at + const Offset(0, 54),
            const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'));
      }
    }
    // The packet, travelling just inside the circle.
    final p = Offset(cx + cos(s._angle) * (r - 72), cy + sin(s._angle) * (r - 72));
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(s._angle - pi / 2);
    final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 46, height: 62), const Radius.circular(8));
    canvas.drawRRect(body.inflate(2), Paint()..color = Colors.white);
    canvas.drawRRect(body, Paint()..color = WemeColors.red);
    paintCentredText(canvas, 'WE\nME', Offset.zero,
        const TextStyle(color: Colors.white, fontSize: 13, height: .9, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 2.9));
    canvas.restore();
    paintFloats(canvas, s._floats);
  }

  @override
  bool shouldRepaint(_PassPainter old) => true;
}
