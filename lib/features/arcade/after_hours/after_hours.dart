import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/widgets/app_network_image.dart';
import '../widgets/game_card.dart';

/// "After Hours" (client, 29 Dec 2026): brushed metal lit violet and blue on pure black. Every game
/// wears it except the Christmas ones ([wearsAfterHours]). What moves in a game is drawn, so it is
/// sharp at any size; a card shows the game's picture ([AfterHoursArt]). Dark in both phone modes: the design exists only in dark.
abstract final class AfterHours {
  static const page = Color(0xFF000000);
  static const panel = Color(0xFF0E0B16);
  static const line = Color(0xFF2E2740);
  static const ink = Color(0xFFFFFFFF);
  static const mute = Color(0xFFAAA4BC);
  static const magenta = Color(0xFFE23BD0);
  static const violet = Color(0xFFA24BFF);
  static const blue = Color(0xFF4B74FF);
  static const bad = Color(0xFFFF6577);
  static const good = Color(0xFF36DCA2);

  /// Pale gold: the best hit, the prize.
  static const gold = Color(0xFFFFD98A);
  static const ice = Color(0xFFB9C6FF);

  // The boards: metal things on a dark floor.
  static const silver = Color(0xFFE9E6F2);
  static const steel = Color(0xFF8D889C);
  static const gun = Color(0xFF24202F);
  static const floor = Color(0xFF1D1238);
  static const floorDeep = Color(0xFF0C0914);

  /// Where a ball in the air will land: light, as a dark shadow is lost on these floors.
  static const shadow = Color(0x8CA24BFF);

  /// Night sky down to a violet horizon, then a floor that fades into the dark (4 stops).
  static const field = [Color(0xFF000000), Color(0xFF2B1550), Color(0xFF231640), floorDeep];

  /// Light status bar icons, also when the phone is in light mode.
  static final overlay = SystemUiOverlayStyle.light.copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: page,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static const title = TextStyle(
    color: ink,
    fontFamily: 'ClashDisplay',
    fontWeight: FontWeight.w700,
    fontStyle: FontStyle.italic,
    wordSpacing: 4,
  );

  /// The Arcade page's headlines and card titles: tall, narrow, leaning.
  static const poster = TextStyle(
    color: ink,
    fontFamily: 'BarlowCondensed',
    fontWeight: FontWeight.w800,
    fontStyle: FontStyle.italic,
    height: 1.05,
  );
  static const label = TextStyle(
    color: mute,
    fontFamily: 'SpaceGrotesk',
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );

  /// Black with two slanted beams of violet light that drift slowly; [glow] (0 to 1) turns them up.
  static void paintBackdrop(Canvas canvas, Size size, double t, {double glow = 0}) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = page);
    void beam(double x, double width, Color color, double alpha) {
      final path = Path()
        ..moveTo(x + h * .55, 0)
        ..lineTo(x + width + h * .55, 0)
        ..lineTo(x + width - h * .1, h)
        ..lineTo(x - h * .1, h)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }

    final up = 1 + glow;
    beam(w * (.18 + .03 * math.sin(t * .35)), w * .34, violet, .2 * up);
    beam(w * (-.42 + .04 * math.cos(t * .3)), w * .22, magenta, .13 * up);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 1.25),
          radius: .9,
          colors: [violet.withValues(alpha: .16 * up), violet.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
  }

  /// Soft light around [c]; no blur filter, so it stays cheap every frame.
  static void paintGlow(Canvas canvas, Offset c, double r, Color color, double strength) {
    if (strength <= 0) return;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: (.75 * strength).clamp(0, 1)),
            color.withValues(alpha: (.28 * strength).clamp(0, 1)),
            color.withValues(alpha: 0),
          ],
          stops: const [0, .45, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  /// One machined ring: brushed face, a lit upper edge and a dark lower one.
  static void paintRing(Canvas canvas, Offset c, double r, double width, double angle, {double lit = 0}) {
    final box = Rect.fromCircle(center: c, radius: r + width);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = SweepGradient(
          transform: GradientRotation(angle),
          colors: [
            silver,
            gun,
            Color.lerp(steel, blue, .2 + .8 * lit)!,
            silver,
            Color.lerp(gun, violet, .12 + .88 * lit)!,
            steel,
            Color.lerp(gun, magenta, .12 + .88 * lit)!,
            silver,
          ],
          stops: const [0, .13, .27, .38, .55, .68, .86, 1],
        ).createShader(box),
    );
    void edge(double radius, bool outer) => canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.8, width * .09)
        ..shader = LinearGradient(
          begin: outer ? Alignment.topLeft : Alignment.bottomRight,
          end: outer ? Alignment.bottomRight : Alignment.topLeft,
          colors: [Colors.white.withValues(alpha: .95), gun, Colors.black],
        ).createShader(box),
    );
    edge(r + width / 2, true);
    edge(r - width / 2, false);
  }

  /// The Aura target: two rings and a turned metal centre, as on the card.
  static void paintTarget(Canvas canvas, Offset c, double r, double t, {double lit = 0}) {
    canvas.drawCircle(c, r * .96, Paint()..color = const Color(0xF2050308));
    paintRing(canvas, c, r * .86, r * .24, t * .5, lit: lit);
    paintRing(canvas, c, r * .49, r * .2, -t * .7 + 1, lit: lit);
    final knob = Rect.fromCircle(center: c, radius: r * .24);
    canvas.drawCircle(
      c,
      r * .24,
      Paint()
        ..shader = SweepGradient(
          transform: GradientRotation(t * .3),
          colors: [
            for (var i = 0; i <= 8; i++) i.isEven ? silver : Color.lerp(steel, violet, .25 + .5 * lit)!,
          ],
        ).createShader(knob),
    );
    canvas.drawCircle(c, r * .05, Paint()..color = gun);
  }

  /// A metal ball, lit from the upper left, with a violet rim.
  static void paintBall(Canvas canvas, Offset c, double r) => canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.35, -.4),
        radius: .95,
        colors: [Color(0xFFFFFFFF), silver, steel, Color(0xFF5B34A8)],
        stops: [0, .35, .75, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r)),
  );

  // The bolt, on a box from -1 to 1.
  static const _bolt = [
    Offset(.36, -1),
    Offset(-.56, .14),
    Offset(-.06, .08),
    Offset(-.36, 1),
    Offset(.58, -.24),
    Offset(.1, -.17),
  ];

  /// The same outline, [d] further in.
  static List<Offset> _inset(List<Offset> p, double d) {
    Offset normal(Offset a, Offset b) {
      final v = b - a;
      return Offset(v.dy, -v.dx) / v.distance;
    }

    return [
      for (var i = 0; i < p.length; i++)
        () {
          final before = p[(i - 1 + p.length) % p.length], here = p[i], after = p[(i + 1) % p.length];
          final n1 = normal(before, here), n2 = normal(here, after);
          // Where the two moved edges meet.
          return here + (n1 + n2) * (d / (1 + n1.dx * n2.dx + n1.dy * n2.dy));
        }(),
    ];
  }

  /// The metal bolt: a brushed face inside bevelled edges that catch the light. [lit] 0 is cold
  /// steel, 1 is charged. A shine crosses it when [sheen] goes from 0 to 1.
  static void paintBolt(Canvas canvas, Offset c, double r, {double lit = 0, double sheen = -1}) {
    Offset at(Offset p) => c + p * r;
    final outer = _bolt.map(at).toList();
    final inner = _inset(_bolt, .085).map(at).toList();
    final box = Rect.fromCircle(center: c, radius: r);
    Path poly(List<Offset> p) => Path()..addPolygon(p, true);

    for (var i = 0; i < outer.length; i++) {
      final j = (i + 1) % outer.length;
      final v = outer[j] - outer[i];
      final n = Offset(-v.dy, v.dx) / v.distance; // out of the bolt
      final light = (n.dx * -.55 + n.dy * -.83 + 1) / 2; // lit from the upper left
      final rim = Color.lerp(n.dx > 0 ? blue : magenta, violet, .35)!;
      final metal = Color.lerp(gun, Colors.white, light)!;
      canvas.drawPath(
        poly([outer[i], outer[j], inner[j], inner[i]]),
        Paint()..color = Color.lerp(metal, rim, ((1 - light) * (.35 + .4 * lit) + lit * .2).clamp(0, 1))!,
      );
    }
    final face = poly(inner);
    canvas.drawPath(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(steel, Colors.white, lit)!,
            Color.lerp(const Color(0xFF6E687E), const Color(0xFFF0DEFF), lit)!,
            Color.lerp(const Color(0xFF565066), const Color(0xFFC58BFF), lit)!,
            Color.lerp(steel, Colors.white, lit)!,
            Color.lerp(const Color(0xFF4A4458), const Color(0xFFFF8FF0), lit)!,
          ],
          stops: const [0, .3, .5, .66, 1],
        ).createShader(box),
    );
    canvas.save();
    canvas.clipPath(face);
    final brush = Paint()..strokeWidth = math.max(.5, r * .008);
    for (var i = 0; i < 26; i++) {
      final y = c.dy - r + r * 2 * i / 26;
      brush.color = (i % 3 == 0 ? Colors.white : Colors.black).withValues(alpha: .1);
      canvas.drawLine(Offset(c.dx - r, y + r * .16), Offset(c.dx + r, y - r * .16), brush);
    }
    if (sheen >= 0 && sheen <= 1) {
      final x = c.dx + r * lerpDouble(-1.4, 1.4, sheen)!;
      canvas.drawPath(
        poly([Offset(x, c.dy - r), Offset(x + r * .3, c.dy - r), Offset(x - r * .1, c.dy + r), Offset(x - r * .4, c.dy + r)]),
        Paint()..color = Colors.white.withValues(alpha: .55),
      );
    }
    canvas.restore();
  }
}

/// Whether [g] wears After Hours: every game but the Christmas ones, which keep their own look.
bool wearsAfterHours(GameCardData g) => g.category != kChristmasCategory;

/// A burst of sparks and a ring where something happened, with an optional "+3".
class AfterHoursBurst {
  final Offset at;
  final double born;
  final Color color;
  final String text;
  final double size;
  const AfterHoursBurst({required this.at, required this.born, required this.color, this.text = '', this.size = 1});

  static const life = .65;

  void paint(Canvas canvas, double t) {
    final p = (t - born) / life;
    if (p < 0 || p >= 1) return;
    final out = Curves.easeOutCubic.transform(p), fade = 1 - p;
    canvas.drawCircle(
      at,
      (18 + 58 * out) * size,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * fade * size
        ..color = color.withValues(alpha: fade * .8),
    );
    final spark = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 14; i++) {
      final a = i * math.pi * 2 / 14 + born * 7;
      final far = (34 + (i * 37 % 40)) * size;
      final dir = Offset(math.cos(a), math.sin(a));
      final head = at + dir * (14 * size + far * out) + Offset(0, 22 * p * p * size);
      spark
        ..strokeWidth = (i.isEven ? 3 : 2) * fade * size
        ..color = Color.lerp(color, Colors.white, i.isEven ? .7 : .1)!.withValues(alpha: fade);
      canvas.drawLine(head, head - dir * 11 * fade * size, spark);
    }
    if (text.isEmpty) return;
    final label = TextPainter(
      text: TextSpan(
        text: text,
        style: AfterHours.title.copyWith(fontSize: 24, color: AfterHours.ink.withValues(alpha: math.min(1, fade * 2))),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, at - Offset(label.width / 2, label.height / 2 + 40 * out));
    label.dispose();
  }
}

/// The game's own picture (`assets/images/arcade/<id>.webp`, drawn by `tool/arcade_art`), on its
/// card, its sheet and the daily pick. A brand's own game shows its product photo.
class AfterHoursArt extends StatelessWidget {
  final GameCardData game;
  const AfterHoursArt({super.key, required this.game});

  static String assetOf(GameCardData game) => 'assets/images/arcade/${game.id}.webp';

  @override
  Widget build(BuildContext context) {
    final image = game.image;
    return LayoutBuilder(
      builder: (context, box) {
        if (game.category != kBrandGamesCategory) {
          return Image.asset(
            assetOf(game),
            width: box.maxWidth,
            height: box.maxHeight,
            fit: BoxFit.cover,
            // The object sits high in the picture: the title goes under it.
            alignment: Alignment.topCenter,
            // Decoded at the size it shows, so a page of them stays light.
            cacheWidth: math.max(1, (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round()),
            excludeFromSemantics: true,
          );
        }
        final side = box.biggest.shortestSide * .54;
        final icon = Icon(game.icon, color: AfterHours.silver, size: side * .7);
        return Stack(
          alignment: const Alignment(0, -.72),
          children: [
            const Positioned.fill(child: CustomPaint(painter: _BackdropPainter())),
            ClipRRect(
              borderRadius: BorderRadius.circular(side * .16),
              child: image == null ? icon : AppNetworkImage(image, width: side, height: side, error: icon),
            ),
          ],
        );
      },
    );
  }
}

/// The page under every game: the beams on black, and light status bar icons.
class AfterHoursPage extends StatelessWidget {
  final Widget child;
  const AfterHoursPage({super.key, required this.child});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: AfterHours.overlay,
    child: Scaffold(
      backgroundColor: AfterHours.page,
      body: Stack(
        children: [
          const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _BackdropPainter()))),
          SafeArea(child: child),
        ],
      ),
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) => AfterHours.paintBackdrop(canvas, size, 0);

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}

/// Back, the run's status and the best score.
class AfterHoursBar extends StatelessWidget {
  final String status;
  final int bestScore;
  final VoidCallback onBack;
  const AfterHoursBar({super.key, required this.status, required this.bestScore, required this.onBack});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            label: 'Back',
            child: GestureDetector(
              key: const Key('arcade-back'),
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AfterHours.panel,
                  shape: BoxShape.circle,
                  border: Border.all(color: AfterHours.line),
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded, color: AfterHours.ink, size: 17),
              ),
            ),
          ),
        ),
      ),
      // A long brand name shrinks instead of pushing the score out.
      Expanded(
        flex: 2,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(status, maxLines: 1, style: AfterHours.label.copyWith(color: AfterHours.ink)),
        ),
      ),
      Expanded(child: Text('BEST $bestScore', textAlign: TextAlign.right, style: AfterHours.label)),
    ],
  );
}

/// [child] at full width, made smaller when it would be taller than its room (a small phone, big
/// text), so nothing is cut off and every answer can be tapped.
class ShrinkToFit extends StatelessWidget {
  final Alignment alignment;
  final Widget child;
  const ShrinkToFit({super.key, this.alignment = Alignment.topCenter, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: SizedBox(width: box.maxWidth, child: child),
    ),
  );
}

/// START RUN / PLAY AGAIN. While [visible] is false it keeps its room, so nothing jumps.
class AfterHoursButton extends StatelessWidget {
  final String label;
  final bool visible;
  final VoidCallback onTap;
  const AfterHoursButton({super.key, required this.label, required this.visible, required this.onTap});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visible,
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 150),
      child: Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFB02AA5), Color(0xFF7C35E0), Color(0xFF3F5FE0)]),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: .35)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: AfterHours.title.copyWith(fontSize: 18, letterSpacing: .6)),
            ),
          ),
        ),
      ),
    ),
  );
}
