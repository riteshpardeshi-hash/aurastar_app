import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Perfect Stop: a marker sweeps along a track. Tap to stop it inside the lit zone. Eight
/// rounds; the zone shrinks and the marker speeds up. Up to 100 a round (dead centre).
class PerfectStopGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const PerfectStopGame({
    super.key,
    required this.bestScore,
    required this.onBack,
    required this.onFinish,
    this.random,
  });

  @override
  State<PerfectStopGame> createState() => _PerfectStopGameState();
}

class _PerfectStopGameState extends State<PerfectStopGame> with SingleTickerProviderStateMixin {
  static const _accent = Color(0xFFFFCE67);
  static const _rounds = 8;

  late final Random _rng = widget.random ?? Random();
  late final AnimationController _sweep = AnimationController(vsync: this);
  ArcadePhase _phase = ArcadePhase.intro;
  int _round = 1;
  int _score = 0;
  int _perfects = 0;
  double _zoneCentre = 0.5;
  double _zoneHalf = 0.11;
  bool _stopped = false;
  String _message = 'Stop inside the zone';

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _round = 1;
      _score = 0;
      _perfects = 0;
    });
    _setupRound();
  }

  void _setupRound() {
    final t = (_round - 1) / (_rounds - 1);
    _zoneHalf = 0.11 - 0.065 * t;
    _zoneCentre = _zoneHalf + 0.05 + _rng.nextDouble() * (0.9 - 2 * _zoneHalf);
    _stopped = false;
    _message = 'Round $_round: tap to stop';
    _sweep
      ..duration = Duration(milliseconds: (1300 - 650 * t).round())
      ..value = 0
      ..repeat(reverse: true);
    setState(() {});
  }

  void _stop() {
    if (_phase != ArcadePhase.playing || _stopped) return;
    _sweep.stop();
    final off = (_sweep.value - _zoneCentre).abs();
    final points = off > _zoneHalf ? 0 : (100 - (off / _zoneHalf) * 60).round();
    setState(() {
      _stopped = true;
      _score += points;
      if (points >= 90) _perfects++;
      _message =
          points == 0
              ? 'Missed'
              : points >= 90
              ? 'Perfect! +$points'
              : '+$points';
    });
    Future.delayed(const Duration(milliseconds: 750), () {
      if (!mounted || _phase != ArcadePhase.playing) return;
      if (_round == _rounds) {
        setState(() {
          _phase = ArcadePhase.result;
          _message = 'Run complete';
        });
        widget.onFinish(arcadeAura('perfect-stop', _score));
      } else {
        _round++;
        _setupRound();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Perfect Stop',
      eyebrow: 'TIMING',
      howTo: 'Tap anywhere to stop the marker inside the lit zone. Closer to the middle scores more. Eight rounds.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'ROUND $_round / $_rounds',
      message: _message,
      score: arcadeAura('perfect-stop', _score),
      points: _score,
      resultLine: '$_perfects perfect stops',
      onBack: widget.onBack,
      onStart: _start,
      board: GestureDetector(
        key: const Key('perfect-stop-board'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _stop(),
        child: SizedBox.expand(
          child: Center(
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                return SizedBox(
                  height: 72,
                  child: AnimatedBuilder(
                    animation: _sweep,
                    builder: (context, _) {
                      final inZone = (_sweep.value - _zoneCentre).abs() <= _zoneHalf;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            top: 22,
                            bottom: 22,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: ArcadeColors.surface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: ArcadeColors.border),
                              ),
                            ),
                          ),
                          Positioned(
                            left: (_zoneCentre - _zoneHalf) * w,
                            width: 2 * _zoneHalf * w,
                            top: 22,
                            bottom: 22,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _accent.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          Positioned(
                            left: _sweep.value * w - 7,
                            top: 4,
                            bottom: 4,
                            width: 14,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _stopped ? (inZone ? ArcadeColors.good : ArcadeColors.bad) : ArcadeColors.text,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
