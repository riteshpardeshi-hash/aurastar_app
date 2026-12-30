import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/games/christmas/gift_catch_game.dart';
import 'package:aura_app/features/arcade/games/christmas/light_the_tree_game.dart';
import 'package:aura_app/features/arcade/games/christmas/sleigh_dash_game.dart';
import 'package:aura_app/features/arcade/games/christmas/snowball_smash_game.dart';

// The Christmas edition (18 Dec 2026): four games, each scored out of 100 like every arcade
// game, and none of them pays for mashing or playing blind.
typedef Build = Widget Function(void Function(int) onFinish, Random random);

void main() {
  Future<List<int>> open(WidgetTester tester, Build build, {int seed = 1}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scores = <int>[];
    await tester.pumpWidget(MaterialApp(home: build(scores.add, Random(seed))));
    await tester.tap(find.byKey(const Key('arcade-start')));
    await tester.pump();
    return scores;
  }

  /// Pumps 50 ms frames for [seconds], calling [each] before every frame, stopping early once
  /// [until] has a score.
  Future<void> run(WidgetTester tester, double seconds, {Future<void> Function(int frame)? each, List<int>? until}) async {
    for (var i = 0; i < seconds * 20; i++) {
      if (until != null && until.isNotEmpty) return;
      await each?.call(i);
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  int shownScore(WidgetTester tester) =>
      int.parse(tester.widget<Text>(find.byKey(const Key('arcade-score'))).data!.split(' ').first);

  Widget giftCatch(void Function(int) f, Random r) => GiftCatchGame(bestScore: 0, onBack: () {}, onFinish: f, random: r);
  Widget snowball(void Function(int) f, Random r) => SnowballSmashGame(bestScore: 0, onBack: () {}, onFinish: f, random: r);
  Widget tree(void Function(int) f, Random r) => LightTheTreeGame(bestScore: 0, onBack: () {}, onFinish: f, random: r);
  Widget sleigh(void Function(int) f, Random r) => SleighDashGame(bestScore: 0, onBack: () {}, onFinish: f, random: r);

  test('every Christmas game has a scale to 100', () {
    for (final id in ['gift-catch', 'snowball-smash', 'light-the-tree', 'sleigh-dash']) {
      expect(arcadeScaledGames, contains(id));
      expect(arcadeAura(id, 99999), 100);
      expect(arcadeAura(id, 0), kArcadeMinScore);
    }
  });

  group('every Christmas game plays through to a score', () {
    testWidgets('Gift Catch: chasing the gifts for 30 seconds', (tester) async {
      final scores = await open(tester, giftCatch);
      final rect = tester.getRect(find.byKey(const Key('gift-catch-board')));
      final g = await tester.startGesture(rect.center);
      await run(tester, 31, each: (i) async {
        await g.moveTo(Offset(rect.left + rect.width * (.5 + .4 * sin(i / 9)), rect.bottom - 60));
      });
      await g.up();
      expect(scores, hasLength(1));
      expect(scores.single, inInclusiveRange(1, 100));
      expect(find.byKey(const Key('arcade-score')), findsOneWidget);
      expect(find.textContaining(' gifts · '), findsOneWidget);
      expect(find.text('PLAY AGAIN'), findsOneWidget);
    });

    testWidgets('Snowball Smash: tapping now and then for 20 seconds', (tester) async {
      final scores = await open(tester, snowball);
      await run(tester, 21, each: (i) async {
        if (i % 15 == 0) await tester.tap(find.byKey(Key('snow-hole-${i % 9}')), warnIfMissed: false);
      });
      expect(scores, hasLength(1));
      expect(scores.single, inInclusiveRange(1, 100));
      expect(find.byKey(const Key('arcade-score')), findsOneWidget);
      expect(find.textContaining(' elves · '), findsOneWidget);
    });

    testWidgets('Light the Tree: a wrong light ends the run', (tester) async {
      final scores = await open(tester, tree);
      final state = tester.state<LightTheTreeGameState>(find.byType(LightTheTreeGame));
      await tester.pump(const Duration(seconds: 3)); // the first light flashes
      expect(state.showing, isFalse);
      final wrong = (state.sequence.first + 1) % LightTheTreeGameState.bulbSpots.length;
      await tester.tap(find.byKey(Key('tree-bulb-$wrong')));
      await tester.pump();
      expect(scores, [kArcadeMinScore]);
      expect(find.byKey(const Key('arcade-score')), findsOneWidget);
      expect(find.textContaining('Wrong light'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Sleigh Dash: flying the gaps counts metres and presents', (tester) async {
      final scores = await open(tester, sleigh);
      final state = tester.state<SleighDashGameState>(find.byType(SleighDashGame));
      final board = find.byKey(const Key('sleigh-dash-board'));
      // A simple autopilot: flap whenever the sleigh sinks below the next gap's middle.
      await run(tester, 40, until: scores, each: (i) async {
        final target = (state.nextGapCentre ?? 300) + 10;
        if (state.sleighY > target && state.sleighVy > 0) await tester.tap(board, warnIfMissed: false);
      });
      if (scores.isEmpty) {
        // Still flying after 40 s: stop flapping and let it crash.
        await run(tester, 10, until: scores);
      }
      expect(scores, hasLength(1));
      expect(scores.single, inInclusiveRange(1, 100));
      final line = tester.widget<Text>(find.textContaining(' m flown · ')).data!;
      final metres = int.parse(line.split(' ').first);
      expect(metres, greaterThan(100), reason: 'the autopilot clears a few chimneys: $line');
      expect(scores.single, arcadeAura('sleigh-dash', metres + 15 * int.parse(line.split('· ').last.split(' ').first)));
    });
  });

  group('playing blind earns little', () {
    for (final seed in [1, 2, 3]) {
      testWidgets('Gift Catch: a sack that never moves (seed $seed)', (tester) async {
        final scores = await open(tester, giftCatch, seed: seed);
        await run(tester, 31);
        expect(scores, hasLength(1));
        expect(scores.single, lessThan(40), reason: 'coal finds a lazy sack');
      });

      testWidgets('Gift Catch: sweeping side to side non-stop (seed $seed)', (tester) async {
        final scores = await open(tester, giftCatch, seed: seed);
        final rect = tester.getRect(find.byKey(const Key('gift-catch-board')));
        final g = await tester.startGesture(Offset(rect.left + 20, rect.bottom - 60));
        await run(tester, 31, each: (i) async {
          // Edge to edge and back about once a second.
          final phase = (i % 20) / 20;
          final f = phase < .5 ? phase * 2 : 2 - phase * 2;
          await g.moveTo(Offset(rect.left + 20 + (rect.width - 40) * f, rect.bottom - 60));
        });
        await g.up();
        expect(scores, hasLength(1));
        expect(scores.single, lessThan(40), reason: 'blind catches bring as much coal as gold');
      });

      testWidgets('Snowball Smash: tapping every hole all the time (seed $seed)', (tester) async {
        final scores = await open(tester, snowball, seed: seed);
        await run(tester, 21, each: (i) async {
          if (i.isOdd) return;
          for (var h = 0; h < 9; h++) {
            await tester.tap(find.byKey(Key('snow-hole-$h')), warnIfMissed: false);
          }
        });
        expect(scores, hasLength(1));
        expect(scores.single, lessThanOrEqualTo(20), reason: 'empty holes cost more than lucky elves pay');
        expect(shownScore(tester), scores.single);
      });
    }

    testWidgets('Gift Catch: chasing gifts and dodging coal scores well', (tester) async {
      final scores = await open(tester, giftCatch);
      final state = tester.state<GiftCatchGameState>(find.byType(GiftCatchGame));
      final rect = tester.getRect(find.byKey(const Key('gift-catch-board')));
      final scale = rect.width / 390;
      var x = 195.0;
      final g = await tester.startGesture(Offset(rect.left + x * scale, rect.bottom - 60));
      await run(tester, 31, each: (i) async {
        // Head for the lowest gift still above the sack, unless coal is about to land there.
        final ahead = state.drops.where((d) => d.y < state.sackY + 10).toList()..sort((a, b) => b.y.compareTo(a.y));
        final gifts = ahead.where((d) => !d.coal && (d.x - x).abs() < 30 + (state.sackY - d.y) * 1.6);
        if (gifts.isEmpty) return;
        var target = gifts.first.x;
        final coalNear = ahead.where((d) => d.coal && d.y > state.sackY - 70 && (d.x - target).abs() < 46);
        if (coalNear.isNotEmpty) target += target > coalNear.first.x ? 50 : -50;
        x += (target - x).clamp(-40.0, 40.0);
        await g.moveTo(Offset(rect.left + x * scale, rect.bottom - 60));
      });
      await g.up();
      expect(scores, hasLength(1));
      expect(scores.single, greaterThan(50), reason: 'watching the drops pays');
    });

    testWidgets('Snowball Smash: tapping only the elves scores well', (tester) async {
      final scores = await open(tester, snowball);
      // Tap a hole only when an elf is up in it: the hole painter knows what is showing.
      await run(tester, 21, each: (i) async {
        for (var h = 0; h < 9; h++) {
          final paint = tester.widget<CustomPaint>(
            find.descendant(of: find.byKey(Key('snow-hole-$h')), matching: find.byType(CustomPaint)).first,
          );
          final p = paint.painter as dynamic;
          if (p.rise > .5 && !p.snowman && !p.bonked) {
            await tester.tap(find.byKey(Key('snow-hole-$h')));
          }
        }
      });
      expect(scores, hasLength(1));
      expect(scores.single, greaterThan(60));
    });

    testWidgets('Light the Tree: taps while the tree flashes are ignored; playing it back scores', (tester) async {
      final scores = await open(tester, tree);
      final state = tester.state<LightTheTreeGameState>(find.byType(LightTheTreeGame));
      // Mashing during the show does nothing (and doesn't end the run).
      for (var b = 0; b < 6; b++) {
        await tester.tap(find.byKey(Key('tree-bulb-$b')));
      }
      await tester.pump();
      expect(scores, isEmpty);
      for (var round = 1; round <= 6; round++) {
        for (var i = 0; i < 100 && state.showing; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(state.sequence, hasLength(round));
        for (final b in state.sequence) {
          await tester.tap(find.byKey(Key('tree-bulb-$b')));
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pump(const Duration(milliseconds: 600));
      }
      expect(scores, isEmpty, reason: 'a perfect run keeps going');
      for (var i = 0; i < 100 && state.showing; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Rounds 1–6 right is 21 lights = 210 points; then a slip ends it.
      final wrong = (state.sequence.first + 1) % 6;
      await tester.tap(find.byKey(Key('tree-bulb-$wrong')));
      await tester.pump();
      expect(scores, [arcadeAura('light-the-tree', 210)]);
      expect(scores.single, greaterThan(40));
      expect(find.text('6 rounds · 21 lights right'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Sleigh Dash: never tapping crashes fast for next to nothing', (tester) async {
      final scores = await open(tester, sleigh);
      await run(tester, 5, until: scores);
      expect(scores, hasLength(1), reason: 'the sleigh drops into the snow within a few seconds');
      expect(scores.single, lessThanOrEqualTo(3));
    });
  });

  // "Sleigh Dash isn't working" (28 Dec 2026): on a small phone the board is short while "how to play"
  // shows, and START RUN threw instead of starting.
  testWidgets('Sleigh Dash starts and flies on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SleighDashGame(bestScore: 0, onBack: () {}, onFinish: (_) {})));
    await tester.pump();
    await tester.tap(find.byKey(const Key('arcade-start')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('arcade-start')), findsNothing);
    final game = tester.state<SleighDashGameState>(find.byType(SleighDashGame));
    expect(game.nextGapCentre, inInclusiveRange(0, tester.getSize(find.byKey(const Key('sleigh-dash-board'))).height * 390 / 288));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Sleigh Dash fits its course to the board when it grows, never once the sleigh flies', (tester) async {
    late StateSetter resize;
    var height = 800.0;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, set) {
        resize = set;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(height: height, child: SleighDashGame(bestScore: 0, onBack: () {}, onFinish: (_) {})),
        );
      }),
    ));
    await tester.pump();
    final game = tester.state<SleighDashGameState>(find.byType(SleighDashGame));
    await tester.tap(find.byKey(const Key('arcade-start')));
    final intro = tester.getSize(find.byKey(const Key('sleigh-dash-board'))).height;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final board = tester.getSize(find.byKey(const Key('sleigh-dash-board')));
    expect(board.height, greaterThan(intro));
    // The sleigh starts at 42% of the board it flies on, not of the shorter one before it.
    expect(game.sleighY, closeTo(board.height * 390 / board.width * .42, 12));

    await tester.pump(const Duration(milliseconds: 50));
    final gap = game.nextGapCentre, y = game.sleighY;
    resize(() => height = 799);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.nextGapCentre, gap);
    expect(game.sleighY, closeTo(y, 12));
    await tester.pumpWidget(const SizedBox());
  });
}
