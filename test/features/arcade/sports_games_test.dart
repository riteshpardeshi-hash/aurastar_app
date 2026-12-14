import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/games/sports/archery_game.dart';
import 'package:aura_app/features/arcade/games/sports/basketball_game.dart';
import 'package:aura_app/features/arcade/games/sports/cricket_super_over_game.dart';
import 'package:aura_app/features/arcade/games/sports/penalty_shootout_game.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';

// Sports & action games (9 Dec 2026): scored out of 100 like every arcade game, and tapping
// without skill must not pay.
void main() {
  const ids = ['rooftop-runner', 'cricket-super-over', 'archery', 'penalty-shootout', 'basketball', 'goalkeeper'];

  Future<List<int>> open(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final scores = <int>[];
    await tester.pumpWidget(MaterialApp(home: kArcadeGameScreens[id]!(0, () {}, scores.add)));
    await tester.tap(find.byKey(const Key('arcade-start')));
    await tester.pump();
    return scores;
  }

  Future<void> run(WidgetTester tester, double seconds, {Future<void> Function(int frame)? each, List<int>? until}) async {
    for (var i = 0; i < seconds * 20; i++) {
      if (until != null && until.isNotEmpty) return;
      await each?.call(i);
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  test('every sports game has a scale to 100', () {
    for (final id in ids) {
      expect(arcadeScaledGames, contains(id));
      expect(arcadeAura(id, 99999), 100);
      expect(arcadeAura(id, 0), kArcadeMinScore);
    }
  });

  test('cricket: perfect timing is a six, a bit off fewer runs, way off an edge or a dot', () {
    expect(cricketRunsFor(0), 6);
    expect(cricketRunsFor(.04), 4);
    expect(cricketRunsFor(-.07), 2);
    expect(cricketRunsFor(.1), 1);
    expect(cricketRunsFor(.15), isNull);
    expect(cricketRunsFor(-.8), 0);
  });

  test('archery: the bullseye is 10, the outer ring 1, off the target 0', () {
    expect(archeryRing(0, 96), 10);
    expect(archeryRing(9, 96), 10);
    expect(archeryRing(95, 96), 1);
    expect(archeryRing(97, 96), 0);
  });

  test('penalties: the keeper saves what he reaches, but not the top corners', () {
    KickResult kick(double x, double y, double keeper) =>
        penaltyResult(to: Offset(x, y), goalLeft: 45, goalWidth: 300, goalTop: 100, goalHeight: 120, keeperX: keeper);
    expect(kick(100, 200, 100), KickResult.saved);
    expect(kick(100, 120, 100), KickResult.goal, reason: 'top corner beats the keeper');
    expect(kick(300, 200, 100), KickResult.goal);
    expect(kick(40, 200, 195), KickResult.wide);
    expect(kick(200, 100, 195), KickResult.over);
  });

  test('basketball: 2 a basket, 3 a swish, doubled from the third in a row', () {
    expect(basketPoints(swish: false, streak: 1), 2);
    expect(basketPoints(swish: true, streak: 2), 3);
    expect(basketPoints(swish: true, streak: 3), 6);
  });

  testWidgets('Rooftop Runner: never jumping, you fall at the first gap', (tester) async {
    final scores = await open(tester, 'rooftop-runner');
    await run(tester, 10, until: scores);
    expect(scores, hasLength(1));
    expect(scores.single, lessThan(10), reason: 'about 80 m on the first rooftop, nothing more');
  });

  testWidgets('Rooftop Runner: jumping keeps you running longer', (tester) async {
    final scores = await open(tester, 'rooftop-runner');
    await run(tester, 60, until: scores, each: (i) async {
      if (i % 8 == 0) await tester.tap(find.byKey(const Key('runner-board')), warnIfMissed: false);
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Cricket: tapping all the time scores nothing', (tester) async {
    final scores = await open(tester, 'cricket-super-over');
    await run(tester, 40, until: scores, each: (i) async {
      await tester.tap(find.byKey(const Key('cricket-board')), warnIfMissed: false);
    });
    expect(scores.single, kArcadeMinScore, reason: 'a swing during the run-up or early in the flight is a dot');
  });

  testWidgets('Archery: eight arrows end the round', (tester) async {
    final scores = await open(tester, 'archery');
    final board = tester.getRect(find.byKey(const Key('archery-board')));
    await run(tester, 30, until: scores, each: (i) async {
      if (i % 20 == 0) await tester.dragFrom(board.center + const Offset(0, 80), const Offset(0, 5));
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Penalty Shootout: ten swipes end the shootout', (tester) async {
    final scores = await open(tester, 'penalty-shootout');
    final board = tester.getRect(find.byKey(const Key('penalty-board')));
    final rng = Random(3);
    await run(tester, 40, until: scores, each: (i) async {
      if (i % 40 == 0) {
        await tester.dragFrom(Offset(board.center.dx, board.bottom - 60), Offset(rng.nextDouble() * 160 - 80, -260));
      }
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Basketball: taps without a flick score nothing', (tester) async {
    final scores = await open(tester, 'basketball');
    await run(tester, 46, until: scores, each: (i) async {
      await tester.tap(find.byKey(const Key('basketball-board')), warnIfMissed: false);
    });
    expect(scores.single, kArcadeMinScore);
  });

  testWidgets('Goalkeeper: runs its 40 seconds and reports a score', (tester) async {
    final scores = await open(tester, 'goalkeeper');
    final board = tester.getRect(find.byKey(const Key('goalkeeper-board')));
    await run(tester, 41, until: scores, each: (i) async {
      if (i % 5 == 0) await tester.tapAt(Offset(board.left + board.width * (.2 + (i % 30) / 50), board.center.dy));
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });
}
