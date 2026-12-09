import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Penalty Shootout: 10 kicks. Swipe up from the ball: the direction picks the spot, a longer
/// swipe shoots higher, too long flies over the bar. The keeper guesses a side and can't reach
/// the top corners, so the best kicks go high and wide, which is where the misses are too.
/// Points are goals.
class PenaltyShootoutGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const PenaltyShootoutGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<PenaltyShootoutGame> createState() => _PenaltyShootoutGameState();
}

/// Where a kick ends up, for a goal [goalLeft]–[goalLeft]+[goalWidth] wide whose bar is at
/// [goalTop] and line at [goalTop]+[goalHeight], with the keeper standing at [keeperX].
enum KickResult { goal, saved, wide, over }

KickResult penaltyResult({
  required Offset to,
  required double goalLeft,
  required double goalWidth,
  required double goalTop,
  required double goalHeight,
  required double keeperX,
}) {
  if (to.dx <= goalLeft + 8 || to.dx >= goalLeft + goalWidth - 8) return KickResult.wide;
  if (to.dy <= goalTop + 6) return KickResult.over;
  // The keeper covers 62 either side of where he dived, but not the top 34 of the goal.
  if ((to.dx - keeperX).abs() < 62 && to.dy > goalTop + 34) return KickResult.saved;
  return KickResult.goal;
}

class _PenaltyShootoutGameState extends State<PenaltyShootoutGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'penalty-shootout';
  static const kicks = 10, goalLeft = 45.0, goalWidth = 300.0, goalHeight = 120.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _taken = 0, _goals = 0, _dive = 0;
  double _kickT = 0, _keeperX = VBoard.width / 2, _keeperTo = VBoard.width / 2;
  double? _nextIn;
  Offset? _swipeFrom, _kickTo;
  final List<bool> _log = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _goalTop => _vb.height * .2;
  Offset get _spot => Offset(VBoard.width / 2, _vb.height - 150);

  void _reset() {
    _kickTo = null;
    _swipeFrom = null;
    _keeperX = _keeperTo = VBoard.width / 2;
    _dive = 0;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _taken = _goals = 0;
      _nextIn = null;
      _log.clear();
      _floats.clear();
      _reset();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _goals));
  }

  void _down(Offset p) {
    if (_phase == ArcadePhase.playing && _kickTo == null && _taken < kicks) _swipeFrom = _vb.toV(p);
  }

  void _up(Offset p) {
    final from = _swipeFrom;
    if (from == null || _kickTo != null) return;
    _swipeFrom = null;
    final d = _vb.toV(p) - from;
    if (d.dy > -40) return; // not a swipe up
    final length = -d.dy;
    _kickTo = Offset(VBoard.width / 2 + d.dx * 1.5, _goalTop + goalHeight - ((length - 60) * .55).clamp(0.0, 200.0));
    _kickT = 0;
    _dive = _rng.nextInt(3) - 1;
    _keeperTo = VBoard.width / 2 + _dive * 95;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        _nextIn = null;
        if (_taken >= kicks) return _finish();
        _reset();
      }
    } else if (_kickTo != null) {
      _kickT += dt / .55;
      _keeperX += (_keeperTo - _keeperX) * min(1, dt * 7);
      if (_kickT >= 1) {
        _taken++;
        final r = penaltyResult(
          to: _kickTo!,
          goalLeft: goalLeft,
          goalWidth: goalWidth,
          goalTop: _goalTop,
          goalHeight: goalHeight,
          keeperX: _keeperTo,
        );
        if (r == KickResult.goal) _goals++;
        _log.add(r == KickResult.goal);
        _floats.add(WemeFloat(
          switch (r) { KickResult.goal => 'GOAL! ⚽', KickResult.saved => 'SAVED!', KickResult.wide => 'WIDE!', KickResult.over => 'OVER THE BAR' },
          Offset(VBoard.width / 2, _goalTop + goalHeight + 80),
          r == KickResult.goal ? const Color(0xFF36DCA2) : const Color(0xFFFF6577),
        ));
        _nextIn = .9;
      }
    }
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _goals);
    return ArcadeGameShell(
      title: 'Penalty Shootout',
      eyebrow: 'SWIPE',
      howTo:
          '10 kicks. Swipe up from the ball towards the goal: the direction picks the spot, a longer swipe shoots higher. Too long flies over the bar. The keeper can\'t reach the top corners.',
      accent: const Color(0xFF48D7FF),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'KICK ${min(kicks, _taken + 1)}/$kicks  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_goals goal${_goals == 1 ? '' : 's'} · aim for the top corners' : 'Beat the keeper',
      score: score,
      resultLine: '$_goals goals from $_taken kicks',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('penalty-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onUp: _up,
        painter: _PenaltyPainter(this),
      ),
    );
  }
}

class _PenaltyPainter extends VBoardPainter {
  final _PenaltyShootoutGameState s;
  _PenaltyPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const gx = _PenaltyShootoutGameState.goalLeft, gw = _PenaltyShootoutGameState.goalWidth, gh = _PenaltyShootoutGameState.goalHeight;
    final gy = s._goalTop;
    final all = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFF0B1A3A), Color(0xFF1B3D7A), Color(0xFF2F8F3A), Color(0xFF1F6B2A)],
          stops: [0, (gy + gh * .6) / h, (gy + gh * .6) / h + .001, 1],
        ).createShader(all),
    );
    for (var i = 0; i < 12; i++) {
      canvas.drawRect(Rect.fromLTWH(0, gy + gh + i * 62, w, 31), Paint()..color = Colors.white.withValues(alpha: .05));
    }
    // Net and frame.
    canvas.drawRect(Rect.fromLTWH(gx, gy, gw, gh), Paint()..color = Colors.white.withValues(alpha: .12));
    final net = Paint()
      ..color = Colors.white.withValues(alpha: .25)
      ..strokeWidth = 1;
    for (var x = gx; x < gx + gw; x += 14) {
      canvas.drawLine(Offset(x, gy), Offset(x, gy + gh), net);
    }
    for (var y = gy; y < gy + gh; y += 14) {
      canvas.drawLine(Offset(gx, y), Offset(gx + gw, y), net);
    }
    final post = Paint()
      ..color = Colors.white
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..moveTo(gx, gy + gh)..lineTo(gx, gy)..lineTo(gx + gw, gy)..lineTo(gx + gw, gy + gh), post);
    canvas.drawLine(Offset(0, gy + gh + 2), Offset(w, gy + gh + 2), Paint()..color = Colors.white60..strokeWidth = 3);
    canvas.drawCircle(s._spot, 4, Paint()..color = Colors.white);

    // Keeper.
    final dv = s._kickTo == null ? 0.0 : min(1.0, s._kickT * 2.4);
    canvas.save();
    canvas.translate(s._keeperX, gy + gh - 10);
    canvas.rotate(s._dive * dv * 1.1);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-16, -62, 32, 44), const Radius.circular(10)), Paint()..color = const Color(0xFFF59E0B));
    canvas.drawRect(const Rect.fromLTWH(-14, -20, 28, 20), Paint()..color = const Color(0xFF111111));
    canvas.drawCircle(const Offset(0, -72), 10, Paint()..color = const Color(0xFFFFD8B0));
    limb(canvas, const Offset(-14, -56), const Offset(-38, -80), const Color(0xFFF59E0B), 8);
    limb(canvas, const Offset(14, -56), const Offset(38, -80), const Color(0xFFF59E0B), 8);
    canvas.drawCircle(const Offset(-40, -82), 7, Paint()..color = const Color(0xFF22C55E));
    canvas.drawCircle(const Offset(40, -82), 7, Paint()..color = const Color(0xFF22C55E));
    canvas.restore();

    // Ball.
    var at = s._spot;
    var k = 1.0;
    if (s._kickTo != null) {
      final p = min(1.0, s._kickT);
      at = Offset.lerp(s._spot, s._kickTo!, p)! - Offset(0, sin(p * pi) * 30);
      k = 1 - p * .55;
    }
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(k);
    canvas.drawCircle(Offset.zero, 16, Paint()..color = Colors.white);
    final patch = Paint()..color = const Color(0xFF111111);
    canvas.drawCircle(Offset.zero, 5, patch);
    for (var i = 0; i < 5; i++) {
      final a = i * 1.257 + (s._kickTo != null ? s._kickT * 12 : 0);
      canvas.drawCircle(Offset(cos(a) * 11, sin(a) * 11), 3.5, patch);
    }
    canvas.restore();

    // The ten kicks.
    for (var i = 0; i < _PenaltyShootoutGameState.kicks; i++) {
      final c = Offset(w / 2 - 108 + i * 24, h - 40);
      if (i < s._log.length) {
        canvas.drawCircle(c, 8, Paint()..color = s._log[i] ? const Color(0xFF22C55E) : const Color(0xFFEF4444));
      } else {
        canvas.drawCircle(c, 8, Paint()..color = Colors.white38..style = PaintingStyle.stroke..strokeWidth = 2);
      }
    }
    if (s._phase == ArcadePhase.playing && s._kickTo == null) {
      sportsLabel(canvas, 'swipe up towards the goal', Offset(w / 2, h - 80), Colors.white70);
    }
    paintFloats(canvas, s._floats);
  }
}
