import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'weme_common.dart';

/// WeMe Pack the Crunch: a packet spins; tap to launch a chip up into it, where it sticks. Hit a
/// chip that's already there and you lose a life. Pack every chip to clear a level; each level
/// spins faster, and from level 3 it reverses. 3 lives. One point a chip (40 is a full score).
class PackTheCrunchGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const PackTheCrunchGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<PackTheCrunchGame> createState() => _PackTheCrunchGameState();
}

class _PackTheCrunchGameState extends State<PackTheCrunchGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'weme-pack-the-crunch';

  /// Two chips closer than this (radians, round the packet) crunch.
  static const gap = .34;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _rot = 0, _spin = 1.6, _flip = 3, _shake = 0;
  double? _flying; // distance the launched chip still has to travel, 0–1
  int _lives = 3, _level = 1, _need = 8, _packed = 0, _total = 0;
  final List<double> _stuck = []; // packet-local angles of the chips in the packet
  final List<WemeFloat> _floats = [];
  Size _board = Size.zero;

  void _newLevel() {
    _stuck
      ..clear()
      ..addAll([for (var i = 0; i < min(4, _level); i++) i * pi * 2 / min(4, _level) + .5]);
    _need = 6 + _level * 2;
    _packed = 0;
    _spin = (1.6 + _level * .35) * (_level.isOdd ? 1 : -1);
    _flip = 2 + _rng.nextDouble() * 2;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _lives = 3;
      _level = 1;
      _total = 0;
      _flying = null;
      _rot = 0;
      _floats.clear();
      _newLevel();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _total));
  }

  void _launch() {
    if (_phase != ArcadePhase.playing || _flying != null) return;
    setState(() => _flying = 1);
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing) return;
    _shake = max(0, _shake - dt * 3);
    if (_level >= 3) {
      _flip -= dt;
      if (_flip <= 0) {
        _spin = -_spin * (.8 + _rng.nextDouble() * .5);
        _flip = 1.5 + _rng.nextDouble() * 2;
      }
    }
    _rot += _spin * dt;
    if (_flying != null) {
      _flying = _flying! - dt * 3.2;
      if (_flying! <= 0) {
        _flying = null;
        // The chip lands at the bottom of the packet: packet-local angle −rot.
        final a = -_rot;
        final hit = _stuck.any((s) => (((s - a) % (pi * 2) + pi * 3) % (pi * 2) - pi).abs() < gap);
        final note = Offset(_board.width / 2, _board.height * .66);
        if (hit) {
          _lives--;
          _shake = 1;
          _floats.add(WemeFloat('CRUNCHED! −1 ♥', note, Colors.white));
          if (_lives <= 0) return _finish();
        } else {
          _stuck.add(a);
          _packed++;
          _total++;
          _floats.add(WemeFloat('+1', note, Colors.white));
          if (_packed >= _need) {
            _level++;
            _floats.add(WemeFloat('LEVEL $_level!', note - const Offset(0, 40), WemeColors.yellow));
            _newLevel();
          }
        }
      }
    }
    for (final f in _floats) {
      f.age += dt;
    }
    _floats.removeWhere((f) => f.age > .9);
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Pack the Crunch!',
      eyebrow: 'WEME · AIM',
      howTo:
          'The packet spins. Tap to launch a chip into it; it sticks. Hit a chip that\'s already there and you lose a life. Pack every chip to clear a level: each one spins faster, and later ones change direction. 3 lives.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'LEVEL $_level · ${'♥' * _lives} · ${arcadeAura(id, _total)}',
      message: _phase == ArcadePhase.playing ? '${_need - _packed} chips to pack' : 'Pack every chip',
      score: arcadeAura(id, _total),
      resultLine: '$_total chips packed · reached level $_level',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          _board = box.biggest;
          return GestureDetector(
            key: const Key('weme-pack-board'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _launch(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: RepaintBoundary(child: CustomPaint(size: box.biggest, painter: _PackPainter(this))),
            ),
          );
        },
      ),
    );
  }
}

class _PackPainter extends CustomPainter {
  final _PackTheCrunchGameState s;
  _PackPainter(this.s) : super(repaint: s.frame);

  @override
  void paint(Canvas canvas, Size size) {
    paintSunburst(canvas, size, WemeColors.green, s.clock);
    final r = min(size.width * .2, 74.0);
    final centre = Offset(size.width / 2 + sin(s.clock * 60) * s._shake * 6, size.height * .3);
    final launchY = size.height - 70;
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(s._rot);
    for (final a in s._stuck) {
      canvas.save();
      canvas.rotate(a);
      paintWemeChip(canvas, Offset(0, r + 18), 18, flavour: WemeFlavour.cream);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, r, Paint()..color = Colors.white);
    canvas.drawCircle(Offset.zero, r - 5, Paint()..color = WemeFlavour.cream.colour);
    paintCentredText(canvas, 'WE\nME', Offset.zero,
        TextStyle(color: Colors.white, fontSize: r * .42, height: .9, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: r * .09));
    canvas.restore();
    // The chip in flight, or the next one waiting to launch.
    final top = centre.dy + r + 18;
    final y = s._flying == null ? launchY : top + (launchY - top) * s._flying!;
    paintWemeChip(canvas, Offset(size.width / 2, y), 18, flavour: WemeFlavour.cream);
    final left = s._need - s._packed;
    for (var i = 0; i < left; i++) {
      paintWemeChip(canvas, Offset(size.width / 2 - (left - 1) * 7 + i * 14, size.height - 24), 6);
    }
    paintFloats(canvas, s._floats);
  }

  @override
  bool shouldRepaint(_PackPainter old) => true;
}
