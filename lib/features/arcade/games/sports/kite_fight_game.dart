import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Kite Fight (patang, Makar Sankranti): 45 seconds. Drag to fly your kite. Swoop it across a
/// rival kite's string to cut it (+5, "Kai Po Che!"), but keep your own string away from their
/// kites: if one crosses it you're cut (−8).
class KiteFightGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const KiteFightGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<KiteFightGame> createState() => _KiteFightGameState();
}

/// How far [p] is from the segment [a]–[b].
double distanceToSegment(Offset p, Offset a, Offset b) {
  final v = b - a;
  final len2 = v.dx * v.dx + v.dy * v.dy;
  if (len2 == 0) return (p - a).distance;
  final t = (((p.dx - a.dx) * v.dx + (p.dy - a.dy) * v.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + v * t)).distance;
}

class _Rival {
  Offset kite;
  final Offset anchor;
  double vx;
  double phase;
  final double amp;
  final Color colour;
  bool dead = false;
  _Rival(this.kite, this.anchor, this.vx, this.phase, this.amp, this.colour);
}

class _KiteFightGameState extends State<KiteFightGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'kite-fight';
  static const _length = 45.0, touch = 12.0;
  static const _colours = [Color(0xFFF59E0B), Color(0xFF22C55E), Color(0xFF06B6D4), Color(0xFFEF4444), Color(0xFFA855F7)];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _left = _length, _spawn = 3, _shield = 0;
  int _points = 0, _cuts = 0, _lost = 0;
  Offset _me = const Offset(195, 300), _target = const Offset(195, 300);
  final List<_Rival> _rivals = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  Offset get _anchor => Offset(VBoard.width / 2, _vb.height + 20);

  _Rival _newRival() {
    final fromLeft = _rng.nextBool();
    return _Rival(
      Offset(fromLeft ? -30 : VBoard.width + 30, 60 + _rng.nextDouble() * _vb.height * .45),
      Offset(fromLeft ? -40 : VBoard.width + 40, _vb.height - 60),
      (fromLeft ? 1 : -1) * (40 + _rng.nextDouble() * 40),
      _rng.nextDouble() * 6,
      30 + _rng.nextDouble() * 40,
      _colours[_rng.nextInt(_colours.length)],
    );
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _left = _length;
      _points = _cuts = _lost = 0;
      _spawn = 3;
      _shield = 0;
      _me = _target = Offset(VBoard.width / 2, _vb.height * .5);
      _rivals
        ..clear()
        ..addAll([_newRival(), _newRival()]);
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _steer(Offset raw) {
    if (_phase != ArcadePhase.playing) return;
    final p = _vb.toV(raw);
    _target = Offset(p.dx.clamp(10.0, VBoard.width - 10), (p.dy - 60).clamp(60.0, _vb.height - 160));
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _left -= dt;
    if (_left <= 0) return _finish();
    final elapsed = _length - _left;
    _me = Offset.lerp(_me, _target, min(1, dt * 4))!;
    if (_shield > 0) _shield -= dt;
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = max(1.6, 3.2 - elapsed * .04);
      if (_rivals.where((r) => !r.dead).length < 4) _rivals.add(_newRival());
    }
    for (final r in _rivals) {
      r.phase += dt;
      if (r.dead) {
        r.kite += Offset(sin(r.phase * 6) * 2, 120 * dt);
        continue;
      }
      r.kite += Offset(r.vx * dt * (1 + elapsed * .02), sin(r.phase * 1.6) * r.amp * dt);
      if (_shield > 0 || (_me - r.kite).distance <= 26) continue;
      if (distanceToSegment(_me, r.anchor, r.kite) < touch) {
        r.dead = true;
        _cuts++;
        _points += 5;
        _floats.add(WemeFloat('KAI PO CHE! +5', r.kite - const Offset(0, 30), const Color(0xFFF59E0B)));
      } else if (distanceToSegment(r.kite, _anchor, _me) < touch) {
        _lost++;
        _points = max(0, _points - 8);
        _shield = 1.5;
        r.vx = -r.vx;
        _floats.add(WemeFloat("YOU'RE CUT! −8", _me - const Offset(0, 40), const Color(0xFFFF6577)));
      }
    }
    _rivals.removeWhere((r) => r.kite.dy > _vb.height + 40 || r.kite.dx < -80 || r.kite.dx > VBoard.width + 80);
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Kite Fight',
      eyebrow: 'PATANG',
      howTo:
          '45 seconds of Makar Sankranti. Drag to fly your kite. Swoop it across a rival kite\'s string to cut it: +5, Kai Po Che! Keep your own string away from their kites: if one crosses it, you\'re cut (−8).',
      accent: const Color(0xFFFF9A3C),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(_left)}  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_cuts cut · cross their strings, guard yours' : 'Kai Po Che!',
      score: score,
      resultLine: '$_cuts kites cut · cut $_lost time${_lost == 1 ? '' : 's'}',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('kite-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _steer,
        onMove: _steer,
        painter: _KitePainter(this),
      ),
    );
  }
}

class _KitePainter extends VBoardPainter {
  final _KiteFightGameState s;
  _KitePainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    final sky = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF9A3C), Color(0xFFFFCF7A), Color(0xFFFFE8B8)],
          stops: [0, .55, 1],
        ).createShader(sky),
    );
    canvas.drawCircle(const Offset(80, 70), 36, Paint()..color = Colors.white.withValues(alpha: .55));
    for (var i = 0; i < 9; i++) {
      final x = i * 48.0 - 10, bh = 60.0 + (i * 37) % 50;
      canvas.drawRect(Rect.fromLTWH(x, h - 120 - bh, 44, bh + 120), Paint()..color = const Color(0xFF7A3B1D));
      canvas.drawRect(Rect.fromLTWH(x + 4, h - 112 - bh, 10, 10), Paint()..color = const Color(0xFF8F4A25));
    }
    final string = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0x8C3C1E0A);
    for (final r in s._rivals) {
      final mid = Offset((r.anchor.dx + r.kite.dx) / 2, (r.anchor.dy + r.kite.dy) / 2 + 40);
      canvas.drawPath(Path()..moveTo(r.anchor.dx, r.anchor.dy)..quadraticBezierTo(mid.dx, mid.dy, r.kite.dx, r.kite.dy + 20), string);
      _kite(canvas, r.kite, r.colour, r.dead ? r.phase * 4 : sin(r.phase * 2) * .2);
    }
    final cut = s._shield > 0;
    final a = s._anchor;
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(a.dx, (a.dy + s._me.dy) / 2, s._me.dx, s._me.dy + 20),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = cut ? const Color(0xCCEF4444) : const Color(0xFFF107A3),
    );
    _kite(canvas, s._me, cut ? const Color(0x66F107A3) : const Color(0xFFF107A3), sin(s.clock * 3) * .15);
    if (s._phase == ArcadePhase.playing) sportsLabel(canvas, 'drag to fly', Offset(w / 2, h - 24), const Color(0xB33C1E0A));
    paintFloats(canvas, s._floats);
  }

  void _kite(Canvas canvas, Offset at, Color colour, double rot) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(rot);
    final fill = Paint()..color = colour;
    canvas.drawPath(Path()..moveTo(0, -26)..lineTo(20, 0)..lineTo(0, 26)..lineTo(-20, 0)..close(), fill);
    final rib = Paint()
      ..color = Colors.black38
      ..strokeWidth = 1.5;
    canvas.drawLine(const Offset(0, -26), const Offset(0, 26), rib);
    canvas.drawLine(const Offset(-20, 0), const Offset(20, 0), rib);
    canvas.drawPath(Path()..moveTo(0, 24)..lineTo(-6, 36)..lineTo(6, 36)..close(), fill);
    canvas.restore();
  }
}
