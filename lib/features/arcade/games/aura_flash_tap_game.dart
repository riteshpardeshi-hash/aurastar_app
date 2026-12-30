import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../after_hours/after_hours.dart';
import '../arcade_scoring.dart';
import '../pop/pop_widgets.dart' show popReduceMotion;

enum _Phase { intro, waiting, ready, rest, result }

class AuraFlashTapGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;

  const AuraFlashTapGame({
    super.key,
    required this.bestScore,
    required this.onBack,
    required this.onFinish,
  });

  @override
  State<AuraFlashTapGame> createState() => _AuraFlashTapGameState();
}

class _AuraFlashTapGameState extends State<AuraFlashTapGame> with SingleTickerProviderStateMixin {
  static const _totalRounds = 5;

  _Phase _phase = _Phase.intro;
  int _round = 1;
  final List<int> _reactionTimes = [];
  String _message = 'Wait for the flash';
  DateTime? _readyAt;
  Timer? _timer;

  /// Seconds since the game opened: everything drawn moves by it.
  final _time = ValueNotifier<double>(0);
  late final _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);

  /// When the bolt last lit and went out again, on [_time].
  double _litAt = -9;
  double _outAt = -9;
  AfterHoursBurst? _burst;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _scheduleRound() {
    _timer?.cancel();
    setState(() {
      _phase = _Phase.waiting;
      _message = 'Hold...';
    });
    final delay = 1300 + Random().nextInt(2200);
    _timer = Timer(Duration(milliseconds: delay), () {
      if (!mounted) return;
      _readyAt = DateTime.now();
      setState(() {
        _phase = _Phase.ready;
        _message = 'TAP!';
        _litAt = _time.value;
      });
      // A missed flash counts as [_slowMs], so one look away can't drag the average out to
      // seconds (Ritesh, 11 Dec 2026: "9802 ms average reaction").
      _timer = Timer(const Duration(milliseconds: _slowMs), () {
        if (mounted && _phase == _Phase.ready) _finishRound(_slowMs, label: 'Too slow');
      });
    });
  }

  /// The slowest a flash counts as: missed, or tapped later than this.
  static const _slowMs = 1000;

  void _start() {
    _timer?.cancel();
    setState(() {
      _round = 1;
      _reactionTimes.clear();
    });
    _scheduleRound();
  }

  void _finishRound(int reactionMs, {String? label}) {
    _timer?.cancel();
    _reactionTimes.add(reactionMs);
    _outAt = _time.value;
    if (label == null) {
      HapticFeedback.lightImpact();
      _burst = AfterHoursBurst(at: Offset.zero, born: _time.value, color: AfterHours.violet, size: 2.4);
    }

    if (_round == _totalRounds) {
      final avg = _reactionTimes.reduce((a, b) => a + b) ~/ _reactionTimes.length;
      final score = (1200 - avg).clamp(100, 9999);
      setState(() {
        _phase = _Phase.result;
        _message = 'Run complete';
      });
      widget.onFinish(arcadeAura('aura-flash-tap', score));
      return;
    }

    // Between flashes nothing counts: a second tap on the same flash used to be timed again.
    setState(() {
      _phase = _Phase.rest;
      _message = label ?? '$reactionMs ms';
    });
    _timer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() => _round++);
      _scheduleRound();
    });
  }

  void _handleTap() {
    if (_phase == _Phase.waiting) {
      _timer?.cancel();
      setState(() => _message = 'Too soon');
      _timer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) _scheduleRound();
      });
      return;
    }
    if (_phase == _Phase.ready && _readyAt != null) {
      _finishRound(DateTime.now().difference(_readyAt!).inMilliseconds);
    }
  }

  int get _finalScore {
    if (_reactionTimes.isEmpty) return 0;
    final avg = _reactionTimes.reduce((a, b) => a + b) ~/ _reactionTimes.length;
    return (1200 - avg).clamp(100, 9999);
  }

  int get _avgMs {
    if (_reactionTimes.isEmpty) return 0;
    return _reactionTimes.reduce((a, b) => a + b) ~/ _reactionTimes.length;
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _phase == _Phase.waiting || _phase == _Phase.ready;
    final canStart = _phase == _Phase.intro || _phase == _Phase.result;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AfterHours.overlay,
      child: Scaffold(
      backgroundColor: AfterHours.page,
      body: CustomPaint(
        painter: _FlashPainter(
          time: _time,
          lit: _phase == _Phase.ready,
          litAt: _litAt,
          outAt: _outAt,
          burst: _burst,
          idle: canStart,
          still: popReduceMotion(context),
        ),
        child: RepaintBoundary(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                children: [
                  AfterHoursBar(
                    status: _phase == _Phase.intro ? 'REACTION' : 'ROUND $_round / $_totalRounds',
                    bestScore: widget.bestScore,
                    onBack: widget.onBack,
                  ),
                  const SizedBox(height: 8),
                  _RoundDots(times: _reactionTimes, total: _totalRounds),

                  // The whole middle of the screen takes the tap, not just the bolt: a tap beside it
                  // used to do nothing while the clock ran on (a tester, 11 Dec 2026: 9.8 s average).
                  // Full width too (phone test, 14 Dec 2026).
                  Expanded(
                    child: GestureDetector(
                      key: const Key('flash-area'),
                      behavior: HitTestBehavior.opaque,
                      // On touch, not on release: the reaction is what is timed.
                      onTapDown: isPlaying ? (_) => _handleTap() : null,
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          children: [
                            const SizedBox(height: 18),
                            Text('Aura Flash Tap', textAlign: TextAlign.center, style: AfterHours.title.copyWith(fontSize: 32)),
                            const SizedBox(height: 6),
                            Text(
                              _message,
                              style: TextStyle(
                                color: _phase == _Phase.ready ? AfterHours.ink : AfterHours.mute,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'SpaceGrotesk',
                              ),
                            ),
                            const Spacer(),
                            if (_phase == _Phase.intro) ...[
                              const Text('HOW TO PLAY', style: AfterHours.label),
                              const SizedBox(height: 6),
                              const Text(
                                'Tap only when the bolt lights up. Five flashes. Fastest average wins.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AfterHours.ink, fontSize: 15, height: 1.45, fontFamily: 'SpaceGrotesk'),
                              ),
                            ],
                            if (_phase == _Phase.result) ...[
                              const Text('AURA SCORE', style: AfterHours.label),
                              Text(
                                '${arcadeAura('aura-flash-tap', _finalScore)} / 100',
                                style: AfterHours.title.copyWith(fontSize: 50, wordSpacing: 9),
                              ),
                              Text(
                                '$_avgMs ms average reaction',
                                style: const TextStyle(color: AfterHours.mute, fontSize: 15, fontFamily: 'SpaceGrotesk'),
                              ),
                            ],
                            const SizedBox(height: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                  AfterHoursButton(
                    label: _phase == _Phase.result ? 'PLAY AGAIN' : 'START RUN',
                    visible: canStart,
                    onTap: _start,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

/// The five flashes: one bar each, filled by how fast the tap was.
class _RoundDots extends StatelessWidget {
  final List<int> times;
  final int total;
  const _RoundDots({required this.times, required this.total});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < total; i++)
        Expanded(
          child: Container(
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(color: AfterHours.line, borderRadius: BorderRadius.circular(3)),
            child: i < times.length
                ? FractionallySizedBox(
                    widthFactor: ((1000 - times[i]) / 800).clamp(.08, 1),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [AfterHours.magenta, AfterHours.violet, AfterHours.blue]),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  )
                : null,
          ),
        ),
    ],
  );
}

/// The metal bolt in its ring: cold steel while you wait, charged the moment you may tap.
class _FlashPainter extends CustomPainter {
  final ValueNotifier<double> time;
  final bool lit;
  final double litAt;
  final double outAt;
  final AfterHoursBurst? burst;
  final bool idle;
  final bool still;
  _FlashPainter({
    required this.time,
    required this.lit,
    required this.litAt,
    required this.outAt,
    required this.burst,
    required this.idle,
    required this.still,
  }) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final move = still ? 0.0 : t;
    // Full light at once, so the picture never costs anyone reaction time; then it breathes.
    final power = idle ? .55 : lit ? .9 + .1 * cos((t - litAt) * 14) : (1 - (t - outAt) / .35).clamp(0.0, 1.0);
    final c = Offset(size.width / 2, size.height * .46);
    final r = min(size.width * .36, size.height * .2);
    AfterHours.paintBackdrop(canvas, size, move, glow: power * 1.6);
    AfterHours.paintGlow(canvas, c, r * (1.5 + .6 * power), AfterHours.violet, .15 + .85 * power);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xE6050308));
    AfterHours.paintRing(canvas, c, r, r * .13, move * .35, lit: power);
    AfterHours.paintGlow(canvas, c, r * .95, AfterHours.magenta, power * 1.1);
    final kick = lit && !still ? .12 * exp(-(t - litAt) * 9) : 0.0;
    AfterHours.paintBolt(
      canvas,
      c,
      r * (.86 + kick),
      lit: power,
      // The shine only crosses it between runs: while waiting it would look like the flash.
      sheen: idle && !still ? (t % 3.2) / .8 : -1,
    );
    if (burst case final b? when !still) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      b.paint(canvas, t);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FlashPainter old) => true;
}
