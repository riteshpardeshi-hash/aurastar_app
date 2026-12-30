import 'dart:math';

import 'package:flutter/material.dart';

import '../../after_hours/after_hours.dart';
import '../weme/weme_common.dart';

// The frame ticker, the rising notes and centred text are the same as the WeMe games'.
export '../weme/weme_common.dart' show WemeTicker, WemeFloat, paintFloats, paintCentredText, clockLabel;

/// The sports & action games (9 Dec 2026: Rooftop Runner, Cricket, Archery, Penalties,
/// Basketball, Goalkeeper) are played on a board [width] units wide whose height follows the
/// real board's shape, so every phone gets the same distances and speeds.
class VBoard {
  static const width = 390.0;
  final double scale;
  final double height;

  VBoard(Size size)
    : scale = size.width / width,
      height = size.width == 0 ? 0 : size.height * width / size.width;

  bool get ready => height > 0;

  /// A touch on the real board, in board units.
  Offset toV(Offset p) => scale == 0 ? p : p / scale;
}

/// Ages the notes and drops the ones that have faded.
void ageFloats(List<WemeFloat> floats, double dt) {
  for (final f in floats) {
    f.age += dt;
  }
  floats.removeWhere((f) => f.age > .9);
}

/// Bold text centred at [at] (Clash Display, with the house word spacing).
void sportsText(Canvas canvas, String text, Offset at, double size, Color colour) {
  paintCentredText(
    canvas,
    text,
    at,
    TextStyle(color: colour, fontSize: size, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: size * .22),
  );
}

/// Small label text (Space Grotesk).
void sportsLabel(Canvas canvas, String text, Offset at, Color colour, {double size = 13}) {
  paintCentredText(
    canvas,
    text,
    at,
    TextStyle(color: colour, fontSize: size, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'),
  );
}

/// A thick line with round ends (limbs, bats, posts).
void limb(Canvas canvas, Offset a, Offset b, Color colour, double width) {
  canvas.drawLine(
    a,
    b,
    Paint()
      ..color = colour
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
  );
}

/// The board every sports game is played on: rounded, clipped, reporting touches in real
/// pixels (the game turns them into board units with [VBoard.toV]).
class SportsBoard extends StatelessWidget {
  final Key boardKey;
  final ValueChanged<Size> onSize;
  final ValueChanged<Offset>? onDown;
  final ValueChanged<Offset>? onMove;
  final ValueChanged<Offset>? onUp;
  final CustomPainter painter;

  /// The fine line round the board.
  final Color edge;

  const SportsBoard({
    super.key,
    required this.boardKey,
    required this.onSize,
    required this.painter,
    this.onDown,
    this.onMove,
    this.onUp,
    this.edge = AfterHours.line,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        onSize(box.biggest);
        return Listener(
          key: boardKey,
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => onDown?.call(e.localPosition),
          onPointerMove: (e) => onMove?.call(e.localPosition),
          onPointerUp: (e) => onUp?.call(e.localPosition),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: edge)),
            child: RepaintBoundary(child: CustomPaint(size: box.biggest, painter: painter)),
          ),
        );
      },
    );
  }
}

/// A painter that draws in board units: [paintBoard] gets the canvas already scaled.
abstract class VBoardPainter extends CustomPainter {
  VBoardPainter({super.repaint});

  void paintBoard(Canvas canvas, double w, double h);

  @override
  void paint(Canvas canvas, Size size) {
    final b = VBoard(size);
    if (!b.ready) return;
    canvas.save();
    canvas.scale(b.scale);
    paintBoard(canvas, VBoard.width, b.height);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// A round body for the table games (carrom coins, bowling pins and balls): it slides, slows
/// with friction and bounces off the others.
class Body {
  double x, y, vx = 0, vy = 0;
  final double r, m;

  /// Its own friction, when it differs from the table's (a bowling ball barely slows).
  final double? friction;
  final Color colour;
  final int kind;
  bool gone = false, down = false, cleared = false;

  Body(this.x, this.y, this.r, {this.m = 1, this.friction, this.colour = Colors.white, this.kind = 0});

  bool get moving => vx != 0 || vy != 0;
  Offset get at => Offset(x, y);
}

bool anyMoving(Iterable<Body> bodies) => bodies.any((b) => !b.gone && b.moving);

/// Moves [bodies] on by [dt]: friction, the walls of [bounds] (if any), and elastic hits
/// between bodies. A body slower than 6 units a second stops.
void stepBodies(List<Body> bodies, double dt, double friction, {Rect? bounds}) {
  for (final b in bodies) {
    if (b.gone) continue;
    b.x += b.vx * dt;
    b.y += b.vy * dt;
    final f = max(0.0, 1 - (b.friction ?? friction) * dt);
    b.vx *= f;
    b.vy *= f;
    if (b.vx * b.vx + b.vy * b.vy < 36) b.vx = b.vy = 0;
    if (bounds != null) {
      if (b.x < bounds.left + b.r) {
        b.x = bounds.left + b.r;
        b.vx = b.vx.abs() * .8;
      }
      if (b.x > bounds.right - b.r) {
        b.x = bounds.right - b.r;
        b.vx = -b.vx.abs() * .8;
      }
      if (b.y < bounds.top + b.r) {
        b.y = bounds.top + b.r;
        b.vy = b.vy.abs() * .8;
      }
      if (b.y > bounds.bottom - b.r) {
        b.y = bounds.bottom - b.r;
        b.vy = -b.vy.abs() * .8;
      }
    }
  }
  for (var i = 0; i < bodies.length; i++) {
    for (var j = i + 1; j < bodies.length; j++) {
      final a = bodies[i], c = bodies[j];
      if (a.gone || c.gone) continue;
      final dx = c.x - a.x, dy = c.y - a.y, d = sqrt(dx * dx + dy * dy), reach = a.r + c.r;
      if (d <= 0 || d >= reach) continue;
      final nx = dx / d, ny = dy / d, overlap = (reach - d) / 2;
      a.x -= nx * overlap;
      a.y -= ny * overlap;
      c.x += nx * overlap;
      c.y += ny * overlap;
      final closing = (c.vx - a.vx) * nx + (c.vy - a.vy) * ny;
      if (closing < 0) {
        final impulse = -1.9 * closing / (1 / a.m + 1 / c.m);
        a.vx -= impulse * nx / a.m;
        a.vy -= impulse * ny / a.m;
        c.vx += impulse * nx / c.m;
        c.vy += impulse * ny / c.m;
      }
    }
  }
}
