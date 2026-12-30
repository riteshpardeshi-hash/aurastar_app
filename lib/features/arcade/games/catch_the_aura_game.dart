import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../after_hours/after_hours.dart';
import '../arcade_scoring.dart';
import '../pop/pop_widgets.dart' show popReduceMotion;

enum _Phase { intro, playing, result }

class CatchTheAuraGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;

  const CatchTheAuraGame({
    super.key,
    required this.bestScore,
    required this.onBack,
    required this.onFinish,
  });

  @override
  State<CatchTheAuraGame> createState() => _CatchTheAuraGameState();
}

class _CatchTheAuraGameState extends State<CatchTheAuraGame>
    with SingleTickerProviderStateMixin {
  static const _gameSeconds = 20;
  static const _orbSize = 72.0;
  static const _pad = 12.0;

  _Phase _phase = _Phase.intro;
  int _timeLeft = _gameSeconds;
  int _score = 0;
  int _combo = 0;
  int _bestCombo = 0;
  int _hits = 0;
  int _misses = 0;
  int _wrongTaps = 0;
  Size _boardSize = Size.zero;
  Offset _orbPos = const Offset(30, 30);

  Timer? _countdown;
  Timer? _orbTimer;

  /// Seconds since the game opened: everything drawn moves by it.
  final _time = ValueNotifier<double>(0);
  late final _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);

  /// When the aura on the board appeared, and how long it stays, on [_time].
  double _orbBorn = 0;
  double _orbLife = 1;
  final _bursts = <AfterHoursBurst>[];

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _orbTimer?.cancel();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _addBurst(Offset at, Color color, String text, {double size = 1}) {
    _bursts
      ..removeWhere((b) => _time.value - b.born > AfterHoursBurst.life)
      ..add(AfterHoursBurst(at: at, born: _time.value, color: color, text: text, size: size));
  }

  void _moveOrb() {
    if (_boardSize.width == 0 || _boardSize.height == 0) return;
    final maxX =
        (_boardSize.width - _orbSize - _pad).clamp(_pad, double.infinity);
    final maxY =
        (_boardSize.height - _orbSize - _pad).clamp(_pad, double.infinity);
    setState(() {
      _orbPos = Offset(
        _pad + Random().nextDouble() * (maxX - _pad),
        _pad + Random().nextDouble() * (maxY - _pad),
      );
    });
  }

  void _scheduleOrb() {
    _orbTimer?.cancel();
    final windowMs = (950 - _hits * 22).clamp(470, 950);
    _orbBorn = _time.value;
    _orbLife = windowMs / 1000;
    _orbTimer = Timer(Duration(milliseconds: windowMs), () {
      if (_phase != _Phase.playing || !mounted) return;
      setState(() {
        _combo = 0;
        _misses++;
      });
      _moveOrb();
      _scheduleOrb();
    });
  }

  void _start() {
    _countdown?.cancel();
    _orbTimer?.cancel();
    setState(() {
      _phase = _Phase.playing;
      _score = 0;
      _combo = 0;
      _bestCombo = 0;
      _hits = 0;
      _misses = 0;
      _wrongTaps = 0;
      _timeLeft = _gameSeconds;
    });

    var remaining = _gameSeconds;
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      remaining--;
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _timeLeft = remaining);
      if (remaining <= 0) {
        t.cancel();
        _finish();
      }
    });

    // Board is already visible during intro, so _boardSize is already set.
    _moveOrb();
    _scheduleOrb();
  }

  void _finish() {
    _countdown?.cancel();
    _orbTimer?.cancel();
    setState(() => _phase = _Phase.result);
    widget.onFinish(arcadeAura('catch-the-aura', _score));
  }

  void _catchOrb() {
    if (_phase != _Phase.playing) return;
    _orbTimer?.cancel();
    final nextCombo = _combo + 1;
    final points = 10 + (nextCombo - 1).clamp(0, 10) * 2;
    HapticFeedback.lightImpact();
    _addBurst(
      _orbPos + const Offset(_orbSize / 2, _orbSize / 2),
      Color.lerp(AfterHours.violet, AfterHours.magenta, (nextCombo / 10).clamp(0, 1))!,
      arcadeChange('catch-the-aura', _score, _score + points),
    );
    setState(() {
      _combo = nextCombo;
      _score += points;
      _bestCombo = nextCombo > _bestCombo ? nextCombo : _bestCombo;
      _hits++;
    });
    _moveOrb();
    _scheduleOrb();
  }

  /// Every tap on the board lands here: on the orb it catches it, anywhere else it costs 5 and
  /// ends the combo, so tapping all over the board doesn't catch orbs for free.
  void _tapBoard(Offset at) {
    if (_phase != _Phase.playing) return;
    final centre = _orbPos + const Offset(_orbSize / 2, _orbSize / 2);
    if ((at - centre).distance <= _orbSize / 2 + 6) {
      _catchOrb();
      return;
    }
    _addBurst(at, AfterHours.bad, arcadeChange('catch-the-aura', _score, _score - 5), size: .5);
    setState(() {
      _combo = 0;
      _score -= 5;
      _wrongTaps++;
    });
  }

  int get _accuracy {
    final total = _hits + _misses;
    return total == 0 ? 0 : (_hits * 100 ~/ total);
  }

  @override
  Widget build(BuildContext context) {
    final still = popReduceMotion(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AfterHours.overlay,
      child: Scaffold(
      backgroundColor: AfterHours.page,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            children: [
              AfterHoursBar(status: 'PRECISION', bestScore: widget.bestScore, onBack: widget.onBack),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Catch the Aura', style: AfterHours.title.copyWith(fontSize: 30)),
                        const Text(
                          'Catch it before it fades.',
                          style: TextStyle(color: AfterHours.mute, fontSize: 14, fontFamily: 'SpaceGrotesk'),
                        ),
                      ],
                    ),
                  ),
                  _TimeRing(left: _timeLeft, total: _gameSeconds),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _stat('SCORE', '${arcadeAura('catch-the-aura', _score)}'),
                  // Once the run is over the combo has ended; show the best one (Suhani, 11 Dec).
                  _phase == _Phase.result
                      ? _stat('BEST COMBO', 'x$_bestCombo', align: CrossAxisAlignment.end)
                      : _stat('COMBO', 'x$_combo', align: CrossAxisAlignment.end),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    final size = Size(constraints.maxWidth, constraints.maxHeight);
                    if (_boardSize != size) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() => _boardSize = size);
                      });
                    }
                    return Container(
                      clipBehavior: Clip.antiAlias,
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AfterHours.line, width: 1.5),
                      ),
                      decoration: BoxDecoration(color: AfterHours.page, borderRadius: BorderRadius.circular(28)),
                      child: GestureDetector(
                        key: const Key('catch-board'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _tapBoard(d.localPosition),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _BoardPainter(
                              time: _time,
                              orb: _phase == _Phase.playing && _boardSize.width > 0
                                  ? _orbPos + const Offset(_orbSize / 2, _orbSize / 2)
                                  : null,
                              orbSize: _orbSize,
                              born: _orbBorn,
                              life: _orbLife,
                              combo: _combo,
                              bursts: _bursts,
                              showcase: _phase == _Phase.intro,
                              still: still,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (_words() case final words?) words,
                                // Where the aura is (it is painted, not a widget).
                                if (_phase == _Phase.playing)
                                  Positioned(
                                    key: const Key('catch-orb'),
                                    left: _orbPos.dx,
                                    top: _orbPos.dy,
                                    child: const SizedBox.square(dimension: _orbSize),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              AfterHoursButton(
                label: _phase == _Phase.result ? 'PLAY AGAIN' : 'START RUN',
                visible: _phase != _Phase.playing,
                onTap: _start,
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  /// How to play before a run, the score after it, nothing while playing.
  Widget? _words() {
    const body = TextStyle(color: AfterHours.ink, fontSize: 15, height: 1.45, fontFamily: 'SpaceGrotesk');
    return switch (_phase) {
      _Phase.playing => null,
      // Both scroll on a small phone.
      _Phase.intro => Align(
        alignment: Alignment.bottomCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('HOW TO PLAY', style: AfterHours.label),
              const SizedBox(height: 6),
              Text('Follow the glow', textAlign: TextAlign.center, style: AfterHours.title.copyWith(fontSize: 26)),
              const SizedBox(height: 6),
              const Text(
                'Tap each aura before its ring runs out. Build a combo for bonus points. It speeds up as you do.',
                textAlign: TextAlign.center,
                style: body,
              ),
            ],
          ),
        ),
      ),
      _Phase.result => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('RUN COMPLETE', style: AfterHours.label),
              Text(
                '${arcadeAura('catch-the-aura', _score)} / 100',
                style: AfterHours.title.copyWith(fontSize: 54, wordSpacing: 10),
              ),
              Text(
                '$_hits caught · $_accuracy% accuracy · $_wrongTaps off-target · best combo x$_bestCombo',
                textAlign: TextAlign.center,
                style: body.copyWith(color: AfterHours.mute),
              ),
            ],
          ),
        ),
      ),
    };
  }

  Widget _stat(String label, String value, {CrossAxisAlignment align = CrossAxisAlignment.start}) => Column(
    crossAxisAlignment: align,
    children: [
      Text(label, style: AfterHours.label),
      Text(value, style: AfterHours.title.copyWith(fontSize: 26)),
    ],
  );
}

/// The seconds left, in a ring that empties.
class _TimeRing extends StatelessWidget {
  final int left;
  final int total;
  const _TimeRing({required this.left, required this.total});

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$left seconds left',
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: 58,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: left / total,
            strokeWidth: 5,
            strokeCap: StrokeCap.round,
            backgroundColor: AfterHours.line,
            color: left <= 5 ? AfterHours.bad : AfterHours.violet,
          ),
          Center(child: Text('$left', style: AfterHours.title.copyWith(fontSize: 22))),
        ],
      ),
    ),
  );
}

/// The board: beams that brighten with the combo, the metal target with the ring of time it has
/// left, and the bursts.
class _BoardPainter extends CustomPainter {
  final ValueNotifier<double> time;
  final Offset? orb;
  final double orbSize;
  final double born;
  final double life;
  final int combo;
  final List<AfterHoursBurst> bursts;
  final bool showcase;
  final bool still;
  _BoardPainter({
    required this.time,
    required this.orb,
    required this.orbSize,
    required this.born,
    required this.life,
    required this.combo,
    required this.bursts,
    required this.showcase,
    required this.still,
  }) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final move = still ? 0.0 : t;
    final heat = (combo / 12).clamp(0.0, 1.0);
    AfterHours.paintBackdrop(canvas, size, move, glow: heat);
    if (showcase) {
      final c = Offset(size.width / 2, size.height * .32);
      final r = min(size.width, size.height) * .24;
      AfterHours.paintGlow(canvas, c, r * 1.6, AfterHours.violet, .6);
      AfterHours.paintTarget(canvas, c, r, move, lit: .5);
    }
    if (orb case final c?) {
      final age = t - born;
      final left = (1 - age / life).clamp(0.0, 1.0);
      final r = orbSize / 2 * (still ? 1 : .6 + .4 * Curves.easeOutBack.transform((age / .16).clamp(0, 1)));
      AfterHours.paintGlow(canvas, c, r * 1.9, Color.lerp(AfterHours.violet, AfterHours.magenta, heat)!, .85);
      AfterHours.paintTarget(canvas, c, r, move * 3, lit: .4 + .6 * heat);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r + 7),
        -pi / 2,
        pi * 2 * left,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4
          ..color = left < .3 ? AfterHours.bad : Colors.white,
      );
    }
    for (final b in bursts) {
      b.paint(canvas, t);
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
