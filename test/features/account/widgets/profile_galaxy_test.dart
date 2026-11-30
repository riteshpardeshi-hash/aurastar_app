import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/account/widgets/profile_galaxy.dart';

// Client, 30 Nov 2026: the galaxy profile (G1). Planets are your ranks —
// better rank, closer orbit — and they slowly orbit you. Seen on the phone:
// the #1 planet's label ("Amravati 🐐") ran into the profile photo.
void main() {
  final planets = [
    GalaxyPlanet(key: 'city', label: 'Amravati', rank: 1, onTap: () {}),
    GalaxyPlanet(key: 'country', label: 'India', rank: 2, onTap: () {}),
    GalaxyPlanet(key: 'global', label: 'Global', rank: 3, onTap: () {}),
    GalaxyPlanet(key: 'jump', label: 'Jump Rope', rank: 5, onTap: () {}),
  ];

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileGalaxy(
            planets: planets,
            avatar: const SizedBox(key: Key('core'), width: 64, height: 64),
          ),
        ),
      ),
    );
  }

  Rect planetRect(WidgetTester tester, String k) =>
      tester.getRect(find.byKey(Key('galaxy-planet-$k')));

  // Disc sizes by orbit: #1 44, #2–#3 38, the rest 32.
  const half = {'city': 22.0, 'country': 19.0, 'global': 19.0, 'jump': 16.0};
  Offset disc(WidgetTester tester, String k) =>
      planetRect(tester, k).topCenter + Offset(0, half[k]!);

  tearDown(() => ProfileGalaxy.spin = false);

  testWidgets('better rank orbits closer to you', (tester) async {
    ProfileGalaxy.spin = false;
    await pump(tester);
    final core = tester.getCenter(find.byKey(const Key('core')));
    double d(String k) => (disc(tester, k) - core).distance;
    expect(d('city'), lessThan(d('country')));
    expect(d('country'), lessThan(d('jump')));
  });

  testWidgets('three separate orbits, each planet on its own tier\'s ring', (
    tester,
  ) async {
    // Seen on the phone: #2–#3 sat almost on the outer ring, so it looked
    // like two orbits. Each tier now has its own ring, well apart.
    ProfileGalaxy.spin = false;
    await pump(tester);
    final core = tester.getCenter(find.byKey(const Key('core')));
    double d(String k) => (disc(tester, k) - core).distance;
    expect(d('country'), closeTo(d('global'), 0.5)); // same tier, same ring
    expect(d('country') - d('city'), greaterThan(20));
    expect(d('jump') - d('country'), greaterThan(20));
  });

  testWidgets('no planet or its label ever overlaps the photo while orbiting', (
    tester,
  ) async {
    ProfileGalaxy.spin = true;
    await pump(tester);
    final core = tester.getCenter(find.byKey(const Key('core')));
    // The glowing core is a circle of radius 46 around the photo.
    bool hitsCore(Rect r) {
      final nearest = Offset(
        core.dx.clamp(r.left, r.right),
        core.dy.clamp(r.top, r.bottom),
      );
      return (nearest - core).distance < 46;
    }

    for (var step = 0; step < 24; step++) {
      await tester.pump(
        const Duration(milliseconds: 2500),
      ); // 1 min = one full turn
      for (final k in ['city', 'country', 'global', 'jump']) {
        expect(
          hitsCore(planetRect(tester, k)),
          isFalse,
          reason: '$k at step $step rect=${planetRect(tester, k)} core=$core',
        );
      }
    }
  });

  testWidgets('planets never bump into each other while orbiting', (
    tester,
  ) async {
    ProfileGalaxy.spin = true;
    await pump(tester);
    const keys = ['city', 'country', 'global', 'jump'];
    for (var step = 0; step < 24; step++) {
      await tester.pump(const Duration(milliseconds: 2500)); // 1 min = one turn
      for (var i = 0; i < keys.length; i++) {
        for (var j = i + 1; j < keys.length; j++) {
          // The planet discs (top 44 px of each box), not the labels.
          Rect disc(String k) {
            final r = planetRect(tester, k);
            return Rect.fromCenter(
              center: r.topCenter + const Offset(0, 20),
              width: 40,
              height: 40,
            );
          }

          expect(
            disc(keys[i]).overlaps(disc(keys[j])),
            isFalse,
            reason: '${keys[i]} vs ${keys[j]} at step $step',
          );
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('planets are spread evenly around you (equal angles)', (
    tester,
  ) async {
    ProfileGalaxy.spin = false;
    await pump(tester);
    final core = tester.getCenter(find.byKey(const Key('core')));
    final angles = [
      for (final k in ['city', 'country', 'global', 'jump'])
        () {
          final c = disc(tester, k) - core;
          return (math.atan2(c.dy, c.dx) * 180 / math.pi + 360) % 360;
        }(),
    ]..sort();
    for (var i = 0; i < angles.length; i++) {
      final next = i + 1 < angles.length ? angles[i + 1] : angles[0] + 360;
      expect(next - angles[i], closeTo(90, 1), reason: 'gap after planet $i');
    }
  });

  testWidgets('planets move around their orbits', (tester) async {
    ProfileGalaxy.spin = true;
    await pump(tester);
    final before = planetRect(tester, 'city').center;
    await tester.pump(const Duration(seconds: 10));
    expect(planetRect(tester, 'city').center, isNot(before));
    await tester.pumpWidget(const SizedBox());
  });
}
