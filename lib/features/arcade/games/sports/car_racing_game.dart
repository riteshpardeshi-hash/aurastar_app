import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import '../../widgets/arcade_demo.dart';
import 'sports_common.dart';

/// The lane (0 left, 1 middle, 2 right) a tap at board x lands in: each lane owns the road
/// up to halfway to its neighbour, and taps past the edges count as the outer lanes.
int carLaneAt(double x) {
  const lanes = CarRacingLanes.centres;
  if (x < (lanes[0] + lanes[1]) / 2) return 0;
  if (x < (lanes[1] + lanes[2]) / 2) return 1;
  return 2;
}

class CarRacingLanes {
  static const centres = [VBoard.width / 2 - 100, VBoard.width / 2, VBoard.width / 2 + 100];
}

/// Car Racing: three lanes. Tap a lane to drive into it, or swipe to move one lane. Dodge the
/// traffic and grab the ⚡ boosts (+20). It keeps getting faster; one crash ends the race.
/// Points: a metre each, 20 a boost.
class CarRacingGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const CarRacingGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<CarRacingGame> createState() => _CarRacingGameState();
}

class _Car {
  final int lane;
  double y;
  final double pace; // how much slower than you it drives, 0–1
  final Color colour;
  _Car(this.lane, this.y, this.pace, this.colour);
}

class _Boost {
  final int lane;
  double y;
  _Boost(this.lane, this.y);
}

class _CarRacingGameState extends State<CarRacingGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'car-racing';
  static const lanes = CarRacingLanes.centres;
  static const _colours = [Color(0xFFF59E0B), Color(0xFF22C55E), Color(0xFF06B6D4), Color(0xFFE11D48), Color(0xFFEEEEEE)];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _lane = 1, _boosts = 0;
  double _x = lanes[1], _dist = 0, _speed = 360, _spawn = .8, _crashFor = 0;
  bool _crashed = false;
  Offset? _swipeFrom;
  final List<_Car> _cars = [];
  final List<_Boost> _pickups = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  int get points => (_dist / 10).floor() + _boosts * 20;
  double get _carY => _vb.height - 150;

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _lane = 1;
      _x = lanes[1];
      _dist = _crashFor = 0;
      _speed = 360;
      _spawn = .8;
      _boosts = 0;
      _crashed = false;
      _cars.clear();
      _pickups.clear();
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, points));
  }

  void _down(Offset raw) => _swipeFrom = _vb.toV(raw);

  void _up(Offset raw) {
    if (_phase != ArcadePhase.playing || _crashed) return;
    final p = _vb.toV(raw), from = _swipeFrom ?? p;
    _swipeFrom = null;
    final dx = p.dx - from.dx;
    // A swipe moves one lane; a tap goes straight to the lane under the finger (client,
    // 18 Dec 2026: "the tap has to be anywhere on the lane, not only adjacent").
    _lane = dx.abs() > 30 ? (_lane + dx.sign.toInt()).clamp(0, 2) : carLaneAt(p.dx);
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    if (_crashed) {
      _crashFor += dt;
      if (_crashFor > 1) return _finish();
      setState(() {});
      return;
    }
    _speed = min(900, _speed + 12 * dt);
    _dist += _speed * dt;
    _x += (lanes[_lane] - _x) * min(1, dt * 14);
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = max(.38, .95 - _dist / 30000);
      // Never block all three lanes at once: a car only goes where the top of the road is clear.
      final free = [0, 1, 2].where((l) => !_cars.any((c) => c.lane == l && c.y < 120)).toList();
      if (free.isNotEmpty && _cars.where((c) => c.y < 0).length < 2) {
        _cars.add(_Car(free[_rng.nextInt(free.length)], -80, .35 + _rng.nextDouble() * .25, _colours[_rng.nextInt(_colours.length)]));
      }
      if (_rng.nextDouble() < .3) _pickups.add(_Boost(_rng.nextInt(3), -60));
    }
    final y = _carY;
    for (final c in _cars) {
      c.y += _speed * (1 - c.pace) * dt;
      if ((lanes[c.lane] - _x).abs() < 40 && (c.y - y).abs() < 70) {
        _crashed = true;
        _floats.add(WemeFloat('CRASH!', Offset(_x, y - 80), const Color(0xFFFF6577)));
      }
    }
    for (final b in _pickups) {
      b.y += _speed * dt;
    }
    _pickups.removeWhere((b) {
      if ((lanes[b.lane] - _x).abs() < 40 && (b.y - y).abs() < 50) {
        _boosts++;
        _floats.add(WemeFloat('+20 ⚡', Offset(lanes[b.lane], y - 60), const Color(0xFFF59E0B)));
        return true;
      }
      return b.y > _vb.height + 60;
    });
    _cars.removeWhere((c) => c.y > _vb.height + 100);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, points);
    return ArcadeGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.tap(Offset(.24, .62), 'Tap a lane to drive into it'),
        ArcadeDemoStep.tap(Offset(.76, .62), 'Any lane, one tap'),
        ArcadeDemoStep.swipe(Offset(.62, .7), Offset(.38, .7), 'Or swipe to move one lane'),
      ]),
      title: 'Car Racing',
      eyebrow: 'DODGE',
      howTo:
          'Tap a lane to drive into it, or swipe left and right. Dodge the traffic and grab the ⚡ boosts (+20). It keeps getting faster, and one crash ends the race.',
      accent: const Color(0xFFF107A3),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${(_dist / 10).floor()}M  ·  $score',
      message: _phase == ArcadePhase.playing ? '${(_speed / 4).round()} km/h · tap a lane' : 'Floor it',
      score: score,
      resultLine: '${(_dist / 10).floor()} m · $_boosts boost${_boosts == 1 ? '' : 's'}',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('car-racing-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onUp: _up,
        painter: _RacingPainter(this),
      ),
    );
  }
}

class _RacingPainter extends VBoardPainter {
  final _CarRacingGameState s;
  _RacingPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF14361D));
    canvas.drawRect(Rect.fromLTWH(w / 2 - 155, 0, 310, h), Paint()..color = const Color(0xFF2B2B33));
    final dash = Paint()..color = const Color(0xFFFFD23F);
    for (var y = -60 + s._dist % 60; y < h; y += 60) {
      canvas.drawRect(Rect.fromLTWH(w / 2 - 52, y, 6, 32), dash);
      canvas.drawRect(Rect.fromLTWH(w / 2 + 46, y, 6, 32), dash);
    }
    canvas.drawRect(Rect.fromLTWH(w / 2 - 155, 0, 6, h), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(w / 2 + 149, 0, 6, h), Paint()..color = Colors.white);
    final tree = Paint()..color = const Color(0xFF1F5C2C);
    for (var y = -80 + (s._dist * .9) % 80; y < h; y += 80) {
      canvas.drawCircle(Offset(22, y), 16, tree);
      canvas.drawCircle(Offset(w - 22, y + 40), 16, tree);
    }
    for (final b in s._pickups) {
      final at = Offset(_CarRacingGameState.lanes[b.lane], b.y);
      canvas.drawCircle(at, 16, Paint()..color = const Color(0xFFF59E0B));
      paintCentredText(canvas, '⚡', at, const TextStyle(fontSize: 16));
    }
    for (final c in s._cars) {
      _car(canvas, Offset(_CarRacingGameState.lanes[c.lane], c.y), c.colour, false);
    }
    final me = Offset(s._x, s._carY);
    canvas.save();
    if (s._crashed) {
      canvas.translate(me.dx, me.dy);
      canvas.rotate(s._crashFor * 6);
      canvas.translate(-me.dx, -me.dy);
    }
    _car(canvas, me, const Color(0xFFF107A3), true);
    canvas.restore();
    paintFloats(canvas, s._floats);
  }

  void _car(Canvas canvas, Offset at, Color colour, bool mine) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-24, -40, 52, 88), const Radius.circular(12)), Paint()..color = Colors.black26);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-26, -44, 52, 88), const Radius.circular(14)), Paint()..color = colour);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(-19, mine ? -24 : 4, 38, 20), const Radius.circular(6)),
      Paint()..color = const Color(0xBF0A0A1E),
    );
    final light = Paint()..color = mine ? const Color(0xFFFFF7D6) : const Color(0xFFEF4444);
    canvas.drawRect(Rect.fromLTWH(-20, mine ? -44 : 40, 10, 5), light);
    canvas.drawRect(Rect.fromLTWH(10, mine ? -44 : 40, 10, 5), light);
    canvas.restore();
  }
}
