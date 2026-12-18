import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Christmas frames (backend `cosmetics`, keyed by `key`): their names and who gets them.
/// The art lives here in the app; the server only says which one a player wears.
class AvatarFrames {
  AvatarFrames._();

  static const wreath = 'wreath';
  static const hat = 'hat';
  static const cane = 'cane';
  static const globe = 'globe';
  static const lights = 'lights';
  static const gold = 'gold';

  /// In the order the picker shows them: the free ones, the 12 Days ones, then Gold.
  static const all = [wreath, hat, cane, globe, lights, gold];

  static const names = {
    wreath: 'Wreath',
    hat: 'Santa Hat',
    cane: 'Candy Cane',
    globe: 'Snow Globe',
    lights: 'Fairy Lights',
    gold: 'Gold',
  };

  static String nameOf(String key) => names[key] ?? key;

  /// A key the app can draw; anything else (a frame from a newer server) shows no frame.
  static String? known(String? key) => key != null && names.containsKey(key) ? key : null;
}

/// An avatar wearing a frame. The frame is painted around (and for the hat, above) the avatar
/// without changing its size, so every row, podium and header keeps its layout: [size] is the
/// avatar's own diameter. No frame (null or unknown) is just [child].
class FramedAvatar extends StatelessWidget {
  final Widget child;
  final double size;
  final String? frame;

  const FramedAvatar({super.key, required this.child, required this.size, this.frame});

  /// How much bigger than the avatar the frame's square is (the art's 148-unit box around a
  /// 104-unit face).
  static const spread = 148 / 104;

  @override
  Widget build(BuildContext context) {
    final key = AvatarFrames.known(frame);
    if (key == null) return child;
    final side = size * spread;
    final inset = (side - size) / 2;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: child),
          Positioned(
            left: -inset,
            top: -inset,
            width: side,
            height: side,
            child: IgnorePointer(
              child: Semantics(
                label: '${AvatarFrames.nameOf(key)} frame',
                child: CustomPaint(key: Key('avatar-frame-$key'), painter: AvatarFramePainter(key)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws frame [frameKey] in a square, the avatar's face being the middle circle of radius
/// 52/148 of the side (the prototype's SVG, design/christmas/index.html).
class AvatarFramePainter extends CustomPainter {
  final String frameKey;
  AvatarFramePainter(this.frameKey);

  static const _green = Color(0xFF1F8A5B);
  static const _green2 = Color(0xFF2AA56D);
  static const _berry = Color(0xFFE0314B);
  static const _gold = Color(0xFFF5C451);
  static const _blue = Color(0xFF4F7CFF);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 148);
    const c = Offset(74, 74);
    switch (frameKey) {
      case AvatarFrames.wreath:
        for (var i = 0; i < 28; i++) {
          final a = i / 28 * math.pi * 2;
          final p = c + Offset(math.cos(a), math.sin(a)) * 64;
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(a + math.pi / 3);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 22, height: 12), Paint()..color = i.isOdd ? _green : _green2);
          canvas.restore();
          if (i % 4 == 0) {
            canvas.drawCircle(c + Offset(math.cos(a + .1), math.sin(a + .1)) * 66, 4.5, Paint()..color = _berry);
          }
        }
        final bow = Path()
          ..moveTo(60, 136)
          ..quadraticBezierTo(74, 126, 88, 136)
          ..lineTo(82, 146)
          ..lineTo(74, 140)
          ..lineTo(66, 146)
          ..close();
        canvas.drawPath(bow, Paint()..color = _berry);
      case AvatarFrames.cane:
        final rect = Rect.fromCircle(center: c, radius: 64);
        canvas.drawCircle(c, 64, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = Colors.white);
        for (var i = 0; i < 24; i++) {
          canvas.drawArc(
            rect,
            i / 24 * math.pi * 2,
            math.pi / 24,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 10
              ..color = _berry,
          );
        }
      case AvatarFrames.globe:
        canvas.drawCircle(c, 64, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = const Color(0xFFBFE3FF).withValues(alpha: .85));
        final base = Path()
          ..moveTo(34, 128)
          ..lineTo(114, 128)
          ..lineTo(106, 142)
          ..lineTo(42, 142)
          ..close();
        canvas.drawPath(base, Paint()..color = const Color(0xFFA16207));
        final flake = Paint()..color = Colors.white.withValues(alpha: .9);
        for (var i = 0; i < 14; i++) {
          // Flakes only in the glass's rim, so the face stays clear.
          final a = i / 14 * math.pi * 2 + .3;
          final r = 57.0 + (i % 3) * 2;
          canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r, 1.5 + (i % 3), flake);
        }
      case AvatarFrames.lights:
        canvas.drawCircle(c, 63, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF3A3A3A));
        const colours = [_gold, _berry, _blue, _green2];
        for (var i = 0; i < 16; i++) {
          final a = i / 16 * math.pi * 2;
          canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * 63, 5.5, Paint()..color = colours[i % 4]);
        }
      case AvatarFrames.hat:
        final hat = Path()
          ..moveTo(38, 40)
          ..quadraticBezierTo(70, -6, 116, 18)
          ..lineTo(104, 44)
          ..close();
        canvas.drawPath(hat, Paint()..color = _berry);
        canvas.drawRRect(RRect.fromLTRBR(30, 34, 114, 50, const Radius.circular(8)), Paint()..color = Colors.white);
        canvas.drawCircle(const Offset(118, 18), 9, Paint()..color = Colors.white);
      case AvatarFrames.gold:
        canvas.drawCircle(c, 63, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..shader = const SweepGradient(
            colors: [Color(0xFFFFE7A3), _gold, Color(0xFFC9922F), _gold, Color(0xFFFFE7A3)],
          ).createShader(Rect.fromCircle(center: c, radius: 63)));
        // Laurel leaves up both sides and a star on top.
        final leaf = Paint()..color = _gold;
        for (var i = 0; i < 7; i++) {
          for (final side in [-1.0, 1.0]) {
            final a = math.pi / 2 + side * (.35 + i * .32);
            final p = c + Offset(math.cos(a), math.sin(a)) * 69;
            canvas.save();
            canvas.translate(p.dx, p.dy);
            canvas.rotate(a + side * .6);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 12, height: 6), leaf);
            canvas.restore();
          }
        }
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 11.0 : 4.6;
          final a = -math.pi / 2 + i * math.pi / 5;
          final p = const Offset(74, 9) + Offset(math.cos(a), math.sin(a)) * r;
          i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(star..close(), Paint()..color = const Color(0xFFFFE7A3));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AvatarFramePainter old) => old.frameKey != frameKey;
}
