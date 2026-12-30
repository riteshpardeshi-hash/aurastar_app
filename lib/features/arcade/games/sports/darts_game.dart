import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../../arcade_scoring.dart';
import '../../widgets/arcade_game_shell.dart';
import 'sports_common.dart';

/// Darts: 9 darts. The aim drifts in a loop like a shaky hand; tap to throw at that moment.
/// A real board: 1–20 round the edge, the outer ring doubles, the inner ring triples
/// (T20 = 60), the bull is 25 and the bullseye 50. A little shakier with every dart.
class DartsGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;

  const DartsGame({super.key, required this.bestScore, required this.onBack, required this.onFinish});

  @override
  State<DartsGame> createState() => _DartsGameState();
}

/// The numbers round a dartboard, clockwise from the top.
const kDartboardOrder = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5];

/// The score and its label for a dart [offset] from the centre of a board of [radius].
(int, String) dartScore(Offset offset, double radius) {
  final d = offset.distance;
  if (d <= radius * .04) return (50, 'BULLSEYE');
  if (d <= radius * .1) return (25, 'BULL');
  if (d > radius) return (0, 'MISS');
  final degrees = (atan2(offset.dx, -offset.dy) * 180 / pi + 360 + 9) % 360;
  final n = kDartboardOrder[degrees ~/ 18];
  if (d > radius * .92) return (n * 2, 'D$n');
  if (d > radius * .55 && d < radius * .63) return (n * 3, 'T$n');
  return (n, '$n');
}

class _DartsGameState extends State<DartsGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'darts';
  static const darts = 9, radius = 150.0;

  ArcadePhase _phase = ArcadePhase.intro;
  int _thrown = 0, _total = 0;
  double _wobble = 0, _sinceThrow = 1;
  double? _endIn, _clearIn;
  final List<Offset> _stuck = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  Offset get _centre => Offset(VBoard.width / 2, _vb.height * .38);

  Offset get _aim {
    final k = 1 + _thrown * .08, t = _wobble;
    return _centre + Offset(sin(t * 1.3) * 90 * k + sin(t * 3.7) * 10, sin(t * 1.9 + 1) * 105 * k + cos(t * 2.9) * 8);
  }

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _thrown = _total = 0;
      _wobble = 0;
      _sinceThrow = 1;
      _endIn = _clearIn = null;
      _stuck.clear();
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() => _phase = ArcadePhase.result);
    widget.onFinish(arcadeAura(id, _total));
  }

  void _throw() {
    // A short pause between darts, so tapping fast throws at no better a moment.
    if (_phase != ArcadePhase.playing || _thrown >= darts || _sinceThrow < .35) return;
    final at = _aim;
    final (points, label) = dartScore(at - _centre, radius);
    _total += points;
    _stuck.add(at);
    _thrown++;
    _sinceThrow = 0;
    _floats.add(WemeFloat(points > 0 ? '$label · $points' : label, at - const Offset(0, 30), points >= 50 ? AfterHours.gold : Colors.white));
    if (_thrown >= darts) {
      _endIn = .9;
    } else if (_thrown % 3 == 0) {
      _clearIn = .8;
    }
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _wobble += dt;
    _sinceThrow += dt;
    if (_clearIn != null) {
      _clearIn = _clearIn! - dt;
      if (_clearIn! <= 0) {
        _clearIn = null;
        _stuck.clear();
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
      title: 'Darts',
      eyebrow: 'TIMING',
      howTo:
          '9 darts. Your aim drifts in a loop like a shaky hand: tap to throw when it\'s where you want. The thin outer ring doubles, the inner ring triples (T20 = 60), the bull is 25, the bullseye 50.',
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'DART ${min(darts, _thrown + 1)}/$darts  ·  $score',
      message: _phase == ArcadePhase.playing ? 'Tap to throw · aim for the treble 20' : 'One hundred and eighty!',
      score: score,
      resultLine: '$_total points from $_thrown darts',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        boardKey: const Key('darts-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: (_) => _throw(),
        painter: _DartsPainter(this),
      ),
    );
  }
}

class _DartsPainter extends VBoardPainter {
  final _DartsGameState s;
  _DartsPainter(this.s) : super(repaint: s.frame);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    const r = _DartsGameState.radius;
    final c = s._centre;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = AfterHours.page);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCircle(center: c, radius: r + 40), const Radius.circular(30)), Paint()..color = AfterHours.panel);
    for (var i = 0; i < 20; i++) {
      final a0 = (i * 18 - 9 - 90) * pi / 180, sweep = pi / 10, dark = i.isEven;
      void ring(double r0, double r1, Color colour) {
        final path = Path()
          ..arcTo(Rect.fromCircle(center: c, radius: r1), a0, sweep, true)
          ..arcTo(Rect.fromCircle(center: c, radius: r0), a0 + sweep, -sweep, false)
          ..close();
        canvas.drawPath(path, Paint()..color = colour);
      }

      const cream = AfterHours.silver, black = AfterHours.gun, red = AfterHours.magenta, green = AfterHours.violet;
      ring(r * .1, r * .55, dark ? black : cream);
      ring(r * .55, r * .63, dark ? red : green);
      ring(r * .63, r * .92, dark ? black : cream);
      ring(r * .92, r, dark ? red : green);
      final mid = a0 + sweep / 2;
      sportsLabel(canvas, '${kDartboardOrder[i]}', c + Offset(cos(mid), sin(mid)) * (r + 18), Colors.white, size: 13);
    }
    canvas.drawCircle(c, r * .1, Paint()..color = AfterHours.violet);
    canvas.drawCircle(c, r * .04, Paint()..color = AfterHours.magenta);
    for (final d in s._stuck) {
      limb(canvas, d, d + const Offset(12, 18), const Color(0xFFDDDDDD), 3);
      canvas.drawPath(
        Path()..moveTo(d.dx + 10, d.dy + 16)..lineTo(d.dx + 20, d.dy + 20)..lineTo(d.dx + 14, d.dy + 26)..close(),
        Paint()..color = AfterHours.magenta,
      );
    }
    if (s._phase == ArcadePhase.playing && s._thrown < _DartsGameState.darts) {
      final a = s._aim;
      // Dark under light, or it is lost on the silver segments.
      for (final (colour, width) in [(AfterHours.page, 7.0), (AfterHours.ice, 3.0)]) {
        final sight = Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = width;
        canvas.drawCircle(a, 12, sight);
        canvas.drawLine(a - const Offset(20, 0), a + const Offset(20, 0), sight);
        canvas.drawLine(a - const Offset(0, 20), a + const Offset(0, 20), sight);
      }
    }
    sportsText(canvas, '${s._total}', Offset(w / 2, h - 80), 40, AfterHours.gold);
    sportsLabel(canvas, 'POINTS', Offset(w / 2, h - 50), AfterHours.mute, size: 12);
    paintFloats(canvas, s._floats);
  }
}
