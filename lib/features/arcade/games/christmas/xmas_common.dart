import 'dart:math';

import 'package:flutter/material.dart';

/// The Christmas edition of the arcade (18 Dec 2026: Gift Catch, Snowball Smash, Light the
/// Tree, Sleigh Dash): its colours and the Playful Pop drawing the four games share. Solid,
/// bright, chunky shapes with round corners and soft shadows; no images.
class XmasColors {
  static const night = Color(0xFF0B1638);
  static const nightLow = Color(0xFF1B2B66);
  static const pine = Color(0xFF0E3B2C);
  static const pineLight = Color(0xFF1F8A5B);
  static const red = Color(0xFFE0314B);
  static const redDark = Color(0xFFA51D33);
  static const green = Color(0xFF2FB36B);
  static const gold = Color(0xFFF5C451);
  static const goldDark = Color(0xFFD99A1E);
  static const snow = Color(0xFFF4F8FF);
  static const ice = Color(0xFFBFD8FF);
  static const blue = Color(0xFF4F7CFF);
  static const skin = Color(0xFFFFD2B0);
  static const coal = Color(0xFF2B2B33);
  static const brick = Color(0xFFB4453A);
  static const ink = Color(0xFF14121C);
}

/// The bulb colours on the tree (Light the Tree), in pad order.
const kXmasBulbColours = [
  Color(0xFFE0314B), // red
  Color(0xFFF5C451), // gold
  Color(0xFF4F7CFF), // blue
  Color(0xFF2FB36B), // green
  Color(0xFFFF7BC5), // pink
  Color(0xFFB07CFF), // violet
];

Paint _fill(Color c) => Paint()..color = c;

/// A soft drop shadow under a shape.
void paintSoftShadow(Canvas canvas, RRect shape, {double dy = 5, double alpha = .35}) {
  canvas.drawRRect(
    shape.shift(Offset(0, dy)),
    Paint()
      ..color = Colors.black.withValues(alpha: alpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
  );
}

/// The night sky behind the games: a deep blue gradient.
void paintNightSky(Canvas canvas, Size size, {Color top = XmasColors.night, Color bottom = XmasColors.nightLow}) {
  final r = Offset.zero & size;
  canvas.drawRect(
    r,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ).createShader(r),
  );
}

/// Little round snowflakes drifting down; [t] is the game clock in seconds.
void paintSnowDots(Canvas canvas, Size size, double t, {int count = 40, double speed = 24}) {
  if (size.isEmpty) return;
  final p = Paint();
  for (var i = 0; i < count; i++) {
    final seed = i * 97.31;
    final r = 1.4 + (i % 4) * .7;
    final x = ((seed * 13.7) % size.width + sin(t * .8 + i) * 8) % size.width;
    final y = ((seed * 7.3) + t * speed * (.6 + (i % 5) * .15)) % (size.height + 10) - 5;
    p.color = Colors.white.withValues(alpha: .35 + (i % 3) * .2);
    canvas.drawCircle(Offset(x, y), r, p);
  }
}

/// A gift box centred at [c], [s] wide, with a ribbon cross and a bow.
void paintGift(Canvas canvas, Offset c, double s, {Color box = XmasColors.red, Color ribbon = XmasColors.gold, double rot = 0}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(rot);
  final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, s * .08), width: s, height: s * .84), Radius.circular(s * .18));
  paintSoftShadow(canvas, body, dy: s * .08);
  canvas.drawRRect(body, _fill(box));
  // The lid, a touch wider.
  final lid = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, -s * .3), width: s * 1.08, height: s * .24), Radius.circular(s * .1));
  canvas.drawRRect(lid, _fill(Color.lerp(box, Colors.white, .14)!));
  final rib = _fill(ribbon);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, s * .02), width: s * .2, height: s * .96), Radius.circular(s * .06)), rib);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, s * .12), width: s, height: s * .16), Radius.circular(s * .06)), rib);
  // The bow: two loops and a knot.
  canvas.drawOval(Rect.fromCenter(center: Offset(-s * .17, -s * .5), width: s * .34, height: s * .22), rib);
  canvas.drawOval(Rect.fromCenter(center: Offset(s * .17, -s * .5), width: s * .34, height: s * .22), rib);
  canvas.drawCircle(Offset(0, -s * .46), s * .09, _fill(Color.lerp(ribbon, Colors.black, .15)!));
  // A shine on the box.
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(-s * .4, -s * .12, s * .12, s * .4), Radius.circular(s * .06)),
    _fill(Colors.white.withValues(alpha: .22)),
  );
  canvas.restore();
}

/// A gold gift: worth more, with a sparkle.
void paintGoldGift(Canvas canvas, Offset c, double s, {double rot = 0, double t = 0}) {
  paintGift(canvas, c, s, box: XmasColors.gold, ribbon: XmasColors.red, rot: rot);
  paintSparkle(canvas, c + Offset(s * .55, -s * .55), s * (.18 + .06 * sin(t * 8)), Colors.white);
}

/// A four-point sparkle.
void paintSparkle(Canvas canvas, Offset c, double r, Color colour) {
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(path, _fill(colour));
}

/// A lump of coal: the thing to dodge.
void paintCoal(Canvas canvas, Offset c, double s, {double rot = 0}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(rot);
  final path = Path();
  for (var i = 0; i <= 9; i++) {
    final a = i / 9 * pi * 2, rr = s * .5 * (1 + (i.isEven ? .1 : -.08));
    final p = Offset(cos(a) * rr, sin(a) * rr * .85);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  path.close();
  canvas.drawShadow(path, Colors.black, 4, false);
  canvas.drawPath(path, _fill(XmasColors.coal));
  canvas.drawCircle(Offset(-s * .14, -s * .12), s * .1, _fill(const Color(0xFF55556A)));
  canvas.drawCircle(Offset(s * .16, s * .08), s * .06, _fill(const Color(0xFF55556A)));
  // Grumpy eyes, so it reads as "bad" at a glance.
  final eye = _fill(const Color(0xFFFF6577));
  canvas.drawCircle(Offset(-s * .12, s * .02), s * .05, eye);
  canvas.drawCircle(Offset(s * .12, s * .02), s * .05, eye);
  canvas.restore();
}

/// Santa's sack (Gift Catch): a red bag with a gold tie, [w] wide, its opening at [c].
void paintSack(Canvas canvas, Offset c, double w) {
  final h = w * .78;
  final body = RRect.fromRectAndCorners(
    Rect.fromLTWH(c.dx - w / 2, c.dy, w, h),
    topLeft: Radius.circular(w * .2),
    topRight: Radius.circular(w * .2),
    bottomLeft: Radius.circular(w * .42),
    bottomRight: Radius.circular(w * .42),
  );
  paintSoftShadow(canvas, body, dy: 6);
  canvas.drawRRect(body, _fill(XmasColors.redDark));
  canvas.drawRRect(body.deflate(4), _fill(XmasColors.red));
  // The open mouth of the sack.
  canvas.drawOval(Rect.fromCenter(center: c + Offset(0, 4), width: w * .92, height: w * .26), _fill(const Color(0xFF5A0E1C)));
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, w * .2), width: w * .86, height: w * .1), Radius.circular(w * .05)),
    _fill(XmasColors.gold),
  );
  canvas.drawCircle(c + Offset(-w * .22, h * .62), w * .07, _fill(Colors.white.withValues(alpha: .25)));
}

/// An elf's head and shoulders, [s] tall, standing on [base] (Snowball Smash).
void paintElf(Canvas canvas, Offset base, double s, {bool bonked = false}) {
  final head = base + Offset(0, -s * .5);
  // Body.
  final body = RRect.fromRectAndRadius(Rect.fromCenter(center: base + Offset(0, -s * .1), width: s * .62, height: s * .34), Radius.circular(s * .16));
  canvas.drawRRect(body, _fill(XmasColors.green));
  canvas.drawCircle(base + Offset(0, -s * .16), s * .04, _fill(XmasColors.gold));
  // Ears.
  final skin = _fill(XmasColors.skin);
  canvas.drawPath(Path()..moveTo(head.dx - s * .2, head.dy)..lineTo(head.dx - s * .36, head.dy - s * .1)..lineTo(head.dx - s * .18, head.dy + s * .08)..close(), skin);
  canvas.drawPath(Path()..moveTo(head.dx + s * .2, head.dy)..lineTo(head.dx + s * .36, head.dy - s * .1)..lineTo(head.dx + s * .18, head.dy + s * .08)..close(), skin);
  canvas.drawCircle(head, s * .22, skin);
  // Hat with a bobble.
  final hat = Path()
    ..moveTo(head.dx - s * .24, head.dy - s * .08)
    ..quadraticBezierTo(head.dx - s * .1, head.dy - s * .5, head.dx + s * .26, head.dy - s * .46)
    ..quadraticBezierTo(head.dx + s * .1, head.dy - s * .3, head.dx + s * .24, head.dy - s * .08)
    ..close();
  canvas.drawPath(hat, _fill(XmasColors.red));
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: head + Offset(0, -s * .1), width: s * .54, height: s * .1), Radius.circular(s * .05)),
    _fill(XmasColors.snow),
  );
  canvas.drawCircle(head + Offset(s * .27, -s * .46), s * .06, _fill(XmasColors.snow));
  // Face.
  final ink = _fill(XmasColors.ink);
  if (bonked) {
    final x = Paint()
      ..color = XmasColors.ink
      ..strokeWidth = s * .03
      ..strokeCap = StrokeCap.round;
    for (final dx in [-s * .08, s * .08]) {
      canvas.drawLine(head + Offset(dx - s * .03, -s * .03), head + Offset(dx + s * .03, s * .03), x);
      canvas.drawLine(head + Offset(dx - s * .03, s * .03), head + Offset(dx + s * .03, -s * .03), x);
    }
  } else {
    canvas.drawCircle(head + Offset(-s * .08, 0), s * .03, ink);
    canvas.drawCircle(head + Offset(s * .08, 0), s * .03, ink);
  }
  canvas.drawCircle(head + Offset(-s * .13, s * .07), s * .035, _fill(const Color(0xFFFF8FA3)));
  canvas.drawCircle(head + Offset(s * .13, s * .07), s * .035, _fill(const Color(0xFFFF8FA3)));
  canvas.drawArc(Rect.fromCenter(center: head + Offset(0, s * .07), width: s * .12, height: s * .08), 0, pi, false,
      Paint()
        ..color = XmasColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .022
        ..strokeCap = StrokeCap.round);
}

/// A snowman's head and shoulders, [s] tall, standing on [base] (the one not to hit).
void paintSnowman(Canvas canvas, Offset base, double s) {
  final snow = _fill(XmasColors.snow);
  canvas.drawCircle(base + Offset(0, -s * .12), s * .28, snow);
  final head = base + Offset(0, -s * .5);
  canvas.drawCircle(head, s * .2, snow);
  // Scarf.
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: base + Offset(0, -s * .32), width: s * .42, height: s * .08), Radius.circular(s * .04)),
    _fill(XmasColors.blue),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(base.dx + s * .08, base.dy - s * .32, s * .08, s * .2), Radius.circular(s * .04)),
    _fill(XmasColors.blue),
  );
  // Top hat.
  final hat = _fill(XmasColors.ink);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: head + Offset(0, -s * .17), width: s * .44, height: s * .06), Radius.circular(s * .03)), hat);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: head + Offset(0, -s * .3), width: s * .28, height: s * .24), Radius.circular(s * .05)), hat);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: head + Offset(0, -s * .22), width: s * .28, height: s * .05), Radius.circular(s * .02)), _fill(XmasColors.red));
  // Face: coal eyes, carrot nose, a frown (hitting him is a foul).
  canvas.drawCircle(head + Offset(-s * .07, -s * .04), s * .03, hat);
  canvas.drawCircle(head + Offset(s * .07, -s * .04), s * .03, hat);
  canvas.drawPath(
    Path()
      ..moveTo(head.dx - s * .01, head.dy + s * .0)
      ..lineTo(head.dx + s * .16, head.dy + s * .04)
      ..lineTo(head.dx - s * .01, head.dy + s * .06)
      ..close(),
    _fill(const Color(0xFFFF8A2A)),
  );
  for (final b in [-.1, 0.0, .1]) {
    canvas.drawCircle(base + Offset(0, -s * (.16 - b)), s * .025, hat);
  }
}

/// A snow hole: a dark rounded opening in a snow bank, [w] wide, centred at [c].
void paintSnowHole(Canvas canvas, Offset c, double w) {
  canvas.drawOval(Rect.fromCenter(center: c, width: w, height: w * .34), _fill(const Color(0xFF13204A)));
  canvas.drawOval(Rect.fromCenter(center: c + Offset(0, -w * .03), width: w * .86, height: w * .22), _fill(const Color(0xFF070D24)));
}

/// The snow lip in front of a hole, drawn over whatever pops out of it.
void paintSnowLip(Canvas canvas, Offset c, double w) {
  final lip = Path()
    ..moveTo(c.dx - w * .52, c.dy)
    ..quadraticBezierTo(c.dx, c.dy + w * .3, c.dx + w * .52, c.dy)
    ..lineTo(c.dx + w * .52, c.dy + w * .28)
    ..quadraticBezierTo(c.dx, c.dy + w * .4, c.dx - w * .52, c.dy + w * .28)
    ..close();
  canvas.drawPath(lip, _fill(XmasColors.snow));
  canvas.drawOval(Rect.fromCenter(center: c + Offset(-w * .2, w * .14), width: w * .18, height: w * .05), _fill(XmasColors.ice));
}

/// A Christmas tree filling [size]: three rounded tiers, a trunk and a star on top.
void paintTree(Canvas canvas, Size size, {double starGlow = 0}) {
  final w = size.width, h = size.height, cx = w / 2;
  final trunk = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, h * .9), width: w * .14, height: h * .12), const Radius.circular(10));
  canvas.drawRRect(trunk, _fill(const Color(0xFF7A4A2A)));
  final tiers = [
    (top: h * .1, bottom: h * .42, half: w * .26),
    (top: h * .28, bottom: h * .64, half: w * .36),
    (top: h * .46, bottom: h * .86, half: w * .46),
  ];
  for (final t in tiers.reversed) {
    final path = Path()
      ..moveTo(cx, t.top)
      ..quadraticBezierTo(cx + t.half * .3, t.top + (t.bottom - t.top) * .3, cx + t.half, t.bottom - 12)
      ..quadraticBezierTo(cx + t.half + 4, t.bottom + 4, cx + t.half - 18, t.bottom + 2)
      ..quadraticBezierTo(cx, t.bottom + 18, cx - t.half + 18, t.bottom + 2)
      ..quadraticBezierTo(cx - t.half - 4, t.bottom + 4, cx - t.half, t.bottom - 12)
      ..quadraticBezierTo(cx - t.half * .3, t.top + (t.bottom - t.top) * .3, cx, t.top)
      ..close();
    canvas.drawShadow(path, Colors.black, 6, false);
    canvas.drawPath(path, _fill(XmasColors.pineLight));
    // Snow on the tier's edge.
    canvas.drawPath(
      Path()
        ..moveTo(cx - t.half + 10, t.bottom - 2)
        ..quadraticBezierTo(cx, t.bottom + 14, cx + t.half - 10, t.bottom - 2),
      Paint()
        ..color = XmasColors.snow.withValues(alpha: .85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
  }
  // The star.
  final star = Path();
  final sc = Offset(cx, h * .08), r = w * .07;
  for (var i = 0; i < 10; i++) {
    final a = -pi / 2 + i * pi / 5, rr = i.isEven ? r : r * .45;
    final p = sc + Offset(cos(a) * rr, sin(a) * rr);
    i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
  }
  star.close();
  if (starGlow > 0) canvas.drawCircle(sc, r * 1.6, _fill(XmasColors.gold.withValues(alpha: .25 * starGlow)));
  canvas.drawPath(
    star,
    Paint()
      ..color = XmasColors.gold
      ..strokeJoin = StrokeJoin.round,
  );
}

/// A tree bulb, [r] in radius: dim when off, bright with a halo ring when lit.
void paintBulb(Canvas canvas, Offset c, double r, Color colour, {bool lit = false}) {
  // The cap.
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, -r * 1.02), width: r * .6, height: r * .36), Radius.circular(r * .12)),
    _fill(const Color(0xFFB8BCC8)),
  );
  if (lit) {
    canvas.drawCircle(c, r * 1.45, _fill(colour.withValues(alpha: .28)));
    canvas.drawCircle(c, r * 1.2, _fill(colour.withValues(alpha: .4)));
  }
  canvas.drawShadow(Path()..addOval(Rect.fromCircle(center: c, radius: r)), Colors.black, 3, false);
  canvas.drawCircle(c, r, _fill(lit ? Color.lerp(colour, Colors.white, .25)! : Color.lerp(colour, Colors.black, .45)!));
  canvas.drawCircle(c + Offset(-r * .32, -r * .32), r * .26, _fill(Colors.white.withValues(alpha: lit ? .8 : .25)));
}

/// A house roof with a chimney, for Sleigh Dash. The chimney is [chimney] (a rect in board
/// units); the roof sits under it down to [floor].
void paintChimneyHouse(Canvas canvas, Rect chimney, double floor, {Color roof = XmasColors.redDark}) {
  final houseW = chimney.width * 2.6;
  final roofTop = chimney.bottom;
  final house = RRect.fromRectAndRadius(
    Rect.fromLTWH(chimney.center.dx - houseW / 2, roofTop + 30, houseW, floor - roofTop - 30 + 40),
    const Radius.circular(12),
  );
  canvas.drawRRect(house, _fill(const Color(0xFF2A2350)));
  // Windows, warm and lit.
  final win = _fill(const Color(0xFFFFD678));
  for (var y = roofTop + 52; y < floor - 20; y += 46) {
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(house.left + 14, y, 20, 22), const Radius.circular(6)), win);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(house.right - 34, y, 20, 22), const Radius.circular(6)), win);
  }
  // The roof: a rounded triangle with snow on it.
  final roofPath = Path()
    ..moveTo(house.left - 12, roofTop + 36)
    ..quadraticBezierTo(chimney.center.dx, roofTop - 34, house.right + 12, roofTop + 36)
    ..quadraticBezierTo(chimney.center.dx, roofTop + 30, house.left - 12, roofTop + 36)
    ..close();
  canvas.drawPath(roofPath, _fill(roof));
  canvas.drawPath(
    Path()
      ..moveTo(house.left - 8, roofTop + 30)
      ..quadraticBezierTo(chimney.center.dx, roofTop - 30, house.right + 8, roofTop + 30),
    Paint()
      ..color = XmasColors.snow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round,
  );
  // The chimney: bricks with a snowy cap.
  final ch = RRect.fromRectAndRadius(chimney, const Radius.circular(8));
  paintSoftShadow(canvas, ch, dy: 4, alpha: .3);
  canvas.drawRRect(ch, _fill(XmasColors.brick));
  final mortar = Paint()
    ..color = const Color(0xFF7E2E27)
    ..strokeWidth = 2;
  for (var y = chimney.top + 22.0; y < chimney.bottom - 4; y += 16) {
    canvas.drawLine(Offset(chimney.left + 4, y), Offset(chimney.right - 4, y), mortar);
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(chimney.left - 6, chimney.top - 4, chimney.width + 12, 16), const Radius.circular(8)),
    _fill(XmasColors.snow),
  );
}

/// A hanging snow cloud (Sleigh Dash's top obstacles), from the top of the board down to
/// [bottom], [w] wide, centred on [x].
void paintStormCloud(Canvas canvas, double x, double w, double bottom) {
  final body = RRect.fromRectAndCorners(
    Rect.fromLTWH(x - w / 2, -40, w, bottom + 40 - 16),
    bottomLeft: const Radius.circular(20),
    bottomRight: const Radius.circular(20),
  );
  final c = _fill(const Color(0xFF3B4A86));
  canvas.drawRRect(body, c);
  for (final dx in [-w * .32, 0.0, w * .32]) {
    canvas.drawCircle(Offset(x + dx, bottom - 18), w * .3, c);
  }
  final light = _fill(const Color(0xFF5367A8));
  canvas.drawCircle(Offset(x - w * .2, bottom - 26), w * .14, light);
  // Icicles.
  final ice = _fill(XmasColors.ice);
  for (final dx in [-w * .3, -w * .05, w * .25]) {
    canvas.drawPath(
      Path()
        ..moveTo(x + dx - 5, bottom - 4)
        ..lineTo(x + dx + 5, bottom - 4)
        ..lineTo(x + dx, bottom + 10)
        ..close(),
      ice,
    );
  }
}

/// Santa's sleigh with a reindeer in front, centred at [c] (board units), tilted by [tilt].
void paintSleigh(Canvas canvas, Offset c, {double tilt = 0, double t = 0}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(tilt);
  // Reindeer, out front.
  final deer = _fill(const Color(0xFF9A5B34));
  final legSwing = sin(t * 14) * 4;
  final leg = Paint()
    ..color = const Color(0xFF6B3D22)
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(const Offset(30, -4), Offset(26 + legSwing, 8), leg);
  canvas.drawLine(const Offset(44, -4), Offset(48 - legSwing, 8), leg);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(37, -10), width: 28, height: 14), const Radius.circular(7)), deer);
  canvas.drawCircle(const Offset(54, -20), 7, deer);
  canvas.drawCircle(const Offset(60, -19), 3.2, _fill(XmasColors.red)); // the red nose
  final antler = Paint()
    ..color = const Color(0xFFE8D2A6)
    ..strokeWidth = 2.5
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  canvas.drawPath(Path()..moveTo(52, -26)..quadraticBezierTo(48, -36, 54, -40), antler);
  canvas.drawLine(const Offset(37, -10), const Offset(16, -8), Paint()
    ..color = XmasColors.gold
    ..strokeWidth = 2);
  // The sleigh: a red body on a gold runner.
  final runner = Paint()
    ..color = XmasColors.gold
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  canvas.drawPath(Path()..moveTo(-32, 12)..lineTo(14, 12)..quadraticBezierTo(24, 12, 22, 2), runner);
  final body = RRect.fromRectAndCorners(
    const Rect.fromLTWH(-34, -14, 48, 22),
    topLeft: const Radius.circular(14),
    bottomLeft: const Radius.circular(10),
    bottomRight: const Radius.circular(10),
    topRight: const Radius.circular(6),
  );
  paintSoftShadow(canvas, body, dy: 4, alpha: .3);
  canvas.drawRRect(body, _fill(XmasColors.red));
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-30, -6, 40, 4), const Radius.circular(2)), _fill(XmasColors.gold));
  // Santa: a red coat, a white beard and a hat.
  canvas.drawCircle(const Offset(-14, -20), 9, _fill(XmasColors.red));
  canvas.drawCircle(const Offset(-12, -30), 7, _fill(XmasColors.skin));
  canvas.drawCircle(const Offset(-10, -25), 5, _fill(XmasColors.snow));
  canvas.drawPath(Path()..moveTo(-19, -33)..quadraticBezierTo(-14, -46, -3, -36)..close(), _fill(XmasColors.red));
  canvas.drawCircle(const Offset(-21, -36), 2.6, _fill(XmasColors.snow));
  // A bag of presents in the back.
  canvas.drawCircle(const Offset(-28, -16), 8, _fill(XmasColors.green));
  canvas.restore();
}

/// The snowy ground along the bottom of a board.
void paintSnowGround(Canvas canvas, double w, double top, double h) {
  final path = Path()..moveTo(0, top + 10);
  for (var x = 0.0; x <= w; x += 40) {
    path.quadraticBezierTo(x + 20, top - 4, x + 40, top + 10);
  }
  path
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(path, _fill(XmasColors.snow));
}
