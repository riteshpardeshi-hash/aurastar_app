import 'package:flutter/material.dart';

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

  const SportsBoard({
    super.key,
    required this.boardKey,
    required this.onSize,
    required this.painter,
    this.onDown,
    this.onMove,
    this.onUp,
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
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: CustomPaint(size: box.biggest, painter: painter),
          ),
        );
      },
    );
  }
}

/// A painter that draws in board units: [paintBoard] gets the canvas already scaled.
abstract class VBoardPainter extends CustomPainter {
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
