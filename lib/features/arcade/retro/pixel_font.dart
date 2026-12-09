import 'package:flutter/material.dart';

/// A 3×5 bitmap font for the arcade's pixel text (headings, scores, labels).
/// Each glyph is 15 bits, row by row; characters are 4 pixels apart.
const Map<String, String> _glyphs = {
  '0': '111101101101111', '1': '010110010010111', '2': '111001111100111', '3': '111001111001111',
  '4': '101101111001001', '5': '111100111001111', '6': '111100111101111', '7': '111001010010010',
  '8': '111101111101111', '9': '111101111001111',
  'A': '010101111101101', 'B': '110101110101110', 'C': '011100100100011', 'D': '110101101101110',
  'E': '111100110100111', 'F': '111100110100100', 'G': '011100101101011', 'H': '101101111101101',
  'I': '111010010010111', 'J': '001001001101010', 'K': '101101110101101', 'L': '100100100100111',
  'M': '101111111101101', 'N': '110101101101101', 'O': '010101101101010', 'P': '110101110100100',
  'Q': '010101101110011', 'R': '110101110101101', 'S': '011100010001110', 'T': '111010010010010',
  'U': '101101101101111', 'V': '101101101101010', 'W': '101101111111101', 'X': '101101010101101',
  'Y': '101101010010010', 'Z': '111001010100111',
  '+': '000010111010000', '-': '000000111000000', '=': '000111000111000', '?': '111001010000010',
  '!': '010010010000010', ':': '000010000010000', '/': '001001010100100', '>': '100010001010100',
  '<': '001010100010001', ' ': '000000000000000', '.': '000000000000010', '|': '010010010010010',
};

/// Width in pixels of [text] at scale 1.
int pixelTextWidth(String text) => text.isEmpty ? 0 : text.length * 4 - 1;

/// Draws [text] with its top-left at [origin], each font pixel [scale] canvas units square.
void paintPixelText(Canvas canvas, String text, Offset origin, Paint paint, {double scale = 1}) {
  var x = origin.dx;
  for (final ch in text.toUpperCase().split('')) {
    final g = _glyphs[ch] ?? _glyphs[' ']!;
    for (var i = 0; i < 15; i++) {
      if (g.codeUnitAt(i) == 0x31) {
        canvas.drawRect(Rect.fromLTWH(x + (i % 3) * scale, origin.dy + (i ~/ 3) * scale, scale, scale), paint);
      }
    }
    x += 4 * scale;
  }
}

/// Draws [text] centred on [centerX].
void paintPixelTextCentered(Canvas canvas, String text, double centerX, double top, Paint paint, {double scale = 1}) {
  paintPixelText(canvas, text, Offset(centerX - pixelTextWidth(text) * scale / 2, top), paint, scale: scale);
}

/// Pixel-font text as a widget, [scale] logical pixels per font pixel. Optional vertical
/// [gradient] fill and a 1-pixel drop [shadow].
class PixelText extends StatelessWidget {
  final String text;
  final double scale;
  final Color color;
  final List<Color>? gradient;
  final Color? shadow;

  const PixelText(this.text, {super.key, this.scale = 2, this.color = Colors.white, this.gradient, this.shadow});

  @override
  Widget build(BuildContext context) {
    final w = (pixelTextWidth(text) + (shadow != null ? 1 : 0)) * scale;
    final h = (5 + (shadow != null ? 1 : 0)) * scale;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: CustomPaint(
        size: Size(w, h),
        painter: _PixelTextPainter(text, scale, color, gradient, shadow),
      ),
    );
  }
}

class _PixelTextPainter extends CustomPainter {
  final String text;
  final double scale;
  final Color color;
  final List<Color>? gradient;
  final Color? shadow;
  _PixelTextPainter(this.text, this.scale, this.color, this.gradient, this.shadow);

  @override
  void paint(Canvas canvas, Size size) {
    if (shadow != null) {
      paintPixelText(canvas, text, Offset(scale, scale), Paint()..color = shadow!, scale: scale);
    }
    final paint = Paint()..isAntiAlias = false;
    if (gradient != null) {
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: gradient!,
      ).createShader(Rect.fromLTWH(0, 0, size.width, 5 * scale));
    } else {
      paint.color = color;
    }
    paintPixelText(canvas, text, Offset.zero, paint, scale: scale);
  }

  @override
  bool shouldRepaint(_PixelTextPainter old) =>
      old.text != text || old.scale != scale || old.color != color || old.gradient != gradient || old.shadow != shadow;
}
