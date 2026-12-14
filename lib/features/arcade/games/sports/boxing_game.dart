import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Boxing: one minute against a sparring partner. When a glove glows he's about to throw it:
/// swipe the other way to slip the punch, and he's left open. Tap to punch: 3 a hit while he's
/// open, 1 a jab while he winds up, nothing into his guard. Take three punches and it's a KO.
class BoxingGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const BoxingGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<BoxingGame> createState() => _BoxingGameState();
}

enum BoxerState { guard, windUp, punch, open }

/// Points for a punch that lands while the other boxer is in [state].
int boxingPoints(BoxerState state) => switch (state) {
  BoxerState.open => 3,
  BoxerState.windUp => 1,
  _ => 0,
};

/// Whether a dodge to [dodge] (−1 left, 1 right, 0 none) slips a punch thrown at [side].
bool boxingSlips(int dodge, int side) => dodge != 0 && dodge != side;

/// Whether a slip wears off while the other boxer is in [state]. A slip made during his wind-up
/// holds until his punch lands, however early you saw the glow: it used to wear off after
/// 0.45 s, so a quick reaction to a 0.7 s wind-up was still hit (phone test, 10 Dec 2026).
bool boxingSlipFades(BoxerState state) => state != BoxerState.windUp;

class _BoxingGameState extends State<BoxingGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'boxing', roundFor = 60.0, health = 3;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  BoxerState _state = BoxerState.guard;
  int _points = 0, _hits = 0, _taken = 0, _side = 1, _dodge = 0, _slips = 0;
  double _clock = 0, _stateFor = 1.2, _dodgeFor = 0, _hitFlash = 0, _flinch = 0, _myPunch = 0, _lastPunch = 0;
  bool _myLeft = false;
  double? _endIn;
  Offset? _swipeFrom;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _points = _hits = _taken = _slips = 0;
      _clock = 0;
      _endIn = null;
      _floats.clear();
      _guard();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _guard() {
    _state = BoxerState.guard;
    // He throws more often as the minute goes on.
    _stateFor = max(.45, 1.3 - _clock / 80) + _rng.nextDouble() * .6;
  }

  void _down(Offset raw) => _swipeFrom = _vb.toV(raw);

  void _up(Offset raw) {
    final from = _swipeFrom;
    _swipeFrom = null;
    if (from == null || _phase != ArcadePhase.playing || _endIn != null) return;
    final d = _vb.toV(raw) - from;
    if (d.dx.abs() > 40 && d.dx.abs() > d.dy.abs()) {
      _dodge = d.dx.sign.toInt();
      _dodgeFor = .45;
      return;
    }
    if (_clock - _lastPunch < .14) return;
    _lastPunch = _clock;
    _myPunch = .16;
    _myLeft = !_myLeft;
    final add = boxingPoints(_state);
    final at = Offset(VBoard.width / 2 + (_myLeft ? -30 : 30), _vb.height * .3);
    if (add == 0) {
      _floats.add(WemeFloat('BLOCKED', at, Colors.white54));
      return;
    }
    _points += add;
    _hits++;
    _flinch = .18;
    _floats.add(WemeFloat(add == 3 ? 'POW! +3' : 'JAB +1', at, add == 3 ? const Color(0xFFF59E0B) : Colors.white));
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    _hitFlash = max(0, _hitFlash - dt);
    _flinch = max(0, _flinch - dt);
    _myPunch = max(0, _myPunch - dt);
    if (_endIn != null) {
      _endIn = _endIn! - dt;
      if (_endIn! <= 0) return _finish();
      setState(() {});
      return;
    }
    _clock += dt;
    if (_clock >= roundFor) {
      _endIn = .6;
      _floats.add(WemeFloat('DING DING', Offset(VBoard.width / 2, _vb.height * .2), const Color(0xFFF59E0B)));
    }
    if (_dodgeFor > 0 && boxingSlipFades(_state)) {
      _dodgeFor -= dt;
      if (_dodgeFor <= 0) _dodge = 0;
    }
    _stateFor -= dt;
    if (_stateFor <= 0) {
      switch (_state) {
        case BoxerState.guard:
          _state = BoxerState.windUp;
          _side = _rng.nextBool() ? 1 : -1;
          // Only a slip made after the glove glows counts: guessing early doesn't pay.
          _dodge = 0;
          _dodgeFor = 0;
          _stateFor = max(.42, .7 - _clock / 300);
        case BoxerState.windUp:
          _state = BoxerState.punch;
          _stateFor = .16;
          if (boxingSlips(_dodge, _side)) {
            _slips++;
            _floats.add(WemeFloat('SLIPPED!', Offset(VBoard.width / 2, _vb.height * .55), const Color(0xFF36DCA2)));
          } else {
            _taken++;
            _hitFlash = .3;
            _floats.add(WemeFloat(_taken >= health ? 'K.O.' : 'OOF', Offset(VBoard.width / 2, _vb.height * .55), const Color(0xFFFF6577)));
            if (_taken >= health) _endIn = 1;
          }
        case BoxerState.punch:
          if (_hitFlash > 0) {
            _guard();
          } else {
            _state = BoxerState.open;
            _stateFor = 1.0;
          }
        case BoxerState.open:
          _guard();
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Boxing',
      eyebrow: 'SLIP & HIT',
      howTo:
          'One minute in the ring. When a glove glows he\'s about to throw it: swipe the other way to slip it, and he\'s wide open. Tap to punch: 3 while he\'s open, 1 while he winds up, nothing into his guard. Three punches taken is a K.O.',
      accent: const Color(0xFFEF4444),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(roundFor - _clock)}  ·  ${'♥' * (health - _taken)}  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_hits hits · swipe to slip, tap to punch' : 'Float like a butterfly',
      score: score,
      resultLine: '$_hits punches landed · $_slips slipped${_taken >= health ? ' · K.O.' : ''}',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('boxing-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onUp: _up,
        painter: _BoxingPainter(this),
      ),
    );
  }
}

class _BoxingPainter extends VBoardPainter {
  final _BoxingGameState s;
  _BoxingPainter(this.s);

  static const _red = Color(0xFFDC2626), _blue = Color(0xFF2563EB), _skin = Color(0xFFC68642);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF140A0A));
    for (var i = 0; i < 3; i++) {
      final y = h * .15 + i * 26;
      canvas.drawLine(
        Offset(0, y),
        Offset(w, y + 10),
        Paint()
          ..color = [_red, Colors.white, _blue][i]
          ..strokeWidth = 4,
      );
    }
    canvas.drawRect(Rect.fromLTWH(0, h * .62, w, h * .38), Paint()..color = const Color(0xFF1E3A5F));
    final st = s._state;
    final shift = (st == BoxerState.windUp ? s._side * 10.0 : 0) + (s._flinch > 0 ? sin(s._flinch * 60) * 6 : 0);
    final c = Offset(w / 2 + shift, h * .4);
    // Body and head.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: c + const Offset(0, 90), width: 130, height: 150), const Radius.circular(50)),
      Paint()..color = _skin,
    );
    canvas.drawRect(Rect.fromCenter(center: c + const Offset(0, 160), width: 130, height: 40), Paint()..color = _blue);
    canvas.drawCircle(c, 46, Paint()..color = _skin);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: c - const Offset(0, 22), width: 96, height: 40), const Radius.circular(20)),
      Paint()..color = _red,
    );
    final eyes = st == BoxerState.open ? 'x  x' : '•  •';
    sportsText(canvas, eyes, c + const Offset(0, 4), 18, Colors.black87);
    // Gloves.
    for (final side in const [-1, 1]) {
      Offset glove;
      var glow = false;
      if (st == BoxerState.open) {
        glove = c + Offset(side * 70.0, 120);
      } else if (st == BoxerState.windUp && side == s._side) {
        glove = c + Offset(side * 88.0, 30);
        glow = true;
      } else if (st == BoxerState.punch && side == s._side) {
        glove = Offset(w / 2 + side * 60.0, h * .72);
      } else {
        glove = c + Offset(side * 34.0, 46);
      }
      if (glow) canvas.drawCircle(glove, 46, Paint()..color = const Color(0x66F59E0B));
      canvas.drawCircle(glove, st == BoxerState.punch && side == s._side ? 48 : 32, Paint()..color = _red);
      canvas.drawCircle(glove - const Offset(8, 8), 9, Paint()..color = Colors.white24);
    }
    // Your gloves, at the bottom.
    for (final side in const [-1, 1]) {
      final punching = s._myPunch > 0 && (side == -1) == s._myLeft;
      final base = Offset(w / 2 + side * 80.0 + s._dodge * 50, h - 90);
      final at = punching ? Offset(w / 2 + side * 26.0, h * .36) : base;
      canvas.drawCircle(at, punching ? 30 : 40, Paint()..color = _blue);
      canvas.drawCircle(at - const Offset(10, 10), 10, Paint()..color = Colors.white24);
    }
    if (s._hitFlash > 0) canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Color.fromRGBO(255, 40, 40, s._hitFlash));
    if (s._phase == ArcadePhase.playing && st == BoxerState.windUp) {
      sportsLabel(canvas, s._side > 0 ? '← SWIPE LEFT' : 'SWIPE RIGHT →', Offset(w / 2, h * .62 + 30), const Color(0xFFF59E0B), size: 16);
    } else if (s._phase == ArcadePhase.playing && st == BoxerState.open) {
      sportsLabel(canvas, 'HE\'S OPEN · TAP TAP TAP', Offset(w / 2, h * .62 + 30), const Color(0xFF36DCA2), size: 16);
    }
    paintFloats(canvas, s._floats);
  }
}
