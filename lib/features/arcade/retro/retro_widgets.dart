import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/arcade_progress_service.dart';
import 'pixel_font.dart';
import 'retro_palette.dart';

void _px(Canvas c, num x, num y, num w, num h, Color color) =>
    c.drawRect(Rect.fromLTWH(x.floorToDouble(), y.floorToDouble(), w.toDouble(), h.toDouble()), Paint()..color = color..isAntiAlias = false);

/// A 16×16 pixel sprite (coin or flame) driven by the arcade clock.
class PixelSprite extends StatelessWidget {
  final bool flame;
  final ValueListenable<double> time;
  final double size;
  const PixelSprite.coin({super.key, required this.time, this.size = 20}) : flame = false;
  const PixelSprite.flame({super.key, required this.time, this.size = 20}) : flame = true;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _SpritePainter(flame, time));
}

class _SpritePainter extends CustomPainter {
  final bool flame;
  final ValueListenable<double> time;
  _SpritePainter(this.flame, this.time) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16, size.height / 16);
    final t = time.value;
    if (!flame) {
      // A coin turning: its width follows a cosine.
      final w = (math.cos(t * 3)).abs() * 6 + 1;
      _px(canvas, 8 - w, 2, w * 2, 12, const Color(0xFFC77A06));
      _px(canvas, 8 - w + 1, 3, math.max(1, w * 2 - 2), 10, SynthPalette.amber);
      if (w > 3) _px(canvas, 7, 5, 2, 6, const Color(0xFFC77A06));
    } else {
      // A flame flickering left and right.
      final f = (t * 8).floor() % 3;
      const rows = [(6, 2, 3), (5, 4, 5), (4, 6, 7), (3, 8, 9), (3, 10, 9), (4, 12, 7)];
      for (var i = 0; i < rows.length; i++) {
        final (x, y, w) = rows[i];
        final c = i < 2 ? SynthPalette.ice : i < 4 ? SynthPalette.magenta : SynthPalette.purple;
        _px(canvas, x + (i < 2 ? f - 1 : 0), y, w, 2, c);
      }
      _px(canvas, 6, 9, 4, 4, SynthPalette.ice);
    }
  }

  @override
  bool shouldRepaint(_SpritePainter old) => old.flame != flame || old.time != time;
}

/// Ten chunky segments, [value] of [max] lit, like an old arcade energy meter.
class SegmentBar extends StatelessWidget {
  final num value;
  final num max;
  final Color color;
  const SegmentBar({super.key, required this.value, required this.max, required this.color});

  @override
  Widget build(BuildContext context) {
    final lit = max <= 0 ? 0 : (value / max * 10).round().clamp(0, 10);
    return Row(
      children: [
        for (var i = 0; i < 10; i++)
          Expanded(
            child: Container(
              height: 8,
              margin: EdgeInsets.only(right: i < 9 ? 2 : 0),
              decoration: BoxDecoration(
                color: i < lit ? color : SynthPalette.surface,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
      ],
    );
  }
}

/// The marquee's row of chasing bulbs.
class MarqueeBulbs extends StatelessWidget {
  final ValueListenable<double> time;
  const MarqueeBulbs({super.key, required this.time});

  @override
  Widget build(BuildContext context) => SizedBox(height: 6, child: CustomPaint(painter: _BulbsPainter(time), size: Size.infinite));
}

class _BulbsPainter extends CustomPainter {
  final ValueListenable<double> time;
  _BulbsPainter(this.time) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    const n = 17;
    final phase = (time.value * 2).floor() % 2;
    final step = (size.width - 6) / (n - 1);
    for (var i = 0; i < n; i++) {
      final on = i % 2 == phase;
      final r = Rect.fromLTWH(i * step, 0, 6, 6);
      if (on) {
        canvas.drawRect(r.inflate(2), Paint()..color = SynthPalette.cyan.withValues(alpha: .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      }
      canvas.drawRect(r, Paint()..color = on ? SynthPalette.cyan : SynthPalette.cyan.withValues(alpha: .18));
    }
  }

  @override
  bool shouldRepaint(_BulbsPainter old) => old.time != time;
}

/// The striped synthwave sun behind the marquee title.
class SynthSun extends StatelessWidget {
  final double size;
  const SynthSun({super.key, this.size = 150});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _SunPainter());
}

class _SunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    canvas.drawOval(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [SynthPalette.amber, SynthPalette.magenta],
          stops: [0, .7],
        ).createShader(rect),
    );
    // Cut the classic stripes out of the lower half, thicker towards the bottom.
    final clear = Paint()..blendMode = BlendMode.clear;
    var y = size.height * .45, gap = 2.0;
    while (y < size.height) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, gap), clear);
      y += gap + 7;
      gap += 1.2;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SunPainter old) => false;
}

/// The day's four quests, worked out from today's progress on the phone.
class ArcadeQuest {
  final String label;
  final bool done;
  const ArcadeQuest(this.label, this.done);
}

List<ArcadeQuest> arcadeQuestsFor(ArcadeProgress p) {
  final played = p.completedToday.length;
  return [
    ArcadeQuest('Play any game', played >= 1),
    ArcadeQuest('Play 3 games ${math.min(3, played)}/3', played >= 3),
    ArcadeQuest('Beat one of your bests', p.beatBestToday),
    ArcadeQuest('Try a new game', p.firstPlaysToday.isNotEmpty),
  ];
}

/// The Quest Road: a tiny pixel map where a hero walks one node per quest done and the
/// daily chest opens at four. [hero] is the (animated) number of quests done.
class QuestRoadPainter extends CustomPainter {
  final double hero;
  final int done;
  final ValueListenable<double> time;
  QuestRoadPainter({required this.hero, required this.done, required this.time}) : super(repaint: time);

  static const w = 96.0, h = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / w, size.height / h);
    final t = time.value;
    _px(canvas, 0, 0, w, h, const Color(0xFF0A0418));
    for (var i = 0; i < 14; i++) {
      _px(canvas, (i * 13 + (t * 2).floor()) % w, 2 + (i * 7) % 8, 1, 1, i % 3 == 0 ? SynthPalette.line : SynthPalette.surface);
    }
    _px(canvas, 0, 22, w, 8, const Color(0xFF1A0A2E));
    for (var x = 0.0; x < w; x += 4) {
      _px(canvas, x, 21, 2, 1, const Color(0xFF1A0A2E));
    }
    const nodes = [10.0, 30.0, 50.0, 70.0];
    const chestX = 86.0;
    for (var x = 10.0; x < chestX; x += 3) {
      _px(canvas, x, 19, 2, 1, SynthPalette.line);
    }
    final ink = Paint()..isAntiAlias = false;
    for (var i = 0; i < 4; i++) {
      final ok = i < done, x = nodes[i];
      _px(canvas, x - 2, 16, 5, 5, ok ? SynthPalette.green : SynthPalette.line);
      _px(canvas, x - 1, 17, 3, 3, ok ? const Color(0xFF03170E) : SynthPalette.panel);
      if (ok) {
        _px(canvas, x - 1, 18, 1, 1, SynthPalette.green);
        _px(canvas, x, 19, 1, 1, SynthPalette.green);
        _px(canvas, x + 1, 17, 1, 1, SynthPalette.green);
      } else {
        paintPixelText(canvas, '${i + 1}', Offset(x - 1, 17), ink..color = SynthPalette.mute);
      }
    }
    // The chest: closed until all four are done, then open with sparkles.
    final open = done >= 4;
    final bob = open ? (math.sin(t * 6)).roundToDouble() : 0.0;
    _px(canvas, chestX - 5, 14, 11, 7, const Color(0xFF6B3A00));
    _px(canvas, chestX - 5, 14, 11, 1, SynthPalette.amber);
    _px(canvas, chestX - 1, 16, 3, 3, SynthPalette.amber);
    if (open) {
      _px(canvas, chestX - 5, 9 + bob, 11, 4, const Color(0xFFA35A17));
      _px(canvas, chestX - 5, 9 + bob, 11, 1, SynthPalette.amber);
      for (var i = 0; i < 6; i++) {
        final a = t * 3 + i;
        _px(canvas, chestX + math.cos(a) * 7, 8 + math.sin(a) * 5, 1, 1, [SynthPalette.amber, Colors.white, SynthPalette.ice][i % 3]);
      }
    } else {
      _px(canvas, chestX - 5, 12, 11, 3, const Color(0xFFA35A17));
    }
    // The hero, walking while it catches up with [done].
    const stops = [2.0, 10.0, 30.0, 50.0, 76.0];
    final hf = hero.clamp(0.0, 4.0), i0 = math.min(3, hf.floor());
    final hx = (stops[i0] + (stops[i0 + 1] - stops[i0]) * (hf - i0)).roundToDouble();
    final walking = (done - hero).abs() > .02;
    final step = (t * 8).floor() % 2;
    final y = 9 + (walking ? step.toDouble() : (math.sin(t * 3) * .6).roundToDouble());
    _px(canvas, hx - 2, y, 5, 5, SynthPalette.violet);
    _px(canvas, hx - 1, y - 1, 3, 1, SynthPalette.pink);
    _px(canvas, hx - 1, y + 1, 1, 1, Colors.white);
    _px(canvas, hx + 1, y + 1, 1, 1, Colors.white);
    _px(canvas, hx - 1, y + 5, 1, walking && step == 1 ? 2 : 1, SynthPalette.violet);
    _px(canvas, hx + 1, y + 5, 1, walking && step == 0 ? 2 : 1, SynthPalette.violet);
    if (!walking && done < 4 && math.sin(t * 5) > 0) {
      paintPixelText(canvas, '!', Offset(hx - 1, y - 7), ink..color = SynthPalette.amber);
    }
    paintPixelText(canvas, open ? 'CHEST OPEN!' : 'DAILY CHEST', Offset(open ? 26 : 44, 1), ink..color = open ? SynthPalette.amber : SynthPalette.dim);
    canvas.restore();
  }

  @override
  bool shouldRepaint(QuestRoadPainter old) => old.hero != hero || old.done != done || old.time != time;
}
