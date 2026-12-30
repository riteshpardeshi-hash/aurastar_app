import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'weme_common.dart';

/// WeMe Flavour Catch: a flavour is called; slide the packet to catch chips of that flavour and
/// dodge the other flavours and burnt chips. The call changes every few seconds. 45 seconds.
/// +5 for the called flavour, −6 for anything else, so sweeping everything earns nothing.
class FlavourCatchGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const FlavourCatchGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<FlavourCatchGame> createState() => _FlavourCatchGameState();
}

class _Falling {
  double x, y;
  final double v, vr;
  double rot;
  final WemeFlavour? flavour; // null = burnt
  _Falling(this.x, this.y, this.v, this.rot, this.vr, this.flavour);
}

class _FlavourCatchGameState extends State<FlavourCatchGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'weme-flavour-catch';
  static const _length = 45.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _left = _length, _callLeft = 7, _spawn = 0, _pulse = 0;
  double _px = .5; // packet centre, 0–1 of the board width
  int _points = 0, _good = 0, _bad = 0;
  WemeFlavour _call = WemeFlavour.nimbu;
  final List<_Falling> _items = [];
  final List<WemeFloat> _floats = [];
  Size _board = Size.zero;

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _left = _length;
      _callLeft = 7;
      _spawn = 0;
      _points = _good = _bad = 0;
      _px = .5;
      _call = WemeFlavour.values[_rng.nextInt(3)];
      _items.clear();
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || _board == Size.zero) return;
    final w = _board.width, h = _board.height;
    _left -= dt;
    if (_left <= 0) return _finish();
    _pulse = max(0, _pulse - dt * 2);
    _callLeft -= dt;
    if (_callLeft <= 0) {
      final others = WemeFlavour.values.where((f) => f != _call).toList();
      _call = others[_rng.nextInt(others.length)];
      _callLeft = 5 + _rng.nextDouble() * 3;
      _pulse = 1;
      _floats.add(WemeFloat('NOW: ${_call.label}!', Offset(w / 2, h * .4), _call.colour));
    }
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = .55 - (_length - _left) * .006;
      final r = _rng.nextDouble();
      final others = WemeFlavour.values.where((f) => f != _call).toList();
      final flavour = r < .12 ? null : (r < .55 ? _call : others[_rng.nextInt(2)]);
      _items.add(_Falling(30 + _rng.nextDouble() * (w - 60), 90, 160 + _rng.nextDouble() * 70 + (_length - _left) * 4,
          _rng.nextDouble() * 6, _rng.nextDouble() * 4 - 2, flavour));
    }
    final catchY = h - 110;
    for (final it in _items) {
      it.y += it.v * dt;
      it.rot += it.vr * dt;
    }
    _items.removeWhere((it) {
      if (it.y > catchY - 40 && it.y < catchY + 20 && (it.x - _px * w).abs() < 54) {
        if (it.flavour == _call) {
          _points += 5;
          _good++;
          _floats.add(WemeFloat('+5', Offset(it.x, it.y), AfterHours.good));
        } else {
          _points = max(0, _points - 6);
          _bad++;
          _floats.add(WemeFloat(it.flavour == null ? 'BURNT −6' : 'WRONG −6', Offset(it.x, it.y), AfterHours.bad));
        }
        return true;
      }
      return it.y > h + 30;
    });
    for (final f in _floats) {
      f.age += dt;
    }
    _floats.removeWhere((f) => f.age > .9);
    refresh();
  }

  void _moveTo(double dx) {
    if (_phase != ArcadePhase.playing || _board.width == 0) return;
    _px = (dx / _board.width).clamp(.12, .88);
    frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Flavour Catch',
      eyebrow: 'WEME · REFLEX',
      howTo:
          'A flavour is called at the top. Drag to slide the packet and catch only that flavour. Other flavours and burnt chips cost points. The call changes every few seconds. 45 seconds.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(_left)}  ·  ${arcadeAura(id, _points)}',
      message: _phase == ArcadePhase.playing ? 'Catch only ${_call.label}' : 'Catch your flavour',
      score: arcadeAura(id, _points),
      resultLine: '$_good right flavours · $_bad wrong catches',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          _board = box.biggest;
          final w = box.maxWidth, h = box.maxHeight;
          return GestureDetector(
            key: const Key('weme-catch-board'),
            behavior: HitTestBehavior.opaque,
            onPanDown: (d) => _moveTo(d.localPosition.dx),
            onPanUpdate: (d) => _moveTo(d.localPosition.dx),
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                // The packet moves with the board, every frame.
                child: ValueListenableBuilder<int>(
                  valueListenable: frame,
                  builder: (_, _, _) => Stack(
                  children: [
                    Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _CatchPainter(this)))),
                    if (_phase == ArcadePhase.playing)
                      Positioned(
                        left: _px * w - 40,
                        top: h - 110 - 52,
                        width: 80,
                        height: 104,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 6))],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(_call.packAsset, fit: BoxFit.cover),
                          ),
                        ),
                      ),
                    Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _FloatPainter(_floats)))),
                  ],
                ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CatchPainter extends CustomPainter {
  final _FlavourCatchGameState s;
  _CatchPainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    paintSunburst(canvas, size, WemeColors.yellow, s.clock);
    if (s._phase == ArcadePhase.playing) {
      final c = Offset(size.width / 2, 46);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1 + s._pulse * .15);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 220, height: 56), const Radius.circular(18)),
        Paint()..color = s._call.colour,
      );
      paintCentredText(canvas, 'CATCH ONLY', const Offset(0, -12),
          const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4, fontFamily: 'SpaceGrotesk'));
      paintCentredText(canvas, '${s._call.emoji} ${s._call.label}', const Offset(0, 10),
          const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4.6));
      canvas.restore();
    }
    for (final it in s._items) {
      final at = Offset(it.x, it.y);
      if (it.flavour == null) {
        paintBurntChip(canvas, at, 24, it.rot);
      } else {
        canvas.drawCircle(at, 31, Paint()..color = it.flavour!.colour);
        paintWemeChip(canvas, at, 26, flavour: it.flavour, rot: it.rot);
        paintCentredText(canvas, it.flavour!.emoji, at, const TextStyle(fontSize: 18));
      }
    }
  }

  @override
  bool shouldRepaint(_CatchPainter old) => true;
}

/// The +5 / WRONG notes, drawn over the packet.
class _FloatPainter extends CustomPainter {
  final List<WemeFloat> floats;
  _FloatPainter(this.floats);

  @override
  void paint(Canvas canvas, Size size) => paintFloats(canvas, floats);

  @override
  bool shouldRepaint(_FloatPainter old) => true;
}
