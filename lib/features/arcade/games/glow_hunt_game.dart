import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../after_hours/after_hours.dart';
import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Glow Hunt: cells of a 3×3 grid light up for a moment. Tap the violet glows (+10), never the
/// red ones (−15) and don't tap empty cells (−5), so tapping everything doesn't pay. 30 seconds; glows come faster and fade quicker as the run goes on.
class GlowHuntGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const GlowHuntGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<GlowHuntGame> createState() => _GlowHuntGameState();
}

class _Glow {
  final bool trap;
  final int expiresAt;
  const _Glow(this.trap, this.expiresAt);
}

class _GlowHuntGameState extends State<GlowHuntGame> with ArcadeClock {
  static const _accent = AfterHours.violet;
  static const _runSeconds = 30;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  final Map<int, _Glow> _glows = {};
  Timer? _tick;
  int _elapsed = 0;
  int _nextSpawn = 0;
  int _score = 0;
  int _hits = 0;
  int _traps = 0;
  int _empty = 0;
  String _message = 'Tap the glow, dodge the red';

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _glows.clear();
      _elapsed = 0;
      _nextSpawn = 300;
      _score = 0;
      _hits = 0;
      _traps = 0;
      _empty = 0;
      _message = 'Go!';
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 50), (_) => _onTick());
    startClock(_runSeconds, _end);
  }

  void _onTick() {
    if (!mounted) return;
    _elapsed += 50;
    final progress = (_elapsed / (_runSeconds * 1000)).clamp(0.0, 1.0);
    setState(() {
      _glows.removeWhere((_, g) => g.expiresAt <= _elapsed);
      if (_elapsed >= _nextSpawn) {
        final free = [
          for (var i = 0; i < 9; i++)
            if (!_glows.containsKey(i)) i,
        ];
        if (free.isNotEmpty) {
          final cell = free[_rng.nextInt(free.length)];
          final life = (1100 - 500 * progress).round();
          _glows[cell] = _Glow(_rng.nextDouble() < 0.22, _elapsed + life);
        }
        _nextSpawn = _elapsed + (750 - 400 * progress).round();
      }
    });
  }

  void _tap(int cell) {
    if (_phase != ArcadePhase.playing) return;
    final glow = _glows.remove(cell);
    final before = _score;
    setState(() {
      if (glow == null) {
        // An empty cell: tapping everything at once must not pay (it would catch every glow).
        _empty++;
        _score -= 5;
        _message = arcadeChangeLabel('Empty', 'glow-hunt', before, _score);
      } else if (glow.trap) {
        _traps++;
        _score -= 15;
        _message = arcadeChangeLabel('Red!', 'glow-hunt', before, _score);
      } else {
        _hits++;
        _score += 10;
        _message = arcadeChangeLabel('Nice', 'glow-hunt', before, _score);
      }
    });
  }

  void _end() {
    _tick?.cancel();
    setState(() {
      _phase = ArcadePhase.result;
      _glows.clear();
      _message = 'Time!';
    });
    widget.onFinish(arcadeAura('glow-hunt', _score));
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Glow Hunt',
      eyebrow: 'REFLEX',
      howTo: 'Violet glow: tap it, +10. Red glow: leave it, or lose 15. An empty cell costs 5. Thirty seconds.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: '$clockLabel  ·  ${arcadeAura('glow-hunt', _score)}',
      message: _message,
      score: arcadeAura('glow-hunt', _score),
      resultLine: '$_hits caught, $_traps red, $_empty empty taps',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          final side = min(box.maxWidth, box.maxHeight).clamp(0.0, 340.0);
          return SizedBox(
            width: side,
            height: side,
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 9; i++)
                  GestureDetector(
                    key: Key('glow-cell-$i'),
                    onTapDown: (_) => _tap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 90),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: switch (_glows[i]) {
                          null => ArcadeColors.surface,
                          _Glow(trap: true) => ArcadeColors.bad,
                          _ => _accent,
                        },
                        border: Border.all(color: ArcadeColors.border),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
