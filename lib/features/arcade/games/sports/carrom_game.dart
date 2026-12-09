import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Carrom: 10 strikes. Slide the striker along the baseline, drag back from it and let go to
/// flick. A coin in a corner pocket is 1, the red queen 3; pocketing the striker costs 1.
class CarromGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const CarromGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<CarromGame> createState() => _CarromGameState();
}

/// Points for what fell into the pockets on one strike.
int carromPoints({required int coins, required bool queen, required bool striker}) => coins + (queen ? 3 : 0) - (striker ? 1 : 0);

class _CarromGameState extends State<CarromGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'carrom';
  static const strikes = 10, maxPull = 150.0;
  static const board = Rect.fromLTRB(25, 40, 365, 380);
  static const baseline = 330.0;
  static const _white = Color(0xFFF5ECD7), _black = Color(0xFF1F1F1F), _queen = Color(0xFFE11D48);
  static const _kQueen = 1, _kStriker = 2;

  ArcadePhase _phase = ArcadePhase.intro;
  final List<Body> _coins = [];
  late Body _striker;
  int _shots = 0, _points = 0, _pocketed = 0;
  bool _sliding = false, _live = false;
  Offset? _pull;
  double? _endIn;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  static List<Offset> get pockets => [
    Offset(board.left + 14, board.top + 14),
    Offset(board.right - 14, board.top + 14),
    Offset(board.left + 14, board.bottom - 14),
    Offset(board.right - 14, board.bottom - 14),
  ];

  List<Body> get _all => [_striker, ..._coins];

  void _rack() {
    _coins.clear();
    final c = board.center;
    _coins.add(Body(c.dx, c.dy, 10, colour: _queen, kind: _kQueen));
    for (var i = 0; i < 6; i++) {
      final a = i * pi / 3;
      _coins.add(Body(c.dx + cos(a) * 21, c.dy + sin(a) * 21, 10, colour: i.isOdd ? _black : _white));
    }
    for (var i = 0; i < 6; i++) {
      final a = i * pi / 3 + pi / 6;
      _coins.add(Body(c.dx + cos(a) * 37, c.dy + sin(a) * 37, 10, colour: i.isOdd ? _white : _black));
    }
  }

  void _newStriker() {
    _striker = Body(board.center.dx, baseline, 14, m: 2.2, colour: const Color(0xFF7FF3FF), kind: _kStriker);
    _pull = null;
  }

  @override
  void initState() {
    super.initState();
    _rack();
    _newStriker();
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _shots = _points = _pocketed = 0;
      _live = false;
      _endIn = null;
      _floats.clear();
      _rack();
      _newStriker();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  bool get _ready => _phase == ArcadePhase.playing && !_live && _shots < strikes;

  void _down(Offset raw) {
    if (!_ready) return;
    final p = _vb.toV(raw);
    if ((p - _striker.at).distance < 34) {
      _pull = p;
    } else if ((p.dy - baseline).abs() < 60) {
      _sliding = true;
      _striker.x = p.dx.clamp(board.left + 60, board.right - 60);
    }
  }

  void _move(Offset raw) {
    final p = _vb.toV(raw);
    if (_pull != null) {
      _pull = p;
    } else if (_sliding) {
      _striker.x = p.dx.clamp(board.left + 60, board.right - 60);
    }
  }

  void _up(Offset raw) {
    _sliding = false;
    final pull = _pull;
    if (pull == null || !_ready) return;
    _pull = null;
    final d = _striker.at - pull;
    final length = min(maxPull, d.distance);
    if (length < 12) return;
    final dir = d / d.distance;
    _striker.vx = dir.dx * length * 7;
    _striker.vy = dir.dy * length * 7;
    _shots++;
    _live = true;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing) return;
    if (_endIn != null) {
      _endIn = _endIn! - dt;
      ageFloats(_floats, dt);
      if (_endIn! <= 0) return _finish();
      setState(() {});
      return;
    }
    for (var k = 0; k < 3; k++) {
      stepBodies(_all, dt / 3, 1.6, bounds: board);
      for (final b in _all) {
        if (b.gone) continue;
        for (final pk in pockets) {
          if ((b.at - pk).distance >= 17) continue;
          b.gone = true;
          b.vx = b.vy = 0;
          final note = Offset(pk.dx < VBoard.width / 2 ? 90 : 300, pk.dy < 200 ? 90 : 330);
          if (b.kind == _kStriker) {
            _points = max(0, _points + carromPoints(coins: 0, queen: false, striker: true));
            _floats.add(WemeFloat('STRIKER! −1', const Offset(VBoard.width / 2, 210), const Color(0xFFFF6577)));
          } else {
            final queen = b.kind == _kQueen;
            _points += carromPoints(coins: queen ? 0 : 1, queen: queen, striker: false);
            _pocketed++;
            _floats.add(WemeFloat(queen ? 'QUEEN! +3' : '+1', note, queen ? _queen : const Color(0xFFF59E0B)));
          }
        }
      }
    }
    if (_live && !anyMoving(_all)) {
      _live = false;
      if (_shots >= strikes || _coins.every((c) => c.gone)) {
        _endIn = .6;
      } else {
        _newStriker();
      }
    }
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Carrom',
      eyebrow: 'FLICK',
      howTo:
          '10 strikes. Slide the striker along your baseline, then drag back from it and let go to flick. Pocket coins in the corners: 1 a coin, 3 for the red queen. Pocket the striker and you lose 1.',
      accent: const Color(0xFFC98B4A),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'SHOT ${min(strikes, _shots + 1)}/$strikes · $score',
      message: _phase == ArcadePhase.playing ? '$_points points · queen is 3' : 'Pocket the queen',
      score: score,
      resultLine: '$_pocketed coins pocketed in $_shots strikes',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('carrom-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _CarromPainter(this),
      ),
    );
  }
}

class _CarromPainter extends VBoardPainter {
  final _CarromGameState s;
  _CarromPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const b = _CarromGameState.board;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF1A0E05));
    canvas.drawRRect(RRect.fromRectAndRadius(b.inflate(16), const Radius.circular(20)), Paint()..color = const Color(0xFF5A3416));
    canvas.drawRRect(RRect.fromRectAndRadius(b, const Radius.circular(6)), Paint()..color = const Color(0xFFF1D39A));
    final line = Paint()
      ..color = const Color(0x805A3416)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(b.center, 50, line);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(b.left + 50, _CarromGameState.baseline - 14, b.right - 50, _CarromGameState.baseline + 14), const Radius.circular(14)), line);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(b.left + 50, b.top + 36, b.right - 50, b.top + 64), const Radius.circular(14)), line);
    for (final pk in _CarromGameState.pockets) {
      canvas.drawCircle(pk, 16, Paint()..color = const Color(0xFF120A04));
    }
    for (final c in s._coins) {
      if (c.gone) continue;
      canvas.drawCircle(c.at, c.r, Paint()..color = c.colour);
      canvas.drawCircle(c.at, c.r - 4, Paint()..color = Colors.black26..style = PaintingStyle.stroke..strokeWidth = 1);
    }
    final st = s._striker;
    if (!st.gone) {
      canvas.drawCircle(st.at, st.r, Paint()..color = st.colour);
      canvas.drawCircle(st.at, st.r - 5, Paint()..color = const Color(0xFF065E6B)..style = PaintingStyle.stroke..strokeWidth = 3);
    }
    final pull = s._pull;
    if (pull != null) {
      final d = st.at - pull;
      if (d.distance > 0) {
        final length = min(_CarromGameState.maxPull, d.distance);
        final dir = d / d.distance;
        final aim = Paint()
          ..color = const Color(0xE6F107A3)
          ..strokeWidth = 3;
        for (var t = 0.0; t < length * 1.6; t += 12) {
          canvas.drawLine(st.at + dir * t, st.at + dir * min(t + 6, length * 1.6), aim);
        }
        sportsLabel(canvas, '${(length / _CarromGameState.maxPull * 100).round()}%', st.at + const Offset(0, 34), Colors.white, size: 12);
      }
    }
    if (s._phase == ArcadePhase.playing && !s._live) {
      sportsLabel(canvas, 'slide on the baseline · drag back from the striker', Offset(w / 2, 430), Colors.white70, size: 12);
    }
    sportsText(canvas, '${s._points}', Offset(w / 2, h - 80), 40, const Color(0xFFF59E0B));
    sportsLabel(canvas, 'POINTS', Offset(w / 2, h - 50), const Color(0xFF9CA8C7), size: 12);
    paintFloats(canvas, s._floats);
  }
}
