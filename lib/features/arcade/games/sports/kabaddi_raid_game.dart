import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Kabaddi Raid: five raids. Drag your raider over the mid-line, touch defenders (1 each),
/// cross the bonus line (+1) and get back before your breath runs out. Two defenders on you
/// at once, or one holding on, is a tackle: that raid scores nothing.
class KabaddiRaidGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const KabaddiRaidGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<KabaddiRaidGame> createState() => _KabaddiRaidGameState();
}

/// Whether the raider is tackled: [touching] defenders on them now, held for [heldFor] seconds.
bool kabaddiTackled(int touching, double heldFor) => touching >= 2 || (touching == 1 && heldFor > .45);

class _Defender {
  final Offset home;
  Offset at;
  final double pace;
  bool tagged = false;
  _Defender(this.home, this.pace) : at = home;
}

class _KabaddiRaidGameState extends State<KabaddiRaidGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'kabaddi-raid', raids = 5, breath = 7.0, r = 15.0, bonusY = 100.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  int _raid = 0, _points = 0, _raidPoints = 0, _tagsTotal = 0, _tackles = 0;
  Offset _me = const Offset(195, 560);
  Offset? _finger;
  final List<_Defender> _defenders = [];
  bool _crossed = false, _bonus = false;
  double _breath = breath, _held = 0, _wait = 0;
  double? _nextIn;
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _mid => _vb.height - 150;

  void _line() {
    _defenders.clear();
    for (var i = 0; i < 5; i++) {
      final a = pi * (.15 + i * .175);
      _defenders.add(_Defender(Offset(195 - cos(a) * 140, 130 + sin(a) * 120 + _rng.nextDouble() * 20), 125 + _rng.nextDouble() * 55));
    }
    _me = Offset(195, _vb.ready ? _vb.height - 80 : 560);
    _crossed = _bonus = false;
    _breath = breath;
    _held = _wait = 0;
    _raidPoints = 0;
    _finger = null;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _raid = _points = _tagsTotal = _tackles = 0;
      _nextIn = null;
      _floats.clear();
      _line();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _endRaid(String note, Color colour, {required bool bank}) {
    _raid++;
    if (bank) _points += _raidPoints;
    if (bank) _tagsTotal += _defenders.where((d) => d.tagged).length;
    _floats.add(WemeFloat(note, Offset(VBoard.width / 2, _mid - 40), colour));
    _finger = null;
    _nextIn = 1.3;
  }

  void _down(Offset raw) {
    if (_phase == ArcadePhase.playing && _nextIn == null) _finger = _vb.toV(raw);
  }

  void _move(Offset raw) {
    if (_finger != null) _finger = _vb.toV(raw);
  }

  void _up(Offset raw) => _finger = null;

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    ageFloats(_floats, dt);
    if (_nextIn != null) {
      _nextIn = _nextIn! - dt;
      if (_nextIn! <= 0) {
        _nextIn = null;
        if (_raid >= raids) return _finish();
        _line();
      }
      setState(() {});
      return;
    }
    final f = _finger;
    if (f != null) {
      final target = Offset(f.dx.clamp(30.0, 360.0), f.dy.clamp(50.0, _vb.height - 40));
      final d = target - _me, step = 250 * dt;
      _me = d.distance <= step ? target : _me + d / d.distance * step;
    }
    final inTheirHalf = _me.dy < _mid;
    if (inTheirHalf && !_crossed) _crossed = true;
    if (!_crossed) {
      _wait += dt;
      if (_wait > 6) _endRaid('EMPTY RAID', Colors.white54, bank: false);
      setState(() {});
      return;
    }
    if (inTheirHalf) {
      _breath -= dt;
      if (_breath <= 0) {
        _endRaid('OUT OF BREATH', const Color(0xFFFF6577), bank: false);
        setState(() {});
        return;
      }
    } else {
      _endRaid(_raidPoints > 0 ? 'SAFE! +$_raidPoints' : 'BACK SAFE', _raidPoints > 0 ? const Color(0xFF36DCA2) : Colors.white, bank: true);
      setState(() {});
      return;
    }
    if (!_bonus && _me.dy < bonusY) {
      _bonus = true;
      _raidPoints++;
      _floats.add(WemeFloat('BONUS +1', _me - const Offset(0, 30), const Color(0xFFF59E0B)));
    }
    var touching = 0;
    for (final d in _defenders) {
      final near = (d.at - _me).distance < 120;
      final goal = near ? _me : d.home;
      final v = goal - d.at, speed = (near ? d.pace : 90) * dt;
      if (v.distance > 1) d.at += v / v.distance * min(speed, v.distance);
      if ((d.at - _me).distance < r * 2) {
        touching++;
        if (!d.tagged) {
          d.tagged = true;
          _raidPoints++;
          _floats.add(WemeFloat('TOUCH +1', d.at - const Offset(0, 28), const Color(0xFF36DCA2)));
        }
      }
    }
    _held = touching > 0 ? _held + dt : 0;
    if (kabaddiTackled(touching, _held)) {
      _tackles++;
      _endRaid('TACKLED!', const Color(0xFFFF6577), bank: false);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return ArcadeGameShell(
      title: 'Kabaddi Raid',
      eyebrow: 'RAID',
      howTo:
          'Five raids. Drag your raider over the mid-line, touch defenders (+1 each), cross the far bonus line (+1) and get back before your breath runs out. Two defenders on you, or one who holds on, is a TACKLE and the raid scores nothing.',
      accent: const Color(0xFFF59E0B),
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'RAID ${min(raids, _raid + 1)}/$raids  ·  $score',
      message: _phase == ArcadePhase.playing ? '$_points points · kabaddi kabaddi…' : 'Hold your breath',
      score: score,
      resultLine: '$_points points · $_tagsTotal touches · $_tackles tackled',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('kabaddi-board'),
        onSize: (s) {
          // If the board changes height (the result panel opens), keep the player at the same
          // place on it, and on their own side.
          final was = _vb.ready ? _vb.height : null;
          _vb = VBoard(s);
          _me = was == null ? Offset(195, _vb.height - 80) : Offset(_me.dx, (_me.dy * _vb.height / was).clamp(50.0, _vb.height - 40));
        },
        onDown: _down,
        onMove: _move,
        onUp: _up,
        painter: _KabaddiPainter(this),
      ),
    );
  }
}

class _KabaddiPainter extends VBoardPainter {
  final _KabaddiRaidGameState s;
  _KabaddiPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF1C1208));
    final court = Rect.fromLTRB(20, 30, w - 20, h - 20);
    canvas.drawRRect(RRect.fromRectAndRadius(court, const Radius.circular(16)), Paint()..color = const Color(0xFFB45309));
    canvas.drawRect(Rect.fromLTRB(court.left, s._mid, court.right, court.bottom - 10), Paint()..color = const Color(0xFF92400E));
    final line =
        Paint()
          ..color = Colors.white70
          ..strokeWidth = 3;
    canvas.drawLine(Offset(court.left, s._mid), Offset(court.right, s._mid), line);
    canvas.drawLine(
      Offset(court.left, _KabaddiRaidGameState.bonusY),
      Offset(court.right, _KabaddiRaidGameState.bonusY),
      Paint()
        ..color = const Color(0xAAF59E0B)
        ..strokeWidth = 2,
    );
    sportsLabel(canvas, 'BONUS', Offset(w - 54, _KabaddiRaidGameState.bonusY - 12), const Color(0xFFF59E0B), size: 11);
    sportsLabel(canvas, 'MID-LINE', Offset(54, s._mid - 12), Colors.white70, size: 11);
    for (final d in s._defenders) {
      canvas.drawCircle(d.at + const Offset(0, 3), _KabaddiRaidGameState.r + 1, Paint()..color = Colors.black26);
      canvas.drawCircle(d.at, _KabaddiRaidGameState.r, Paint()..color = d.tagged ? const Color(0xFF6B7280) : const Color(0xFF2563EB));
      canvas.drawCircle(d.at, 6, Paint()..color = const Color(0xFFC68642));
    }
    canvas.drawCircle(s._me + const Offset(0, 3), _KabaddiRaidGameState.r + 1, Paint()..color = Colors.black26);
    canvas.drawCircle(s._me, _KabaddiRaidGameState.r, Paint()..color = const Color(0xFFE11D48));
    canvas.drawCircle(s._me, 6, Paint()..color = const Color(0xFFC68642));
    if (s._crossed && s._nextIn == null) {
      final k = max(0.0, s._breath / _KabaddiRaidGameState.breath);
      final bar = Rect.fromLTWH(s._me.dx - 26, s._me.dy - 32, 52, 6);
      canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(3)), Paint()..color = Colors.black45);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * k, bar.height), const Radius.circular(3)),
        Paint()..color = k > .35 ? const Color(0xFF36DCA2) : const Color(0xFFFF6577),
      );
      if (s._raidPoints > 0) sportsText(canvas, '+${s._raidPoints}', s._me + const Offset(0, 34), 16, Colors.white);
    }
    if (s._phase == ArcadePhase.playing && !s._crossed && s._nextIn == null) {
      sportsLabel(canvas, 'drag over the mid-line to raid', Offset(w / 2, h - 50), Colors.white);
    }
    paintFloats(canvas, s._floats);
  }
}
