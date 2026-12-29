import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../after_hours/after_hours.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../widgets/game_card.dart';
import 'pop_palette.dart';

bool popReduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A chunky button with a 3D bottom edge that sinks when pressed.
class PopButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final Color edge;
  final double radius;
  final EdgeInsets padding;
  final String? semanticLabel;

  /// Bobs up and down to ask for a tap (still when motion is reduced).
  final ValueListenable<double>? hop;

  const PopButton({
    super.key,
    required this.child,
    required this.onTap,
    this.color = PopPalette.yellow,
    this.edge = PopPalette.yellowEdge,
    this.radius = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    this.semanticLabel,
    this.hop,
  });

  @override
  State<PopButton> createState() => _PopButtonState();
}

class _PopButtonState extends State<PopButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    Widget face(double lift) {
      final drop = _down ? 4.0 : 0.0;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        padding: widget.padding,
        margin: EdgeInsets.only(top: drop, bottom: 4 - drop + lift),
        transform: Matrix4.translationValues(0, -lift, 0),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow: [BoxShadow(color: widget.edge, offset: Offset(0, 5 - drop + lift))],
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontFamily: 'ClashDisplay', fontWeight: FontWeight.w700, fontSize: 15, wordSpacing: 3.5),
          child: Center(widthFactor: 1, heightFactor: 1, child: widget.child),
        ),
      );
    }

    final hop = widget.hop;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: hop == null || _down
            ? face(0)
            : ValueListenableBuilder<double>(
                valueListenable: hop,
                builder: (_, t, _) => face(2.5 + 2.5 * math.sin(t * 4)),
              ),
      ),
    );
  }
}

/// A category chip: grey with a 3D edge, white (or ink) when picked.
class PopChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const PopChip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final on = selected;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          margin: EdgeInsets.only(top: on ? 0 : 0, bottom: 4),
          decoration: BoxDecoration(
            color: on ? pal.ink : pal.panel,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: on ? pal.mute : pal.edge, offset: const Offset(0, 4))],
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? pal.page : pal.ink,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'ClashDisplay', wordSpacing: 3,
            ),
          ),
        ),
      ),
    );
  }
}

/// A number that counts up to [value] (and on to a new value when it grows).
class PopCount extends StatelessWidget {
  final int value;
  final String prefix;
  final String suffix;
  final TextStyle style;
  final Key? textKey;
  const PopCount(this.value, {super.key, this.prefix = '', this.suffix = '', required this.style, this.textKey});

  @override
  Widget build(BuildContext context) {
    if (popReduceMotion(context)) return Text('$prefix$value$suffix', key: textKey, style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('$prefix${v.round()}$suffix', key: textKey, style: style),
    );
  }
}

/// Pops [child] in when the screen opens, the [index]-th in a stagger.
class PopIn extends StatelessWidget {
  final Animation<double> intro;
  final int index;
  final Widget child;
  const PopIn({super.key, required this.intro, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final start = math.min(index, 9) * .07;
    final a = CurvedAnimation(parent: intro, curve: Interval(start, math.min(1, start + .45), curve: Curves.easeOutBack));
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, c) {
        final t = a.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: Transform.scale(scale: .7 + .3 * t, child: c)),
        );
      },
    );
  }
}

/// Plays a one-off celebration (0 → 1) when [active] turns on, e.g. a sticker slapping on when a
/// quest gets done. If that happens while the arcade is covered by a game, it waits until the
/// arcade shows again, so the player sees it. [builder] gets 1 when idle.
class Celebrate extends StatefulWidget {
  final bool active;
  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;
  const Celebrate({super.key, required this.active, required this.builder, this.duration = const Duration(milliseconds: 900)});

  @override
  State<Celebrate> createState() => _CelebrateState();
}

class _CelebrateState extends State<Celebrate> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration, value: 1);
  bool _pending = false;

  @override
  void didUpdateWidget(Celebrate old) {
    super.didUpdateWidget(old);
    if (!old.active && widget.active) _pending = true;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showing = TickerMode.valuesOf(context).enabled;
    if (_pending && popReduceMotion(context)) {
      _pending = false;
    } else if (_pending && showing) {
      _pending = false;
      _c.value = 0;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _c.forward(from: 0);
      });
    }
    return AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(context, _pending ? 0 : _c.value));
  }
}

/// Confetti thrown from the middle of its box at [t] (0 → 1), in Pop colours.
class ConfettiPainter extends CustomPainter {
  final double t;
  final int seed;
  final int count;
  final double spread;
  ConfettiPainter({required this.t, this.seed = 1, this.count = 18, this.spread = 70});

  static const colours = [PopPalette.yellow, Color(0xFFEC4899), Color(0xFF22C55E), Color(0xFF0EA5E9), Color(0xFFF97316), Color(0xFFA855F7), Colors.white];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final rnd = math.Random(seed);
    final c = size.center(Offset.zero);
    final ease = 1 - math.pow(1 - t, 3).toDouble();
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = spread * (.5 + rnd.nextDouble() * .7);
      final p = c + Offset(math.cos(a) * d * ease, math.sin(a) * d * ease + 60 * t * t);
      paint.color = colours[i % colours.length].withValues(alpha: (1 - t).clamp(0, 1));
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rnd.nextDouble() * 6 + t * 9);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -5, 6, 10), const Radius.circular(2)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.t != t;
}

/// The daily chest. [open] lifts the lid (0 shut → 1 open, with rays and coins); [wobble]
/// shakes it when one quest is left.
class PopChestPainter extends CustomPainter {
  final double open;
  final double time;
  final bool wobble;
  PopChestPainter({required this.open, required this.time, this.wobble = false});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 92);
    if (wobble) {
      final phase = time % 2.4;
      final shake = phase > 1.7 ? math.sin((phase - 1.7) * 26) * (2.4 - phase) * .25 : 0.0;
      canvas.translate(50, 86);
      canvas.rotate(shake);
      canvas.translate(-50, -86);
    }
    final o = open.clamp(0.0, 1.0);
    if (o > 0) {
      final rays = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: .35 * o);
      for (var k = 0; k < 10; k++) {
        final a = k * .628 + time * .6;
        final path = Path()
          ..moveTo(50, 46)
          ..lineTo(50 + 62 * math.cos(a - .1), 46 + 62 * math.sin(a - .1))
          ..lineTo(50 + 62 * math.cos(a + .1), 46 + 62 * math.sin(a + .1))
          ..close();
        canvas.drawPath(path, rays);
      }
      final coin = Paint()..color = PopPalette.yellow;
      final rim = Paint()
        ..color = PopPalette.yellowEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final (x, y) in const [(38.0, 40.0), (52.0, 33.0), (64.0, 41.0)]) {
        final c = Offset(x, y + 14 * (1 - o));
        canvas.drawCircle(c, 7, coin);
        canvas.drawCircle(c, 7, rim);
      }
    }
    final body = RRect.fromRectAndRadius(const Rect.fromLTWH(12, 42, 76, 44), const Radius.circular(11));
    canvas.drawRRect(body, Paint()..color = const Color(0xFFD97706));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(12, 74, 76, 12), const Radius.circular(6)), Paint()..color = PopPalette.yellowEdge);
    canvas.drawRect(const Rect.fromLTWH(12, 54, 76, 8), Paint()..color = PopPalette.yellow);
    // The lid swings open about its back-left corner.
    canvas.save();
    canvas.translate(14, 44);
    canvas.rotate(-.6 * o);
    canvas.translate(-14 - 2 * o, -44 - 8 * o);
    final lid = Path()
      ..moveTo(12, 44)
      ..lineTo(12, 34)
      ..arcToPoint(const Offset(34, 12), radius: const Radius.circular(22))
      ..lineTo(66, 12)
      ..arcToPoint(const Offset(88, 34), radius: const Radius.circular(22))
      ..lineTo(88, 44)
      ..close();
    canvas.drawPath(lid, Paint()..color = const Color(0xFFF59E0B));
    canvas.drawRect(const Rect.fromLTWH(12, 36, 76, 8), Paint()..color = PopPalette.yellow);
    canvas.restore();
    final lock = RRect.fromRectAndRadius(const Rect.fromLTWH(42, 47, 16, 20), const Radius.circular(6));
    canvas.drawRRect(lock, Paint()..color = const Color(0xFFFDE68A));
    canvas.drawRRect(
      lock,
      Paint()
        ..color = PopPalette.yellowEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(const Offset(50, 56), 2.5, Paint()..color = PopPalette.yellowEdge);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PopChestPainter old) => old.open != open || old.time != time || old.wobble != wobble;
}

/// A game's art: its colour, two soft circles drifting, a little motif for its kind, and its
/// icon moving the way the game plays (a pulse for reflex, a wiggle for brain, a bounce for
/// sports, a turn for brand games). Drawn in code, so all 40 games get art and it stays light.
class PopGameArt extends StatelessWidget {
  final GameCardData game;
  final Color color;
  final ValueListenable<double> time;
  final BorderRadius radius;
  const PopGameArt({super.key, required this.game, required this.color, required this.time, this.radius = BorderRadius.zero});

  @override
  Widget build(BuildContext context) {
    final image = game.image;
    final phase = (game.id.hashCode % 97) / 97 * math.pi * 2;
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        child: AfterHours.games.contains(game.id) ? AfterHoursArt(gameId: game.id, time: time) : LayoutBuilder(
          builder: (context, box) {
            final side = math.min(box.maxWidth, box.maxHeight.isFinite ? box.maxHeight : box.maxWidth);
            return ValueListenableBuilder<double>(
              valueListenable: time,
              builder: (_, t, _) {
                final s = t * 2.2 + phase;
                final (dx, dy, turn, scale) = switch (game.category) {
                  'Aura Arcade' => (0.0, 0.0, 0.0, 1 + .08 * math.max(0, math.sin(s * 2))),
                  'Aura IQ' => (0.0, 0.0, .12 * math.sin(s * 1.4), 1.0),
                  'Sports' => (0.0, -side * .07 * math.sin(s * 1.6).abs(), 0.0, 1.0),
                  kChristmasCategory => (0.0, 0.0, .1 * math.sin(s * 1.2), 1 + .05 * math.sin(s * 2)),
                  _ => (0.0, 0.0, .18 * math.sin(s), 1.0),
                };
                return CustomPaint(
                  painter: _ArtBackPainter(color: color, t: s, kind: game.category),
                  child: Center(
                    child: Transform.translate(
                      offset: Offset(dx, dy),
                      child: Transform.rotate(
                        angle: turn,
                        child: Transform.scale(
                          scale: scale,
                          child: image == null
                              ? Icon(game.icon, color: Colors.white, size: side * .46)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(side * .14),
                                  child: AppNetworkImage(
                                    image,
                                    width: side * .68,
                                    height: side * .68,
                                    error: Icon(game.icon, color: Colors.white, size: side * .46),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ArtBackPainter extends CustomPainter {
  final Color color;
  final double t;
  final String kind;
  _ArtBackPainter({required this.color, required this.t, required this.kind});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final soft = Paint()..color = Colors.white.withValues(alpha: .14);
    canvas.drawCircle(Offset(w * (.82 + .05 * math.sin(t * .7)), h * (.12 + .05 * math.cos(t * .6))), w * .42, soft);
    canvas.drawCircle(Offset(w * (.08 + .04 * math.cos(t * .5)), h * (.95 + .03 * math.sin(t * .8))), w * .3, soft);
    final dot = Paint()..color = Colors.white.withValues(alpha: .55);
    switch (kind) {
      case 'Aura Arcade': // sparkles that blink
        for (var i = 0; i < 3; i++) {
          final a = (math.sin(t * 2 + i * 2.1) + 1) / 2;
          dot.color = Colors.white.withValues(alpha: .25 + .6 * a);
          final c = Offset(w * [.18, .8, .7][i], h * [.25, .7, .22][i]);
          _sparkle(canvas, c, (3 + 3 * a) * w / 100, dot);
        }
      case 'Aura IQ': // dots that light up in turn
        for (var i = 0; i < 4; i++) {
          final on = ((t * 1.2).floor() % 4) == i;
          dot.color = Colors.white.withValues(alpha: on ? .8 : .28);
          canvas.drawCircle(Offset(w * (.2 + i * .2), h * .86), w * .03, dot);
        }
      case 'Sports': // a ball crossing the top
        final x = (t * .25) % 1.3 - .15;
        canvas.drawCircle(Offset(w * x, h * (.2 + .06 * math.sin(t * 3))), w * .05, dot);
      case kChristmasCategory: // snow drifting down
        for (var i = 0; i < 5; i++) {
          final y = ((t * .18 + i / 5) % 1.2 - .1) * h;
          final x = w * [.12, .3, .62, .8, .9][i] + math.sin(t + i) * w * .03;
          canvas.drawCircle(Offset(x, y), w * (.018 + .008 * (i % 2)), dot);
        }
      default: // chips falling
        for (var i = 0; i < 3; i++) {
          final y = ((t * .3 + i / 3) % 1.2 - .1) * h;
          final x = w * [.15, .85, .72][i];
          final path = Path()
            ..moveTo(x, y - w * .04)
            ..lineTo(x + w * .045, y + w * .035)
            ..lineTo(x - w * .045, y + w * .035)
            ..close();
          canvas.drawPath(path, dot);
        }
    }
  }

  void _sparkle(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r * 2)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r * 2, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r * 2)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r * 2, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r * 2)
      ..close();
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_ArtBackPainter old) => old.t != t || old.color != color;
}
