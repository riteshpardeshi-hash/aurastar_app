import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';

// The client's pick for the profile (G1 "Your galaxy", 30 Nov 2026): you are
// the glowing core and each of your ranks is a planet — the better the rank,
// the closer it orbits. Aura Arena colours only (purple → blue).

const galaxyPurple = Color(0xFF7B2CBF);
const galaxyMagenta = Color(0xFFB62FD6);
const galaxyBlue = Color(0xFF2F7BFF);
const galaxyLilac = Color(0xFFD4A8FF);

/// One rank shown as a planet.
class GalaxyPlanet {
  final String key;
  final String label;
  final int? rank;
  final VoidCallback onTap;

  const GalaxyPlanet({
    required this.key,
    required this.label,
    required this.rank,
    required this.onTap,
  });

  /// 0 = inner orbit (#1), 1 = middle (#2–#3), 2 = outer (everything else).
  int get orbit => switch (rank) {
    1 => 0,
    2 || 3 => 1,
    _ => 2,
  };
}

class ProfileGalaxy extends StatefulWidget {
  final Widget avatar;
  final List<GalaxyPlanet> planets;
  final double height;

  const ProfileGalaxy({
    super.key,
    required this.avatar,
    required this.planets,
    this.height = 320,
  });

  /// Planets slowly orbit you (client, 30 Nov 2026). Off under `flutter test`
  /// (an endless animation never lets pumpAndSettle settle) and when the OS
  /// asks for less motion.
  static bool spin = !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<ProfileGalaxy> createState() => _ProfileGalaxyState();
}

class _ProfileGalaxyState extends State<ProfileGalaxy>
    with SingleTickerProviderStateMixin {
  // Three orbits, one per tier, each drawn and each with its planets on it
  // (client, 30 Nov 2026): #1 on the bright inner ring, #2–#3 on the middle
  // ring, everything else on the dashed outer ring. Fractions of the
  // galaxy's radius, far enough apart to read as three separate orbits and
  // with the inner one clear of your photo.
  static const _orbitRadius = [0.65, 0.825, 1.0];

  // Starting spots in rank order (best first), degrees clockwise from
  // 3 o'clock: upper right, upper left, lower right, lower left, top, bottom.
  static const _firstAngle = -34.0;

  /// Planets are spread evenly around you (client, 30 Nov 2026): with n
  /// planets, 360/n degrees apart, starting upper right, in rank order.
  static double _angleFor(int i, int n) => _firstAngle + 360.0 * i / n;

  // The whole system turns together, once a minute: planets on different
  // orbits at different speeds kept bumping into each other on the phone.
  static const _turnsPerLoop = [1.0, 1.0, 1.0];

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lessMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (ProfileGalaxy.spin && !lessMotion) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.height;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final center = Offset(w / 2, height / 2);
          // Leave room for the labels under the outer planets.
          final maxR = math.min(w / 2 - 40, height / 2 - 24);
          const sizes = [44.0, 38.0, 32.0];

          final ordered = [...widget.planets]
            ..sort((a, b) => (a.rank ?? 1 << 30).compareTo(b.rank ?? 1 << 30));

          final background = <Widget>[
            Positioned.fill(
              child: CustomPaint(
                painter: _OrbitPainter([
                  for (final f in _orbitRadius) maxR * f,
                ]),
              ),
            ),
            Positioned(
              left: center.dx - 46,
              top: center.dy - 46,
              child: Container(
                width: 92,
                height: 92,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment(-0.3, -0.4),
                    colors: [
                      Color(0xFFE6CFFF),
                      Color(0xFF9B4DCA),
                      Color(0xFF2F1B78),
                      Color(0xFF140A3A),
                    ],
                    stops: [0.0, 0.45, 0.8, 1.0],
                  ),
                  boxShadow: [
                    BoxShadow(color: Color(0xB3B62FD6), blurRadius: 40),
                    BoxShadow(color: Color(0x592F7BFF), blurRadius: 80),
                  ],
                ),
                alignment: Alignment.center,
                child: widget.avatar,
              ),
            ),
          ];

          return AnimatedBuilder(
            animation: _spin,
            builder: (context, _) {
              final planets = <Widget>[];
              for (var i = 0; i < ordered.length; i++) {
                final p = ordered[i];
                final r = maxR * _orbitRadius[p.orbit];
                final size = sizes[p.orbit];
                final a =
                    _angleFor(i, ordered.length) * math.pi / 180 +
                    2 * math.pi * _spin.value * _turnsPerLoop[p.orbit];
                final pos = center + Offset(math.cos(a) * r, math.sin(a) * r);
                planets.add(
                  Positioned(
                    left: pos.dx - 34,
                    top: pos.dy - size / 2,
                    width: 68,
                    child: _Planet(planet: p, size: size),
                  ),
                );
              }
              return Stack(
                clipBehavior: Clip.none,
                children: [...background, ...planets],
              );
            },
          );
        },
      ),
    );
  }
}

class _Planet extends StatelessWidget {
  final GalaxyPlanet planet;
  final double size;

  const _Planet({required this.planet, required this.size});

  @override
  Widget build(BuildContext context) {
    final best = planet.rank == 1;
    return GestureDetector(
      key: Key('galaxy-planet-${planet.key}'),
      onTap: planet.onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.3, -0.4),
                colors: [
                  Color(0x40FFFFFF),
                  Color(0x8C7B2CBF),
                  Color(0xFF1A0F33),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
              border: Border.all(
                color: galaxyLilac.withValues(alpha: best ? 0.95 : 0.5),
                width: best ? 1.6 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: (best ? galaxyLilac : const Color(0xFF9B4DCA))
                      .withValues(alpha: best ? 0.7 : 0.4),
                  blurRadius: best ? 20 : 14,
                ),
              ],
            ),
            child: Text(
              planet.rank == null ? '–' : '#${planet.rank}',
              style: TextStyle(
                fontFamily: 'ClashDisplay',
                fontWeight: FontWeight.w600,
                fontSize: size * 0.32,
                wordSpacing: 3,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            planet.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  final List<double> radii;

  _OrbitPainter(this.radii);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < radii.length; i++) {
      final paint =
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = galaxyLilac.withValues(alpha: i == 0 ? 0.4 : 0.22);
      if (i == radii.length - 1) {
        // Dashed outer orbit.
        const dashes = 72;
        for (var d = 0; d < dashes; d += 2) {
          final a0 = 2 * math.pi * d / dashes;
          final a1 = 2 * math.pi * (d + 1) / dashes;
          canvas.drawArc(
            Rect.fromCircle(center: c, radius: radii[i]),
            a0,
            a1 - a0,
            false,
            paint,
          );
        }
      } else {
        canvas.drawCircle(c, radii[i], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter old) => old.radii != radii;
}
