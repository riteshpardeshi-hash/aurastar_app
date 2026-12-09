import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Rooftop Runner: a hooded runner sprints across neon city rooftops. Tap to jump the gaps
/// between buildings, hold for a longer jump, and grab Aura coins. It keeps speeding up; one
/// fall ends the run. Points: a metre each, 15 a coin.
class RooftopRunnerGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const RooftopRunnerGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<RooftopRunnerGame> createState() => _RooftopRunnerGameState();
}

class _Building {
  double x;
  final double w, top;
  final Color wall, edge;
  _Building(this.x, this.w, this.top, double hue)
    : wall = HSLColor.fromAHSL(1, hue, .45, .14).toColor(),
      edge = HSLColor.fromAHSL(1, hue, .7, .55).toColor();
}

class _Coin {
  double x;
  final double y;
  bool got = false;
  _Coin(this.x, this.y);
}

class _RooftopRunnerGameState extends State<RooftopRunnerGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'rooftop-runner';
  static const runnerX = 90.0;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  final List<_Building> _blocks = [];
  final List<_Coin> _coins = [];
  final List<WemeFloat> _floats = [];
  late final List<Offset> _stars = List.generate(50, (i) => Offset(_rng.nextDouble() * 390, 30 + _rng.nextDouble() * 260));
  double _y = 0, _vy = 0, _dist = 0, _speed = 270, _hold = 0, _stride = 0, _deadFor = 0;
  bool _onGround = true, _held = false, _dead = false;
  int _coinsGot = 0;
  VBoard _vb = VBoard(Size.zero);

  int get points => (_dist / 10).floor() + _coinsGot * 15;

  double _rnd(double a, double b) => a + _rng.nextDouble() * (b - a);

  void _addBuilding(double x) {
    final h = _vb.height;
    final prev = _blocks.isEmpty ? h * .66 : _blocks.last.top;
    final top = (prev + _rnd(-60, 60)).clamp(h * .57, h * .74);
    final w = _rnd(150, 280);
    _blocks.add(_Building(x, w, top, _rnd(250, 300)));
    if (_rng.nextDouble() < .55) {
      for (var i = 0; i < 3; i++) {
        _coins.add(_Coin(x + w * .3 + i * 26, top - 70 - (i == 1 ? 14 : 0)));
      }
    }
  }

  void _gap() {
    final last = _blocks.last;
    // Gaps widen a little the further you run, but always stay jumpable.
    _addBuilding(last.x + last.w + _rnd(70, 110) + min(70, _dist / 400));
  }

  /// Lays out the city once the board has a size.
  void _buildCity() {
    _blocks.clear();
    _coins.clear();
    // A long first rooftop: about three seconds of running before the first gap.
    _blocks.add(_Building(-40, 900, _vb.height * .66, 270));
    while (_blocks.last.x + _blocks.last.w < VBoard.width * 3) {
      _gap();
    }
    _y = _blocks.first.top;
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _vy = _dist = _hold = _stride = _deadFor = 0;
      _speed = 270;
      _onGround = true;
      _held = _dead = false;
      _coinsGot = 0;
      _floats.clear();
      _blocks.clear();
      if (_vb.ready) _buildCity();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, points));
  }

  void _jump() {
    if (_phase != ArcadePhase.playing || _dead || !_onGround) return;
    _vy = -760;
    _onGround = false;
    _held = true;
    _hold = 0;
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    if (_blocks.isEmpty) _buildCity();
    if (_dead) {
      _deadFor += dt;
      ageFloats(_floats, dt);
      if (_deadFor > .9) return _finish();
      setState(() {});
      return;
    }
    _speed = min(620, _speed + 9 * dt);
    final dx = _speed * dt;
    _dist += dx;
    _stride += dx / 30;
    for (final b in _blocks) {
      b.x -= dx;
    }
    for (final c in _coins) {
      c.x -= dx;
    }
    _blocks.removeWhere((b) => b.x + b.w < -60);
    _coins.removeWhere((c) => c.x < -30);
    while (_blocks.last.x + _blocks.last.w < VBoard.width * 2.5) {
      _gap();
    }

    // Holding the jump lifts a little longer, for the wide gaps.
    if (_held && _vy < 0) {
      _hold += dt;
      if (_hold < .22) _vy -= 1300 * dt;
    }
    _vy += 2300 * dt;
    final ny = _y + _vy * dt;
    _Building? under;
    for (final b in _blocks) {
      if (runnerX + 10 > b.x && runnerX - 10 < b.x + b.w) under = b;
    }
    if (under != null && _vy >= 0 && _y <= under.top + 2 && ny >= under.top) {
      _y = under.top;
      _vy = 0;
      _onGround = true;
    } else {
      _y = ny;
      _onGround = false;
      if (under != null && _y > under.top + 6 && runnerX + 10 > under.x && runnerX < under.x + 14) {
        _dead = true;
        _floats.add(WemeFloat('SPLAT!', Offset(runnerX, _y - 40), const Color(0xFFFF6577)));
      }
    }
    if (_y > _vb.height + 40 && !_dead) {
      _dead = true;
      _floats.add(WemeFloat('FELL!', Offset(VBoard.width / 2, _vb.height / 2), const Color(0xFFFF6577)));
    }
    for (final c in _coins) {
      if (!c.got && (c.x - runnerX).abs() < 20 && (c.y - (_y - 30)).abs() < 34) {
        c.got = true;
        _coinsGot++;
        _floats.add(WemeFloat('+15', Offset(c.x, c.y), const Color(0xFFF59E0B)));
      }
    }
    ageFloats(_floats, dt);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, points);
    return ArcadeGameShell(
      title: 'Rooftop Runner',
      eyebrow: 'RUN · JUMP',
      howTo:
          'Sprint across the rooftops. Tap to jump the gaps between buildings; hold for a longer jump. Grab the Aura coins. It keeps speeding up, and one fall ends the run.',
      accent: const Color(0xFFB46CFF),
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${(_dist / 10).floor()}M  ·  $score',
      message: _phase == ArcadePhase.playing ? 'Tap to jump · hold to fly further' : 'Mind the gap',
      score: score,
      resultLine: '${(_dist / 10).floor()} m run · $_coinsGot Aura coins',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('runner-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: (_) => _jump(),
        onUp: (_) => _held = false,
        painter: _RunnerPainter(this),
      ),
    );
  }
}

class _RunnerPainter extends VBoardPainter {
  final _RooftopRunnerGameState s;
  _RunnerPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    final sky = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B0230), Color(0xFF3A0A4E), Color(0xFFF107A3)],
          stops: [0, .6, 1],
        ).createShader(sky),
    );
    final t = s.clock;
    for (final st in s._stars) {
      canvas.drawRect(
        Rect.fromLTWH(st.dx, st.dy, 1.6, 1.6),
        Paint()..color = Colors.white.withValues(alpha: .4 + .6 * sin(t * 1.3 + st.dx).abs()),
      );
    }
    canvas.drawCircle(Offset(w * .72, h * .28), 48, Paint()..color = const Color(0xFFFFD23F).withValues(alpha: .85));
    // Far skyline, drifting slower than the rooftops.
    final far = Paint()..color = const Color(0xBF14043A);
    for (var i = 0; i < 14; i++) {
      final x = ((i * 70 - s._dist * .15) % (w + 140) + w + 140) % (w + 140) - 70;
      final bh = 120.0 + (i * 53) % 90;
      canvas.drawRect(Rect.fromLTWH(x, h * .68 - bh, 60, bh + h), far);
    }
    if (s._dead) _runner(canvas); // a fallen runner drops behind the next building
    final lit = Paint()..color = const Color(0x8CFFD678), dark = Paint()..color = const Color(0x0FFFFFFF);
    for (final b in s._blocks) {
      canvas.drawRect(Rect.fromLTWH(b.x, b.top, b.w, h - b.top), Paint()..color = b.wall);
      canvas.drawRect(Rect.fromLTWH(b.x, b.top, b.w, 5), Paint()..color = b.edge);
      for (var wy = b.top + 24; wy < h; wy += 30) {
        for (var wx = b.x + 14; wx < b.x + b.w - 18; wx += 26) {
          final on = ((wx - b.x) * 7 + (wy - b.top) * 3).round() % 5 > 1;
          canvas.drawRect(Rect.fromLTWH(wx, wy, 12, 14), on ? lit : dark);
        }
      }
      canvas.drawRect(Rect.fromLTWH(b.x + b.w * .6, b.top - 16, 22, 16), Paint()..color = const Color(0xFF1A0838));
    }
    for (final c in s._coins) {
      if (c.got) continue;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(c.x, c.y), width: 16 * cos(t * 4 + c.x).abs() + 2, height: 18),
        Paint()..color = const Color(0xFFF59E0B),
      );
    }
    if (!s._dead) _runner(canvas);
    paintFloats(canvas, s._floats);
  }

  void _runner(Canvas canvas) {
    const ink = Color(0xFF0B0B14);
    canvas.save();
    canvas.translate(_RooftopRunnerGameState.runnerX, s._y);
    if (s._dead) canvas.rotate(.8);
    final sw = s._onGround ? sin(s._stride) : .6;
    limb(canvas, const Offset(0, -34), Offset(sw * 14, -14), ink, 7);
    limb(canvas, Offset(sw * 14, -14), Offset(sw * 16 + 4, 0), ink, 7);
    limb(canvas, const Offset(0, -34), Offset(-sw * 14, -14), ink, 7);
    limb(canvas, Offset(-sw * 14, -14), Offset(-sw * 12 - 6, -2), ink, 7);
    limb(canvas, const Offset(0, -36), const Offset(2, -62), const Color(0xFF7FF3FF), 12);
    limb(canvas, const Offset(2, -56), Offset(-sw * 16, -42), ink, 6);
    limb(canvas, const Offset(2, -56), Offset(sw * 16 + 6, -46), ink, 6);
    canvas.drawCircle(const Offset(4, -72), 10, Paint()..color = const Color(0xFFF107A3));
    canvas.drawCircle(const Offset(7, -71), 6, Paint()..color = const Color(0xFFFFD8B0));
    canvas.restore();
  }
}
