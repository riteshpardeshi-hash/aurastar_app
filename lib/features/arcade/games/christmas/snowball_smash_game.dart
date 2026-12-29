import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_demo.dart';
import '../../widgets/arcade_game_shell.dart';
import 'xmas_common.dart';
import 'xmas_game_shell.dart';

/// Snowball Smash (Christmas, 18 Dec 2026): elves and snowmen pop out of a 3×3 grid of snow
/// holes for a moment. Tap an elf +3, a snowman −8, an empty hole −1, so tapping every hole
/// non-stop doesn't pay. 20 seconds; they pop faster and hide quicker as the run goes on.
class SnowballSmashGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const SnowballSmashGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<SnowballSmashGame> createState() => _SnowballSmashGameState();
}

class _Pop {
  final bool snowman;
  final int bornAt, expiresAt;
  const _Pop(this.snowman, this.bornAt, this.expiresAt);
}

/// A hit elf (or snowman) stays on show for a beat, dazed.
class _Bonk {
  final bool snowman;
  final int until;
  const _Bonk(this.snowman, this.until);
}

class _SnowballSmashGameState extends State<SnowballSmashGame> with ArcadeClock {
  static const id = 'snowball-smash';
  static const _accent = Color(0xFF4F7CFF);
  static const _runSeconds = 20;
  static const _tickMs = 50;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  final Map<int, _Pop> _pops = {};
  final Map<int, _Bonk> _bonks = {};
  Timer? _tick;
  int _elapsed = 0, _nextSpawn = 0;
  int _points = 0, _elves = 0, _snowmen = 0, _misses = 0;
  String _message = 'Smash the elves, spare the snowmen';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _pops.clear();
      _bonks.clear();
      _elapsed = 0;
      _nextSpawn = 300;
      _points = _elves = _snowmen = _misses = 0;
      _message = 'Lock in ❄️';
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: _tickMs), (_) => _onTick());
    startClock(_runSeconds, _end);
  }

  void _onTick() {
    if (!mounted || _phase != ArcadePhase.playing) return;
    _elapsed += _tickMs;
    final progress = (_elapsed / (_runSeconds * 1000)).clamp(0.0, 1.0);
    setState(() {
      _pops.removeWhere((_, p) => p.expiresAt <= _elapsed);
      _bonks.removeWhere((_, b) => b.until <= _elapsed);
      if (_elapsed >= _nextSpawn) {
        final free = [
          for (var i = 0; i < 9; i++)
            if (!_pops.containsKey(i) && !_bonks.containsKey(i)) i,
        ];
        if (free.isNotEmpty) {
          final cell = free[_rng.nextInt(free.length)];
          final life = (1050 - 500 * progress).round();
          _pops[cell] = _Pop(_rng.nextDouble() < .26, _elapsed, _elapsed + life);
        }
        _nextSpawn = _elapsed + (680 - 300 * progress).round();
      }
    });
  }

  void _tap(int cell) {
    if (_phase != ArcadePhase.playing) return;
    final pop = _pops.remove(cell);
    final before = _points;
    setState(() {
      if (pop == null) {
        // An empty hole: smashing everything at once must not pay.
        _misses++;
        _points -= 1;
        _message = arcadeChangeLabel('Just snow', id, before, _points);
      } else if (pop.snowman) {
        _snowmen++;
        _points -= 8;
        _bonks[cell] = _Bonk(true, _elapsed + 300);
        _message = arcadeChangeLabel('Not Frosty! That’s an L', id, before, _points);
      } else {
        _elves++;
        _points += 3;
        _bonks[cell] = _Bonk(false, _elapsed + 300);
        _message = arcadeChangeLabel('Bonk!', id, before, _points);
      }
    });
  }

  void _end() {
    _tick?.cancel();
    setState(() {
      _phase = ArcadePhase.result;
      _pops.clear();
      _bonks.clear();
      _message = _elves >= 15 && _snowmen == 0 ? 'Clean sweep. Elf era over 😤' : 'Time! Snowball fight’s done';
    });
    widget.onFinish(arcadeAura(id, _points));
  }

  /// How far the pop in [cell] is out of its hole, 0–1.
  double _rise(int cell) {
    final b = _bonks[cell];
    if (b != null) return 1;
    final p = _pops[cell];
    if (p == null) return 0;
    const ramp = 120;
    final up = ((_elapsed - p.bornAt) / ramp).clamp(0.0, 1.0);
    final down = ((p.expiresAt - _elapsed) / ramp).clamp(0.0, 1.0);
    return min(up, down).clamp(.35, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return XmasGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.tap(Offset(.5, .5), 'Tap the elves'),
        ArcadeDemoStep.tap(Offset(.18, .82), 'Leave the snowmen alone'),
      ]),
      title: 'Snowball Smash',
      eyebrow: 'XMAS · REFLEX',
      howTo: 'Elves pop out of the snow: tap them, +3. Snowmen cost 8, and an empty hole costs 1, so no spamming fr. 20 seconds.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  $score',
      message: _message,
      score: score,
      resultLine: '$_elves elves · $_snowmen snowmen · $_misses empty taps',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          final side = min(box.maxWidth, box.maxHeight).clamp(0.0, 360.0);
          return ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Container(
              width: side,
              height: side,
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [XmasColors.night, XmasColors.nightLow],
                ),
              ),
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 9; i++)
                    GestureDetector(
                      key: Key('snow-hole-$i'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => _tap(i),
                      child: CustomPaint(
                        painter: _HolePainter(
                          rise: _rise(i),
                          snowman: _bonks[i]?.snowman ?? _pops[i]?.snowman ?? false,
                          bonked: _bonks.containsKey(i),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HolePainter extends CustomPainter {
  final double rise;
  final bool snowman, bonked;
  _HolePainter({required this.rise, required this.snowman, required this.bonked});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // A rounded snow tile under each hole.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
      Paint()..color = const Color(0xFF22346E),
    );
    final hole = Offset(w / 2, h * .74);
    paintSnowHole(canvas, hole, w * .78);
    if (rise > 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, w, hole.dy + 2));
      final base = hole + Offset(0, h * .62 * (1 - rise));
      if (snowman) {
        paintSnowman(canvas, base, h * .66);
      } else {
        paintElf(canvas, base, h * .66, bonked: bonked);
      }
      canvas.restore();
      if (bonked) {
        paintSparkle(canvas, Offset(w * .78, h * .2), 9, XmasColors.gold);
        paintSparkle(canvas, Offset(w * .2, h * .28), 6, Colors.white);
      }
    }
    paintSnowLip(canvas, hole, w * .78);
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.rise != rise || old.snowman != snowman || old.bonked != bonked;
}
