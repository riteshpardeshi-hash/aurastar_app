import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/games/sports/badminton_game.dart';
import 'package:aura_app/features/arcade/games/sports/boxing_game.dart';
import 'package:aura_app/features/arcade/games/sports/golf_putt_game.dart';
import 'package:aura_app/features/arcade/games/sports/gully_catch_game.dart';
import 'package:aura_app/features/arcade/games/sports/javelin_game.dart';
import 'package:aura_app/features/arcade/games/sports/kabaddi_raid_game.dart';
import 'package:aura_app/features/arcade/games/sports/long_jump_game.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';

// Sports batch 3 (10 Dec 2026): Badminton, Javelin, Long Jump, Golf Putt, Boxing, Kabaddi Raid
// and Gully Catch, the last seven to 40 games, scored out of 100 like every arcade game.
void main() {
  const ids = ['badminton', 'javelin', 'long-jump', 'golf-putt', 'boxing', 'kabaddi-raid', 'gully-catch'];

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

  test('every batch 3 game has a scale to 100', () {
    for (final id in ids) {
      expect(arcadeScaledGames, contains(id));
      expect(arcadeAura(id, 99999), 100);
      expect(arcadeAura(id, 0), kArcadeMinScore);
    }
  });

  test('badminton: a swing late in the flight is a smash', () {
    expect(badmintonPoints(.65), 1);
    expect(badmintonPoints(.9), 3);
  });

  test('javelin and long jump: 45° flies furthest, and speed matters', () {
    expect(javelinMetres(30, 45), closeTo(91.8, .1));
    expect(javelinMetres(30, 45), greaterThan(javelinMetres(30, 30)));
    expect(javelinMetres(30, 45), greaterThan(javelinMetres(30, 60)));
    expect(longJumpMetres(1, 45), closeTo(9.2, .05));
    expect(longJumpMetres(.5, 45), lessThan(longJumpMetres(1, 45)));
    expect(longJumpMetres(2, 45), longJumpMetres(1, 45), reason: 'speed is capped at a sprinter\'s best');
  });

  test('golf: fewer putts score more; a fast ball lips out', () {
    expect([1, 2, 3, 4, 5].map(golfPoints), [10, 6, 3, 1, 0]);
    expect(golfDrops(5, 100), isTrue);
    expect(golfDrops(5, 500), isFalse);
    expect(golfDrops(20, 50), isFalse);
  });

  test('boxing: open beats a jab beats the guard; slip away from the glove', () {
    expect(boxingPoints(BoxerState.open), 3);
    expect(boxingPoints(BoxerState.windUp), 1);
    expect(boxingPoints(BoxerState.guard), 0);
    expect(boxingSlips(-1, 1), isTrue);
    expect(boxingSlips(1, 1), isFalse);
    expect(boxingSlips(0, 1), isFalse);
    // A slip made in the wind-up holds until the punch; at other times it wears off.
    expect(boxingSlipFades(BoxerState.windUp), isFalse);
    expect(boxingSlipFades(BoxerState.guard), isTrue);
    expect(boxingSlipFades(BoxerState.open), isTrue);
  });

  test('kabaddi: two defenders, or one holding on, is a tackle', () {
    expect(kabaddiTackled(2, 0), isTrue);
    expect(kabaddiTackled(1, .2), isFalse);
    expect(kabaddiTackled(1, .5), isFalse);
    expect(kabaddiTackled(1, .6), isTrue);
    expect(kabaddiTackled(0, 1), isFalse);
  });

  test('gully catch: a catch is 10, plus 2 a catch in a row, capped', () {
    expect(gullyCatchPoints(0), 10);
    expect(gullyCatchPoints(3), 16);
    expect(gullyCatchPoints(50), 30);
  });

  testWidgets('Badminton: never swinging, three drops end the match with nothing', (tester) async {
    final scores = await open(tester, 'badminton');
    await run(tester, 30, scores);
    expect(scores, [kArcadeMinScore]);
  });

  testWidgets('Javelin: three throws end the round, and a swipe throws a distance', (tester) async {
    final scores = await open(tester, 'javelin');
    final board = tester.getRect(find.byKey(const Key('javelin-board')));
    // Throw near the line (1.9 s into the run): a 45° swipe goes a long way.
    await run(tester, 1.9, scores);
    await tester.dragFrom(board.center, const Offset(160, -160));
    await run(tester, 2.6, scores);
    expect(find.textContaining('m so far'), findsOneWidget);
    expect(find.text('0m so far · swipe before the line'), findsNothing);
    await run(tester, 30, scores, each: (i) async {
      if (i % 10 == 9) await tester.dragFrom(board.center, const Offset(120, -120));
    });
    expect(scores, hasLength(1));
    expect(scores.single, greaterThan(20));
  });

  testWidgets('Long Jump: run, hold at the board, let go: three jumps score', (tester) async {
    final scores = await open(tester, 'long-jump');
    final board = tester.getRect(find.byKey(const Key('long-jump-board')));
    final k = board.width / 390;
    final runPad = Offset(board.left + 102 * k, board.bottom - 95 * k), jumpPad = Offset(board.left + 287 * k, board.bottom - 95 * k);
    for (var jump = 0; jump < 3 && scores.isEmpty; jump++) {
      for (var i = 0; i < 24; i++) {
        await tester.tapAt(runPad);
        await tester.pump(const Duration(milliseconds: 50));
      }
      final hold = await tester.startGesture(jumpPad);
      await run(tester, .8, scores); // the angle climbs to about 44°
      await hold.up();
      await run(tester, 4, scores);
    }
    await run(tester, 3, scores);
    expect(scores, hasLength(1));
    expect(scores.single, greaterThan(0));
  });

  testWidgets('Golf Putt: a putt rolls and counts a stroke', (tester) async {
    await open(tester, 'golf-putt');
    final board = tester.getRect(find.byKey(const Key('golf-board')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('putt 1 of 4 · read the slope'), findsOneWidget);
    final k = board.width / 390, h = board.height / k;
    final tee = Offset(board.left + 195 * k, board.top + (40 + 460 * ((h - 80).clamp(0, 560) - 40) / 520) * k);
    await tester.dragFrom(tee, Offset(0, 40 * k));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('putt 2 of 4 · read the slope'), findsOneWidget);
  });

  testWidgets('Boxing: standing still, he knocks you out', (tester) async {
    final scores = await open(tester, 'boxing');
    await run(tester, 62, scores);
    expect(scores, [kArcadeMinScore]);
  });

  testWidgets('Kabaddi Raid: never raiding, five empty raids score nothing', (tester) async {
    final scores = await open(tester, 'kabaddi-raid');
    await run(tester, 45, scores);
    expect(scores, [kArcadeMinScore]);
  });

  // On the phone (10 Dec 2026) raids were almost always tackled: a straight run to the bonus line
  // scored in 1 game of 10. A player who keeps moving must be able to score.
  testWidgets('Kabaddi Raid: running to the bonus line and back scores', (tester) async {
    var scored = 0;
    for (var game = 0; game < 4; game++) {
      final scores = <int>[];
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: kArcadeGameScreens['kabaddi-raid']!(0, () {}, scores.add)));
      await tester.tap(find.byKey(const Key('arcade-start')));
      await tester.pump(const Duration(milliseconds: 50));
      final board = tester.getRect(find.byKey(const Key('kabaddi-board')));
      final k = board.width / 390, h = board.height / k;
      Offset at(double x, double y) => board.topLeft + Offset(x * k, y * k);
      Future<void> hold(double s) async {
        for (var i = 0; i < s * 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      for (var raid = 0; raid < 5 && scores.isEmpty; raid++) {
        final finger = await tester.startGesture(at(195, h - 80));
        await finger.moveTo(at(18, h - 100));
        await hold(.3);
        await finger.moveTo(at(18, 60));
        await hold(2.6);
        await finger.moveTo(at(18, h - 40));
        await hold(2.6);
        await finger.up();
        await hold(1.5);
      }
      await run(tester, 20, scores);
      if (scores.single > 0) scored++;
    }
    expect(scored, greaterThan(0));
  });

  testWidgets('Gully Catch: three drops end the innings', (tester) async {
    final scores = await open(tester, 'gully-catch');
    await run(tester, 60, scores);
    expect(scores, hasLength(1));
    expect(scores.single, lessThan(100));
  });
}
