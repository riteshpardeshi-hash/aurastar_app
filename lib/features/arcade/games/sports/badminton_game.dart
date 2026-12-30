import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Badminton: a rally against the computer. Drag to get under the shuttle and let go to swing.
/// A return is 1; letting it drop low before you swing is a SMASH (3), and a smash the other
/// side can't reach is a WINNER (+5). Three drops end the match.
class BadmintonGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const BadmintonGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<BadmintonGame> createState() => _BadmintonGameState();
}

/// Points for a swing that met the shuttle at [progress] of its flight (0 at the other racket,
/// 1 on the floor): late enough is a smash.
int badmintonPoints(double progress) => progress >= BadmintonShot.smashFrom ? 3 : 1;

class BadmintonShot {
  static const smashFrom = .86, reachFrom = .6;
  final Offset from, to;
  final double duration;
  final bool incoming, smash;
  double t = 0;
  BadmintonShot(this.from, this.to, this.duration, {required this.incoming, this.smash = false});

  double get progress => min(1.0, t / duration);
  Offset get ground => Offset.lerp(from, to, progress)!;
  double get height => sin(progress * pi) * (smash ? 60 : 150);
}

class _BadmintonGameState extends State<BadmintonGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'badminton', lives = 3, reach = 58.0, left = 40.0, right = 350.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _points = 0, _drops = 0, _rally = 0, _best = 0, _smashes = 0;
  Offset _me = const Offset(195, 600), _them = const Offset(195, 90);
  Offset? _finger;
  BadmintonShot? _shot;
  double? _serveIn, _endIn;
  double _swing = 0;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _net => _vb.height * .45;
  double get _floor => _vb.height - 50;

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _points = _drops = _rally = _best = _smashes = 0;
      _shot = null;
      _serveIn = .8;
      _endIn = null;
      _floats.clear();
      if (_vb.ready) _me = Offset(195, _vb.height - 120);
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  Offset _spotOnMySide() => Offset(left + 30 + _rng.nextDouble() * (right - left - 60), _net + 70 + _rng.nextDouble() * (_floor - _net - 110));

  void _send(Offset from) {
    final speed = max(.75, 1.35 - _rally * .04);
    _shot = BadmintonShot(from, _spotOnMySide(), speed, incoming: true);
  }

  void _down(Offset raw) {
    if (_phase == ArcadePhase.playing) _finger = _vb.toV(raw);
  }

  void _move(Offset raw) {
    if (_finger != null) _finger = _vb.toV(raw);
  }

  void _up(Offset raw) {
    if (_finger == null) return;
    _finger = null;
    _swing = .25;
    final s = _shot;
    if (s == null || !s.incoming) return;
    final p = s.progress;
    if (p < BadmintonShot.reachFrom || (s.ground - _me).distance > reach) {
      _floats.add(WemeFloat('WHIFF', _me - const Offset(0, 60), Colors.white54));
      return;
    }
    final add = badmintonPoints(p), smash = add == 3;
    _points += add;
    _rally++;
    _best = max(_best, _rally);
    if (smash) _smashes++;
    _floats.add(WemeFloat(smash ? 'SMASH! +3' : '+1', _me - const Offset(0, 70), smash ? AfterHours.gold : AfterHours.good));
    final target = Offset(left + 30 + _rng.nextDouble() * (right - left - 60), 70 + _rng.nextDouble() * (_net - 120));
    _shot = BadmintonShot(s.ground, target, smash ? .55 : max(.7, 1.2 - _rally * .03), incoming: false, smash: smash);
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    _swing = max(0, _swing - dt);
    if (_endIn != null) {
      _endIn = _endIn! - dt;
      if (_endIn! <= 0) return _finish();
      refresh();
      return;
    }
    final f = _finger;
    if (f != null) {
      final target = Offset(f.dx.clamp(left, right), f.dy.clamp(_net + 30, _floor));
      final d = target - _me;
      final step = 620 * dt;
      _me = d.distance <= step ? target : _me + d / d.distance * step;
    }
    if (_serveIn != null) {
      _serveIn = _serveIn! - dt;
      if (_serveIn! <= 0) {
        _serveIn = null;
        _rally = 0;
        _send(_them);
      }
    }
    final s = _shot;
    if (s != null) {
      s.t += dt;
      if (!s.incoming) _them += (Offset(s.to.dx, max(60, s.to.dy - 10)) - _them) * min(1, dt * 4);
      if (s.progress >= 1) {
        if (s.incoming) {
          _drops++;
          _shot = null;
          _floats.add(WemeFloat(_drops >= lives ? 'GAME OVER' : 'DROPPED', s.to - const Offset(0, 40), AfterHours.bad));
          if (_drops >= lives) {
            _endIn = .9;
          } else {
            _serveIn = 1.1;
          }
        } else if (s.smash && _rng.nextDouble() < .5) {
          _points += 5;
          _shot = null;
          _serveIn = 1.1;
          _floats.add(WemeFloat('WINNER! +5', Offset(s.to.dx, s.to.dy + 40), AfterHours.gold));
        } else {
          _send(s.to);
        }
      }
    }
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Badminton',
      eyebrow: 'RALLY',
      howTo:
          'Drag to get under the shuttle, let go to swing. Return it for 1; wait till it drops low and it\'s a SMASH (3), and a smash they can\'t reach is a WINNER (+5). Three drops and you\'re out.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${'♥' * (lives - _drops)}${'·' * _drops}  ·  $score',
      message: _phase == ArcadePhase.playing ? 'rally $_rally · drag, let go to swing' : 'Smash it',
      score: score,
      resultLine: '$_points points · best rally $_best · $_smashes smash${_smashes == 1 ? '' : 'es'}',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('badminton-board'),
        onSize: (s) {
          // If the board changes height (the result panel opens), keep the player at the same
          // place on it, and on their own side.
          final was = _vb.ready ? _vb.height : null;
          _vb = VBoard(s);
          _me = was == null ? Offset(195, _vb.height - 120) : Offset(_me.dx, (_me.dy * _vb.height / was).clamp(_net + 30, _floor));
        },
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _BadmintonPainter(this),
      ),
    );
  }
}

class _BadmintonPainter extends VBoardPainter {
  final _BadmintonGameState s;
  _BadmintonPainter(this.s) : super(repaint: s.frame);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const l = _BadmintonGameState.left, r = _BadmintonGameState.right;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = AfterHours.page);
    final court = Rect.fromLTRB(l, 50, r, s._floor);
    canvas.drawRect(court, Paint()..color = AfterHours.floor);
    final line =
        Paint()
          ..color = Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    canvas.drawRect(court, line);
    canvas.drawLine(Offset(w / 2, 50), Offset(w / 2, s._floor), line);
    canvas.drawLine(Offset(l, s._net - 60), Offset(r, s._net - 60), line);
    canvas.drawLine(Offset(l, s._net + 60), Offset(r, s._net + 60), line);
    canvas.drawRect(Rect.fromLTRB(l - 8, s._net - 3, r + 8, s._net + 3), Paint()..color = Colors.white);
    _player(canvas, s._them, AfterHours.blue, false);
    final shot = s._shot;
    if (shot != null && shot.incoming) {
      canvas.drawCircle(shot.to, 16, Paint()..color = Colors.white.withValues(alpha: .12));
    }
    _player(canvas, s._me, AfterHours.magenta, true);
    if (shot != null) {
      final g = shot.ground;
      canvas.drawOval(Rect.fromCenter(center: g, width: 14, height: 6), Paint()..color = AfterHours.shadow);
      final at = g - Offset(0, shot.height * .6);
      final low = shot.incoming && shot.progress >= BadmintonShot.smashFrom;
      if (low) AfterHours.paintGlow(canvas, at, 22, AfterHours.gold, 1);
      canvas.drawCircle(at, 6, Paint()..color = low ? AfterHours.gold : Colors.white);
      final dir = shot.incoming ? -1.0 : 1.0;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - 6, at.dy + dir * 2)
          ..lineTo(at.dx, at.dy + dir * 14)
          ..lineTo(at.dx + 6, at.dy + dir * 2)
          ..close(),
        Paint()..color = Colors.white70,
      );
    }
    if (s._phase == ArcadePhase.playing && s._shot == null && s._endIn == null) {
      sportsLabel(canvas, 'serve coming…', Offset(w / 2, s._net + 30), Colors.white70);
    }
    paintFloats(canvas, s._floats);
  }

  void _player(Canvas canvas, Offset at, Color colour, bool me) {
    canvas.drawCircle(at + const Offset(0, 4), 18, Paint()..color = Colors.black26);
    canvas.drawCircle(at, 16, Paint()..color = colour);
    canvas.drawCircle(at, 7, Paint()..color = AfterHours.silver);
    final swing = me ? s._swing : 0.0;
    final angle = (me ? -pi / 4 : pi * 3 / 4) - swing * 6;
    final head = at + Offset(cos(angle), sin(angle)) * 30;
    limb(canvas, at, head, Colors.white70, 3);
    canvas.drawOval(
      Rect.fromCenter(center: head, width: 16, height: 20),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (me) {
      canvas.drawCircle(
        at,
        _BadmintonGameState.reach,
        Paint()
          ..color = Colors.white.withValues(alpha: .08)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }
}
