import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../after_hours/after_hours.dart';

/// WeMe chips, the arcade's first brand (9 Dec 2026): the three flavours, their pack art and
/// colours, and the drawing shared by the four WeMe games.
enum WemeFlavour { nimbu, mirchi, cream }

class WemeColors {
  static const red = Color(0xFFB5182B);
  static const yellow = Color(0xFFFFD23F);
  static const teal = Color(0xFF1FA6A8);
  static const green = Color(0xFF2E9E4F);
  static const peach = Color(0xFFFF9A6B);
}

extension WemeFlavourInfo on WemeFlavour {
  String get label => switch (this) {
    WemeFlavour.nimbu => 'NIMBU',
    WemeFlavour.mirchi => 'MIRCHI',
    WemeFlavour.cream => 'CREAM',
  };

  /// The pack name on the shelf.
  String get packName => switch (this) {
    WemeFlavour.nimbu => 'Nimbu Maar Ke',
    WemeFlavour.mirchi => 'Mirchi Blast',
    WemeFlavour.cream => "Cream O' Crunch",
  };

  Color get colour => switch (this) {
    WemeFlavour.nimbu => WemeColors.teal,
    WemeFlavour.mirchi => const Color(0xFFC4161C),
    WemeFlavour.cream => WemeColors.green,
  };

  Color get seasoning => switch (this) {
    WemeFlavour.nimbu => const Color(0xFFB8E04A),
    WemeFlavour.mirchi => const Color(0xFFFF5A1F),
    WemeFlavour.cream => const Color(0xFFE9F7E1),
  };

  String get emoji => switch (this) {
    WemeFlavour.nimbu => '🍋',
    WemeFlavour.mirchi => '🌶️',
    WemeFlavour.cream => '🥣',
  };

  String get packAsset => switch (this) {
    WemeFlavour.nimbu => 'assets/images/brands/weme/nimbu-maar-ke.jpeg',
    WemeFlavour.mirchi => 'assets/images/brands/weme/mirchi-blast.jpeg',
    WemeFlavour.cream => 'assets/images/brands/weme/cream-crunch.jpeg',
  };
}

/// A golden, wavy potato chip with [flavour] seasoning (none for a plain chip).
void paintWemeChip(Canvas canvas, Offset c, double r, {WemeFlavour? flavour, double rot = 0}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(rot);
  final path = Path();
  for (var i = 0; i <= 24; i++) {
    final a = i / 24 * pi * 2, rr = r * (1 + sin(a * 5) * .06);
    final p = Offset(cos(a) * rr, sin(a) * rr * .82);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(
    path,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.3, -.3),
        colors: const [Color(0xFFFFE9A3), Color(0xFFE8B04A)],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  if (flavour != null) {
    final dot = Paint()..color = flavour.seasoning;
    for (var i = 0; i < 7; i++) {
      final a = i * 2.3, d = r * .55 * ((i % 3) / 3 + .3);
      canvas.drawCircle(Offset(cos(a) * d, sin(a) * d * .8), r * .09, dot);
    }
  }
  canvas.restore();
}

/// A burnt chip: the thing to dodge.
void paintBurntChip(Canvas canvas, Offset c, double r, double rot) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(rot);
  canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 1.6), Paint()..color = const Color(0xFF4A2B17));
  final spot = Paint()..color = const Color(0xFF2A170B);
  // Still glowing at the edge, or the thing to dodge is lost in the dark.
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 1.6),
    Paint()
      ..color = AfterHours.bad
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .12,
  );
  canvas.drawCircle(Offset(-r * .2, -r * .1), r * .25, spot);
  canvas.drawCircle(Offset(r * .3, r * .2), r * .18, spot);
  canvas.restore();
}

/// The WeMe sunburst behind every game, after hours (ADR 053): rays of [base] turning slowly in
/// the dark.
void paintSunburst(Canvas canvas, Size size, Color base, double t) {
  final c = Offset(size.width / 2, size.height * .55);
  canvas.drawRect(Offset.zero & size, Paint()..color = AfterHours.floorDeep);
  final ray = Paint()..color = base.withValues(alpha: .13);
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(t * .05);
  for (var i = 0; i < 18; i++) {
    canvas.rotate(pi * 2 / 18);
    canvas.drawPath(Path()..moveTo(0, 0)..lineTo(-60, -1400)..lineTo(60, -1400)..close(), ray);
  }
  canvas.restore();
  AfterHours.paintGlow(canvas, c, size.width * .8, base, .28);
}

final _laidOut = <(String, TextStyle), TextPainter>{};

/// Draws [text] centred at [c]. Its layout is kept for the next frames; not with [keep] false, for
/// text whose style changes all the time.
void paintCentredText(Canvas canvas, String text, Offset c, TextStyle style, {bool keep = true}) {
  TextPainter lay() => TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
  if (_laidOut.length > 200) {
    for (final old in _laidOut.values) {
      old.dispose();
    }
    _laidOut.clear();
  }
  final tp = keep ? _laidOut[(text, style)] ??= lay() : lay();
  tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  if (!keep) tp.dispose();
}

/// A floating "+5" / "WRONG" note that rises and fades.
class WemeFloat {
  final String text;
  final Offset at;
  final Color colour;
  double age = 0;
  WemeFloat(this.text, this.at, this.colour);
}

void paintFloats(Canvas canvas, List<WemeFloat> floats) {
  for (final f in floats) {
    paintCentredText(
      canvas,
      f.text,
      f.at - Offset(0, f.age * 40),
      TextStyle(
        color: f.colour.withValues(alpha: (1 - f.age / .9).clamp(0, 1)),
        fontSize: 20,
        fontWeight: FontWeight.w700,
        fontFamily: 'ClashDisplay',
        wordSpacing: 4.4,
      ),
      keep: false, // it fades
    );
  }
}

/// A ticker that calls [onTick] with the seconds since the last frame while running.
mixin WemeTicker<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double clock = 0;

  /// Repaints the board alone (the painter's `repaint`).
  final frame = ValueNotifier<int>(0);
  double _rebuiltAt = -1;

  /// After a tick: the board is drawn again at once; the words round it follow ten times a second,
  /// as rebuilding the whole screen every frame was most of a game's work.
  void refresh() {
    frame.value++;
    if (clock - _rebuiltAt < .1) return;
    _rebuiltAt = clock;
    setState(() {});
  }

  void onTick(double dt);

  void startTicker() {
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void stopTicker() {
    if (_ticker.isActive) _ticker.stop();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = elapsed;
    clock += dt;
    onTick(dt);
  }

  @override
  void dispose() {
    _ticker.dispose();
    frame.dispose();
    super.dispose();
  }
}

String clockLabel(double secondsLeft) {
  final s = secondsLeft.ceil().clamp(0, 999);
  return '0:${s.toString().padLeft(2, '0')}';
}
