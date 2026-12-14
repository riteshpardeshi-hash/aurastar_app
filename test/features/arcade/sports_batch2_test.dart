import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/games/sports/bowling_game.dart';
import 'package:aura_app/features/arcade/games/sports/carrom_game.dart';
import 'package:aura_app/features/arcade/games/sports/darts_game.dart';
import 'package:aura_app/features/arcade/games/sports/free_kick_game.dart';
import 'package:aura_app/features/arcade/games/sports/kite_fight_game.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';

// Sports batch 2 (9 Dec 2026): Carrom, Kite Fight, Bowling, Darts, Table Tennis, Free Kick and
// Car Racing, scored out of 100 like every arcade game.
void main() {
  const ids = ['carrom', 'kite-fight', 'bowling', 'darts', 'table-tennis', 'free-kick', 'car-racing'];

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

  Future<void> run(WidgetTester tester, double seconds, List<int> scores, {Future<void> Function(int frame)? each}) async {
    for (var i = 0; i < seconds * 20 && scores.isEmpty; i++) {
      await each?.call(i);
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  test('every batch 2 game has a scale to 100', () {
    for (final id in ids) {
      expect(arcadeScaledGames, contains(id));
      expect(arcadeAura(id, 99999), 100);
      expect(arcadeAura(id, 0), kArcadeMinScore);
    }
  });

  test('carrom: a coin is 1, the queen 3, the striker −1', () {
    expect(carromPoints(coins: 2, queen: false, striker: false), 2);
    expect(carromPoints(coins: 0, queen: true, striker: false), 3);
    expect(carromPoints(coins: 1, queen: false, striker: true), 0);
  });

  test('kite fight: a kite cuts a string it touches, not one it only comes near', () {
    expect(distanceToSegment(const Offset(50, 50), Offset.zero, const Offset(100, 100)), closeTo(0, .001));
    expect(distanceToSegment(const Offset(0, 100), Offset.zero, const Offset(100, 100)), greaterThan(12));
  });

  test('bowling: a strike adds 5, a spare 2, an open frame only its pins', () {
    expect(bowlingPoints(knocked: 10, standing: 0, firstBall: true), 15);
    expect(bowlingPoints(knocked: 3, standing: 0, firstBall: false), 5);
    expect(bowlingPoints(knocked: 7, standing: 3, firstBall: true), 7);
  });

  test('darts: a real board — treble 20, double 20, bull, bullseye, a miss', () {
    const r = 150.0;
    expect(dartScore(const Offset(0, -r * .59), r), (60, 'T20'));
    expect(dartScore(const Offset(0, -r * .96), r), (40, 'D20'));
    expect(dartScore(const Offset(0, -r * .3), r).$1, 20);
    expect(dartScore(const Offset(r * .3, 0), r).$1, 6, reason: '6 is at three o\'clock');
    expect(dartScore(const Offset(0, 4), r), (50, 'BULLSEYE'));
    expect(dartScore(const Offset(0, 12), r), (25, 'BULL'));
    expect(dartScore(const Offset(0, r + 5), r), (0, 'MISS'));
  });

  test('free kick: a straight swipe has no curl; a bowed one bends', () {
    expect(swipeCurl(const [Offset(0, 100), Offset(0, 50), Offset(0, 0)]), 0);
    expect(swipeCurl(const [Offset(0, 100), Offset(-20, 50), Offset(0, 0)]), greaterThan(0));
    expect(swipeCurl(const [Offset(0, 100), Offset(20, 50), Offset(0, 0)]), lessThan(0));
  });

  testWidgets('Carrom: ten strikes end the game', (tester) async {
    final scores = await open(tester, 'carrom');
    final board = tester.getRect(find.byKey(const Key('carrom-board')));
    final striker = board.topLeft + Offset(board.width / 2, 330 * board.width / 390);
    await run(tester, 120, scores, each: (i) async {
      if (i % 60 == 0) await tester.dragFrom(striker, Offset((i % 120 == 0 ? 20 : -20), 100));
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Kite Fight: runs its 45 seconds and reports a score', (tester) async {
    final scores = await open(tester, 'kite-fight');
    final board = tester.getRect(find.byKey(const Key('kite-board')));
    await run(tester, 46, scores, each: (i) async {
      if (i % 4 == 0) await tester.tapAt(board.center + Offset(sin(i / 9) * 140, cos(i / 13) * 120));
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Bowling: six frames end the game, and a roll down the middle knocks pins', (tester) async {
    final scores = await open(tester, 'bowling');
    final board = tester.getRect(find.byKey(const Key('bowling-board')));
    await run(tester, 90, scores, each: (i) async {
      if (i % 40 == 0) await tester.dragFrom(Offset(board.center.dx, board.bottom - 80), const Offset(0, -300));
    });
    expect(scores, hasLength(1));
    expect(scores.single, greaterThan(0));
  });

  testWidgets('Darts: nine darts end the round', (tester) async {
    final scores = await open(tester, 'darts');
    await run(tester, 30, scores, each: (i) async {
      if (i % 12 == 0) await tester.tap(find.byKey(const Key('darts-board')), warnIfMissed: false);
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Table Tennis: standing still, three misses end the match', (tester) async {
    final scores = await open(tester, 'table-tennis');
    await run(tester, 60, scores);
    expect(scores, hasLength(1));
    expect(scores.single, lessThan(30), reason: 'a still bat returns only the serves aimed at it');
  });

  testWidgets('Free Kick: eight kicks end the round', (tester) async {
    final scores = await open(tester, 'free-kick');
    final board = tester.getRect(find.byKey(const Key('free-kick-board')));
    await run(tester, 40, scores, each: (i) async {
      if (i % 44 == 0) await tester.dragFrom(Offset(board.center.dx, board.bottom - 80), const Offset(-60, -320));
    });
    expect(scores, hasLength(1));
    expect(scores.single, inInclusiveRange(0, 100));
  });

  testWidgets('Car Racing: without steering you crash', (tester) async {
    final scores = await open(tester, 'car-racing');
    await run(tester, 60, scores);
    expect(scores, hasLength(1));
    expect(scores.single, lessThan(100));
  });
}
