import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/games/weme/half_half_game.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';

// WeMe brand games (9 Dec 2026): scored out of 100 like every arcade game, and pressing all the
// time must not pay.
void main() {
  Future<List<int>> open(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scores = <int>[];
    await tester.pumpWidget(MaterialApp(home: kArcadeGameScreens[id]!(0, () {}, scores.add)));
    await tester.tap(find.byKey(const Key('arcade-start')));
    await tester.pump();
    return scores;
  }

  Future<void> run(WidgetTester tester, double seconds, {Future<void> Function(int frame)? each}) async {
    for (var i = 0; i < seconds * 20; i++) {
      await each?.call(i);
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  test('a perfect half scores 10; far off scores nothing', () {
    expect(halfHalfPoints(50), 10);
    expect(halfHalfPoints(52), 8);
    expect(halfHalfPoints(80), 0);
  });

  test('every WeMe game has a scale to 100', () {
    for (final id in ['weme-flavour-catch', 'weme-pass-the-packet', 'weme-pack-the-crunch', 'weme-half-half']) {
      expect(arcadeScaledGames, contains(id));
      expect(arcadeAura(id, 99999), 100);
      expect(arcadeAura(id, 0), kArcadeMinScore);
    }
  });

  testWidgets('Flavour Catch runs its 45 seconds and reports a score', (tester) async {
    final scores = await open(tester, 'weme-flavour-catch');
    final board = find.byKey(const Key('weme-catch-board'));
    final rect = tester.getRect(board);
    await run(tester, 46, each: (i) async {
      if (i % 10 == 0) await tester.tapAt(Offset(rect.left + rect.width * (.2 + (i % 60) / 100), rect.center.dy));
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
    expect(find.byKey(const Key('arcade-score')), findsOneWidget);
  });

  testWidgets('Pass the Packet: tapping all the time earns nothing', (tester) async {
    final scores = await open(tester, 'weme-pass-the-packet');
    await run(tester, 31, each: (i) async {
      await tester.tap(find.byKey(const Key('weme-pass-board')), warnIfMissed: false);
    });
    expect(scores.single, lessThanOrEqualTo(5), reason: 'early grabs cost more than lucky ones earn');
  });

  testWidgets('Pack the Crunch: the run ends when the lives run out', (tester) async {
    final scores = await open(tester, 'weme-pack-the-crunch');
    await run(tester, 120, each: (i) async {
      if (scores.isEmpty) await tester.tap(find.byKey(const Key('weme-pack-board')), warnIfMissed: false);
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Half for You, Half for Me: ten cuts end the run', (tester) async {
    final scores = await open(tester, 'weme-half-half');
    final rng = Random(4);
    await run(tester, 40, each: (i) async {
      if (scores.isEmpty && i % 7 == rng.nextInt(7)) {
        await tester.tap(find.byKey(const Key('weme-half-board')), warnIfMissed: false);
      }
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });
}
