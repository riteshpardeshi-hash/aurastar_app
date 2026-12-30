import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'weme_common.dart';

/// WeMe Half for You, Half for Me: a knife sweeps across a chip; tap to cut it. A perfect 50/50
/// scores 10 and every percent off costs points, so the ten chips add up to the score out of
/// 100. Each chip's knife is faster.
class HalfHalfGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const HalfHalfGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<HalfHalfGame> createState() => _HalfHalfGameState();
}

/// The points for one cut that leaves [leftPercent] on the left: 10 for a perfect half, down to 0.
int halfHalfPoints(double leftPercent) => max(0, (10 - (50 - leftPercent).abs() * .8).round());

class _HalfHalfGameState extends State<HalfHalfGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'weme-half-half';
  static const chips = 10;

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _knife = -1, _dir = 1, _speed = 1.2, _pause = 0; // knife −1 … 1 across the chip
  double? _lastCut;
  int _points = 0;
  final List<double> _cuts = [];
  final List<WemeFloat> _floats = [];
  Size _board = Size.zero;

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _points = 0;
      _cuts.clear();
      _lastCut = null;
      _pause = 0;
      _knife = -1;
      _dir = 1;
      _speed = 1.2;
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _points));
  }

  void _cut() {
    if (_phase != ArcadePhase.playing || _pause > 0) return;
    final left = ((_knife + 1) / 2 * 100).clamp(0.0, 100.0);
    final got = halfHalfPoints(left);
    setState(() {
      _points += got;
      _cuts.add(left);
      _lastCut = left;
      _pause = 1.1;
      _floats.add(WemeFloat(got == 10 ? 'PERFECT! +10' : '+$got', Offset(_board.width / 2, _board.height * .18),
          got == 10 ? AfterHours.good : (got > 5 ? AfterHours.silver : AfterHours.bad)));
    });
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing) return;
    for (final f in _floats) {
      f.age += dt;
    }
    _floats.removeWhere((f) => f.age > .9);
    if (_pause > 0) {
      _pause -= dt;
      if (_pause <= 0) {
        _lastCut = null;
        if (_cuts.length >= chips) return _finish();
        _speed = 1.2 + _cuts.length * .2;
        _knife = _rng.nextBool() ? -1 : 1;
        _dir = -_knife;
      }
    } else {
      _knife += _dir * _speed * dt;
      if (_knife > 1) {
        _knife = 1;
        _dir = -1;
      } else if (_knife < -1) {
        _knife = -1;
        _dir = 1;
      }
    }
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final perfect = _cuts.where((c) => (50 - c).abs() < 1.5).length;
    return ArcadeGameShell(
      title: 'Half for You, Half for Me',
      eyebrow: 'WEME · PRECISION',
      howTo: 'A knife sweeps across the chip. Tap to cut. A perfect 50/50 scores 10; every percent off costs points. Ten chips, each faster.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'CHIP ${min(chips, _cuts.length + 1)} / $chips  ·  ${arcadeAura(id, _points)}',
      message: _lastCut != null ? 'You ${_lastCut!.round()}% · Me ${100 - _lastCut!.round()}%' : 'Cut it in half',
      score: arcadeAura(id, _points),
      resultLine: '$perfect perfect cuts out of $chips',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          _board = box.biggest;
          return GestureDetector(
            key: const Key('weme-half-board'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _cut(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: RepaintBoundary(child: CustomPaint(size: box.biggest, painter: _HalfPainter(this))),
            ),
          );
        },
      ),
    );
  }
}

class _HalfPainter extends CustomPainter {
  final _HalfHalfGameState s;
  _HalfPainter(this.s) : super(repaint: s.frame);

  @override
  void paint(Canvas canvas, Size size) {
    paintSunburst(canvas, size, WemeColors.peach, s.clock);
    final r = min(size.width * .3, 110.0);
    final c = Offset(size.width / 2, size.height * .48);
    if (s._lastCut != null) {
      final x = c.dx - r + s._lastCut! / 100 * 2 * r;
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, x, size.height));
      paintWemeChip(canvas, c - const Offset(18, 0), r, flavour: WemeFlavour.mirchi);
      canvas.restore();
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(x, 0, size.width, size.height));
      paintWemeChip(canvas, c + const Offset(18, 0), r, flavour: WemeFlavour.mirchi);
      canvas.restore();
      paintCentredText(canvas, 'YOU ${s._lastCut!.round()}%  |  ME ${100 - s._lastCut!.round()}%', c + Offset(0, r + 42),
          const TextStyle(color: AfterHours.silver, fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4.8));
    } else {
      paintWemeChip(canvas, c, r, flavour: WemeFlavour.mirchi);
      for (var y = c.dy - r - 10; y < c.dy + r + 10; y += 14) {
        // Dark on the chip, light on the dark round it.
        final onChip = (y + 3 - c.dy).abs() < r * .8;
        canvas.drawLine(
          Offset(c.dx, y),
          Offset(c.dx, y + 6),
          Paint()
            ..color = onChip ? const Color(0x991D1A17) : AfterHours.silver.withValues(alpha: .5)
            ..strokeWidth = 2,
        );
      }
      if (s._phase == ArcadePhase.playing) {
        final kx = c.dx + s._knife * r;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(kx - 5, c.dy - r - 60, 10, r * 2 + 80), const Radius.circular(4)),
            Paint()..color = const Color(0xFFC9CED6));
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(kx - 9, c.dy - r - 110, 18, 54), const Radius.circular(8)),
            Paint()..color = AfterHours.silver);
      }
    }
    for (var i = 0; i < _HalfHalfGameState.chips; i++) {
      final done = i < s._cuts.length;
      final perfect = done && (50 - s._cuts[i]).abs() < 1.5;
      canvas.drawCircle(Offset(size.width / 2 - 108 + i * 24, size.height - 28), 7,
          Paint()..color = done ? (perfect ? AfterHours.good : AfterHours.silver) : Colors.white.withValues(alpha: .25));
    }
    paintFloats(canvas, s._floats);
  }

  @override
  bool shouldRepaint(_HalfPainter old) => true;
}
