import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Archery: 8 arrows. Drag to aim (the sight sits above your finger and sways a little, like
/// breathing), release to shoot. Wind pushes the arrow; after 3 arrows the target slides, and
/// after 5 it bobs too. Rings score 10 (bullseye) down to 1. Points are the ring total.
class ArcheryGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const ArcheryGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<ArcheryGame> createState() => _ArcheryGameState();
}

/// The ring an arrow [distance] from the centre of a target of [radius] scores: 10 to 1, 0 off it.
int archeryRing(double distance, double radius) => distance > radius ? 0 : 10 - (distance / (radius / 10)).floor().clamp(0, 9);

class _ArcheryGameState extends State<ArcheryGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'archery';
  static const arrows = 8, radius = 96.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _shot = 0, _total = 0, _bulls = 0;
  double _wind = 0, _flyT = 0;
  double? _endIn;
  Offset _aim = Offset.zero;
  Offset? _fly; // where the arrow in flight will land
  bool _aiming = false;
  final List<(Offset, int)> _hits = []; // offset from the target centre, ring
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  Offset get _sway => Offset(sin(clock * 1.7) * 7 + sin(clock * 3.1) * 3, cos(clock * 1.3) * 7);

  Offset _target() => Offset(
    VBoard.width / 2 + (_shot >= 3 ? sin(clock * .9) * 70 : 0),
    _vb.height * .4 + (_shot >= 5 ? cos(clock * 1.1) * 40 : 0),
  );

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _shot = _total = _bulls = 0;
      _wind = _rng.nextDouble() * 2 - 1;
      _fly = null;
      _endIn = null;
      _aiming = false;
      _aim = Offset(VBoard.width / 2, _vb.height * .4);
      _hits.clear();
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _total));
  }

  bool get _canShoot => _phase == ArcadePhase.playing && _fly == null && _shot < arrows;

  void _down(Offset p) {
    if (!_canShoot) return;
    _aiming = true;
    _aim = _vb.toV(p) - const Offset(0, 120);
  }

  void _move(Offset p) {
    if (_aiming && _canShoot) _aim = _vb.toV(p) - const Offset(0, 120);
  }

  void _release() {
    if (!_aiming || !_canShoot) {
      _aiming = false;
      return;
    }
    _aiming = false;
    _fly = _aim + _sway + Offset(_wind * 36, 0);
    _flyT = 0;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    if (_fly != null) {
      _flyT += dt / .4;
      if (_flyT >= 1) {
        final tg = _target(), d = _fly! - tg;
        final ring = archeryRing(d.distance, radius);
        _total += ring;
        if (ring == 10) _bulls++;
        if (ring > 0) _hits.add((d, ring));
        _floats.add(WemeFloat(
          ring == 10 ? 'BULLSEYE! 10' : (ring > 0 ? '$ring' : 'MISS'),
          tg - const Offset(0, 110),
          ring >= 9 ? AfterHours.gold : Colors.white,
        ));
        _fly = null;
        _shot++;
        _wind = (_rng.nextDouble() * 2 - 1) * (1 + _shot * .15);
        if (_shot >= arrows) _endIn = .8;
      }
    }
    if (_endIn != null) {
      _endIn = _endIn! - dt;
      if (_endIn! <= 0) return _finish();
    }
    ageFloats(_floats, dt);
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _total);
    return ArcadeGameShell(
      title: 'Archery',
      eyebrow: 'AIM',
      howTo:
          '8 arrows. Drag to aim and release to shoot; your aim sways a little, like breathing. Watch the wind: it pushes the arrow. After 3 arrows the target starts moving. Bullseye scores 10.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'ARROW ${min(arrows, _shot + 1)}/$arrows  ·  $score',
      message: _phase == ArcadePhase.playing ? (_aiming ? 'Release to shoot' : 'Drag to aim') : 'Hit the bullseye',
      score: score,
      resultLine: '$_total points · $_bulls bullseye${_bulls == 1 ? '' : 's'}',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('archery-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _down,
        onMove: _move,
        onUp: (_) => _release(),
        painter: _ArcheryPainter(this),
      ),
    );
  }
}

class _ArcheryPainter extends VBoardPainter {
  final _ArcheryGameState s;
  _ArcheryPainter(this.s) : super(repaint: s.frame);

  static const _rings = [
    AfterHours.silver, AfterHours.silver, AfterHours.gun, AfterHours.gun, AfterHours.blue,
    AfterHours.blue, AfterHours.magenta, AfterHours.magenta, AfterHours.gold, AfterHours.gold,
  ];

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
          stops: [0, .55, .56, 1],
        ).createShader(all),
    );
    final cloud = Paint()..color = AfterHours.violet.withValues(alpha: .14);
    for (var i = 0; i < 4; i++) {
      final x = (i * 140 + s.clock * 12) % (w + 120) - 60;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 60.0 + i * 20), width: 80, height: 24), cloud);
    }
    final tg = s._target();
    canvas.drawRect(Rect.fromLTWH(tg.dx - 6, tg.dy, 12, 160), Paint()..color = AfterHours.steel);
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(tg, _ArcheryGameState.radius * (1 - i / 10), Paint()..color = _rings[i]);
    }
    for (final (d, _) in s._hits) {
      final at = tg + d;
      limb(canvas, at, at + const Offset(10, 14), AfterHours.steel, 3);
      canvas.drawRect(Rect.fromLTWH(at.dx + 8, at.dy + 12, 6, 6), Paint()..color = AfterHours.magenta);
    }

    // Wind.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w / 2, 22), width: 150, height: 34), const Radius.circular(14)),
      Paint()..color = const Color(0xCC05030A),
    );
    sportsLabel(canvas, 'WIND', Offset(w / 2 - 42, 22), Colors.white, size: 12);
    final len = 10 + s._wind.abs() * 30, dir = s._wind < 0 ? -1.0 : 1.0;
    final from = Offset(w / 2 + 22 - dir * len / 2, 22), to = Offset(w / 2 + 22 + dir * len / 2, 22);
    limb(canvas, from, to, AfterHours.blue, 5);
    canvas.drawPath(
      Path()
        ..moveTo(to.dx, to.dy - 8)
        ..lineTo(to.dx + dir * 10, to.dy)
        ..lineTo(to.dx, to.dy + 8)
        ..close(),
      Paint()..color = AfterHours.blue,
    );

    if (s._fly == null) {
      if (s._phase == ArcadePhase.playing && s._shot < _ArcheryGameState.arrows) {
        final c = s._aim + s._sway;
        // Green, which no ring is, on a dark edge: seen on every ring.
        for (final sight in [
          Paint()
            ..color = AfterHours.page
            ..strokeWidth = 7,
          Paint()
            ..color = s._aiming ? AfterHours.good : Colors.white
            ..strokeWidth = 3,
        ]) {
          sight.style = PaintingStyle.stroke;
          canvas.drawCircle(c, 16, sight);
          for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
            canvas.drawLine(c + d * 8, c + d * 26, sight);
          }
        }
      }
    } else {
      final t = s._flyT.clamp(0.0, 1.0);
      final from = Offset(w / 2, h - 150);
      final at = Offset.lerp(from, s._fly!, t)! - Offset(0, sin(t * pi) * 40);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(1 - t * .7);
      limb(canvas, Offset.zero, const Offset(0, 46), AfterHours.steel, 4);
      canvas.drawRect(const Rect.fromLTWH(-5, 40, 10, 10), Paint()..color = AfterHours.magenta);
      canvas.restore();
    }

    // The bow.
    canvas.save();
    canvas.translate(w / 2, h - 110);
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, 40), radius: 90),
      pi * 1.18,
      pi * .64,
      false,
      Paint()
        ..color = AfterHours.steel
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
    final pull = s._aiming ? 26.0 : 0.0;
    final a = Offset(cos(pi * 1.18) * 90, 40 + sin(pi * 1.18) * 90), b = Offset(cos(pi * 1.82) * 90, 40 + sin(pi * 1.82) * 90);
    final string = Paint()
      ..color = const Color(0xFFDDDDDD)
      ..strokeWidth = 2;
    canvas.drawLine(a, Offset(0, -10 + pull), string);
    canvas.drawLine(Offset(0, -10 + pull), b, string);
    canvas.restore();
    paintFloats(canvas, s._floats);
  }
}
