import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Gully Cricket Catch: the batter keeps skying it down the lane. Drag your fielder under the
/// ball's shadow before it lands. A catch is 10, plus 2 for every catch in a row before it;
/// three drops and the innings is over.
class GullyCatchGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const GullyCatchGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<GullyCatchGame> createState() => _GullyCatchGameState();
}

/// Points for a catch after [streak] catches in a row (the streak bonus stops growing at 10).
int gullyCatchPoints(int streak) => 10 + 2 * min(streak, 10);

class _Ball {
  final Offset from, to;
  final double flight;
  double t = 0;
  _Ball(this.from, this.to, this.flight);

  double get progress => min(1.0, t / flight);
  Offset get ground => Offset.lerp(from, to, progress)!;
  double get height => sin(progress * pi) * 160;
}

class _GullyCatchGameState extends State<GullyCatchGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'gully-catch', drops = 3, reach = 30.0, lane = Rect.fromLTRB(40, 0, 350, 0);

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _points = 0, _caught = 0, _dropped = 0, _streak = 0, _best = 0;
  Offset _me = const Offset(195, 520);
  Offset? _finger;
  _Ball? _ball;
  double _nextBall = 1, _swing = 0;
  double? _endIn;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  Offset get _bat => const Offset(195, 96);

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _points = _caught = _dropped = _streak = _best = 0;
      _ball = null;
      _nextBall = 1;
      _endIn = null;
      _floats.clear();
      if (_vb.ready) _me = Offset(195, _vb.height - 140);
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _hit() {
    _swing = .25;
    final to = Offset(lane.left + 20 + _rng.nextDouble() * (lane.width - 40), 220 + _rng.nextDouble() * (_vb.height - 300));
    // Each catch makes the next skier come down a bit sooner.
    final flight = max(1.05, 2.0 - _caught * .05) + _rng.nextDouble() * .35;
    _ball = _Ball(_bat, to, flight);
  }

  void _down(Offset raw) {
    if (_phase == ArcadePhase.playing) _finger = _vb.toV(raw);
  }

  void _move(Offset raw) {
    if (_finger != null) _finger = _vb.toV(raw);
  }

  void _up(Offset raw) => _finger = null;

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    _swing = max(0, _swing - dt);
    if (_endIn != null) {
      _endIn = _endIn! - dt;
      if (_endIn! <= 0) return _finish();
      setState(() {});
      return;
    }
    final f = _finger;
    if (f != null) {
      final target = Offset(f.dx.clamp(lane.left, lane.right), f.dy.clamp(180.0, _vb.height - 40));
      final d = target - _me, step = 340 * dt;
      _me = d.distance <= step ? target : _me + d / d.distance * step;
    }
    final b = _ball;
    if (b == null) {
      _nextBall -= dt;
      if (_nextBall <= 0) _hit();
    } else {
      b.t += dt;
      if (b.progress >= 1) {
        _ball = null;
        _nextBall = .7;
        if ((b.to - _me).distance <= reach) {
          final add = gullyCatchPoints(_streak);
          _points += add;
          _caught++;
          _streak++;
          _best = max(_best, _streak);
          _floats.add(WemeFloat(_streak >= 3 ? 'SAFE HANDS! +$add' : 'CAUGHT! +$add', b.to - const Offset(0, 40), const Color(0xFF36DCA2)));
        } else {
          _dropped++;
          _streak = 0;
          _floats.add(WemeFloat(_dropped >= drops ? 'INNINGS OVER' : 'DROPPED!', b.to - const Offset(0, 40), const Color(0xFFFF6577)));
          if (_dropped >= drops) _endIn = 1;
        }
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Gully Catch',
      eyebrow: 'CATCH',
      howTo:
          'The batter keeps skying it down the gully. Drag your fielder onto the ball\'s shadow before it lands. A catch is 10, plus 2 for every catch in a row; three drops and the innings is over.',
      accent: const Color(0xFF14B8A6),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${'♥' * (drops - _dropped)}${'·' * _dropped}  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_caught caught · streak $_streak' : 'Safe hands only',
      score: score,
      resultLine: '$_caught catches · best streak $_best',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('gully-board'),
        onSize: (s) {
          // If the board changes height (the result panel opens), keep the player at the same
          // place on it, and on their own side.
          final was = _vb.ready ? _vb.height : null;
          _vb = VBoard(s);
          _me = was == null ? Offset(195, _vb.height - 140) : Offset(_me.dx, (_me.dy * _vb.height / was).clamp(180.0, _vb.height - 40));
        },
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _GullyPainter(this),
      ),
    );
  }
}

class _GullyPainter extends VBoardPainter {
  final _GullyCatchGameState s;
  _GullyPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const l = _GullyCatchGameState.lane;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF3F3F46));
    // Houses down both sides of the lane.
    const walls = [Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFF60A5FA), Color(0xFFA3E635), Color(0xFFFB923C)];
    for (var i = 0; i * 120.0 < h; i++) {
      final y = i * 120.0;
      canvas.drawRect(Rect.fromLTWH(0, y, l.left - 6, 114), Paint()..color = walls[i % walls.length].withValues(alpha: .55));
      canvas.drawRect(
        Rect.fromLTWH(l.right + 6, y + 40, w - l.right - 6, 114),
        Paint()..color = walls[(i + 2) % walls.length].withValues(alpha: .55),
      );
      canvas.drawRect(Rect.fromLTWH(8, y + 30, 18, 18), Paint()..color = const Color(0xFF1E293B));
      canvas.drawRect(Rect.fromLTWH(w - 26, y + 70, 18, 18), Paint()..color = const Color(0xFF1E293B));
    }
    canvas.drawRect(Rect.fromLTRB(l.left, 0, l.right, h), Paint()..color = const Color(0xFF78716C));
    canvas.drawRect(Rect.fromLTWH(w / 2 - 30, 70, 60, 120), Paint()..color = const Color(0xFFA8A29E));
    // Stumps (a crate) and the batter.
    canvas.drawRect(Rect.fromLTWH(w / 2 - 14, 56, 28, 14), Paint()..color = const Color(0xFF92400E));
    final bat = s._bat;
    canvas.drawCircle(bat, 12, Paint()..color = const Color(0xFF7C3AED));
    canvas.drawCircle(bat - const Offset(0, 2), 6, Paint()..color = const Color(0xFFC68642));
    final swing = s._swing > 0 ? -1.4 + (.25 - s._swing) * 10 : .6;
    limb(canvas, bat + const Offset(8, 4), bat + Offset(8 + cos(swing) * 30, 4 + sin(swing) * 30), const Color(0xFFFDE68A), 6);
    final b = s._ball;
    if (b != null) {
      final shadow = 8 + b.progress * 12;
      canvas.drawCircle(b.to, _GullyCatchGameState.reach, Paint()..color = Colors.white.withValues(alpha: .08 + b.progress * .12));
      canvas.drawOval(Rect.fromCenter(center: b.ground, width: shadow, height: shadow * .5), Paint()..color = Colors.black38);
    }
    canvas.drawCircle(s._me + const Offset(0, 3), 17, Paint()..color = Colors.black26);
    canvas.drawCircle(s._me, 16, Paint()..color = const Color(0xFF14B8A6));
    canvas.drawCircle(s._me, 7, Paint()..color = const Color(0xFFC68642));
    limb(canvas, s._me + const Offset(-10, -10), s._me + const Offset(-18, -22), const Color(0xFFC68642), 4);
    limb(canvas, s._me + const Offset(10, -10), s._me + const Offset(18, -22), const Color(0xFFC68642), 4);
    if (b != null) {
      final at = b.ground - Offset(0, b.height);
      canvas.drawCircle(at, 6 + b.height / 60, Paint()..color = const Color(0xFFEF4444));
    }
    if (s._phase == ArcadePhase.playing && s._caught == 0 && s._dropped == 0) {
      sportsLabel(canvas, 'drag onto the shadow · catch it', Offset(w / 2, h - 40), Colors.white);
    }
    paintFloats(canvas, s._floats);
  }
}
