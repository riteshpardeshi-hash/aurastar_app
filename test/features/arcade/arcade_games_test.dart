import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aura_app/features/arcade/pop/arcade_toast.dart';
import 'package:aura_app/core/services/api_client.dart';
import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/services/arcade_score_api.dart';

import 'package:aura_app/features/arcade/games/catch_the_aura_game.dart';
import 'package:aura_app/features/arcade/games/color_clash_game.dart';
import 'package:aura_app/features/arcade/games/pattern_rush_game.dart';
import 'package:aura_app/features/arcade/games/rule_breaker_game.dart';
import 'package:aura_app/features/arcade/games/swipe_direction_rush_game.dart';
import 'package:aura_app/features/arcade/games/dot_count_game.dart';
import 'package:aura_app/features/arcade/games/glow_hunt_game.dart';
import 'package:aura_app/features/arcade/games/number_hunt_game.dart';
import 'package:aura_app/features/arcade/games/target_sum_game.dart';
import 'package:aura_app/features/arcade/games/true_or_false_game.dart';
import 'package:aura_app/features/arcade/games/unscramble_game.dart';
import 'package:aura_app/features/arcade/pop/sticker_card.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/shell/main_shell_controller.dart';
import 'package:aura_app/features/explore/screens/brand_profile_screen.dart';
import 'package:aura_app/features/arcade/services/arcade_progress_service.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';

// User, 7 Dec 2026: "just like these games add 10 more games". The arcade went from 6 games to
// 16 (five reflex, five brain), and the longer list got chips, search and sort.
void main() {
  const newGames = [
    'glow-hunt',
    'perfect-stop',
    'odd-shade',
    'number-hunt',
    'color-clash',
    'true-or-false',
    'echo-sequence',
    'unscramble',
    'dot-count',
    'target-sum',
  ];

  group('catalogue', () {
    test('44 games: 8 reflex, 8 brain, 20 sports, 4 WeMe and 4 Christmas, each with its own id and a screen', () {
      expect(kArcadeGames, hasLength(44));
      expect(kArcadeGames.map((g) => g.id).toSet(), hasLength(44));
      expect(kArcadeGames.where((g) => g.category == kChristmasCategory), hasLength(4));
      expect(kArcadeGames.where((g) => g.category == 'WeMe'), hasLength(4));
      expect(kArcadeGames.where((g) => g.category == 'Sports'), hasLength(20));
      expect(kArcadeGames.where((g) => g.category == 'Aura Arcade'), hasLength(8));
      expect(kArcadeGames.where((g) => g.category == 'Aura IQ'), hasLength(8));
      for (final g in kArcadeGames) {
        expect(kArcadeGameScreens.containsKey(g.id), isTrue, reason: '${g.id} has no screen');
      }
      expect(kArcadeGames.map((g) => g.id), containsAll(newGames));
    });
  });

  group('search and sort', () {
    List<String> ids(List<GameCardData> games) => games.map((g) => g.id).toList();

    test('search ignores case and word order, and looks at kind and description too', () {
      expect(ids(arcadeGamesFor(query: 'GLOW')), ['glow-hunt']);
      expect(ids(arcadeGamesFor(query: 'sum target')), ['target-sum']);
      expect(ids(arcadeGamesFor(query: 'maths')), ['true-or-false', 'target-sum']);
      expect(arcadeGamesFor(query: 'nothing like this'), isEmpty);
      expect(arcadeGamesFor(query: '   '), hasLength(40));
      expect(ids(arcadeGamesFor(query: 'weme')), hasLength(4), reason: 'the brand name finds its games');
      expect(ids(arcadeGamesFor(query: 'cricket')), ['cricket-super-over']);
    });

    test('sorts by name both ways, by best score, and unplayed first; ties keep the catalogue order', () {
      final az = ids(arcadeGamesFor(sort: ArcadeSort.nameAz));
      expect(az.first, 'archery');
      expect(ids(arcadeGamesFor(sort: ArcadeSort.nameZa)), az.reversed.toList());

      const progress = ArcadeProgress(
        bestScores: {'dot-count': 900, 'glow-hunt': 300},
        completedToday: ['aura-flash-tap', 'catch-the-aura'],
      );
      final byBest = ids(arcadeGamesFor(sort: ArcadeSort.bestScore, progress: progress));
      expect(byBest.take(3), ['dot-count', 'glow-hunt', 'aura-flash-tap']);
      final unplayed = ids(arcadeGamesFor(sort: ArcadeSort.notPlayed, progress: progress));
      expect(unplayed.first, 'swipe-direction-rush');
      expect(unplayed.sublist(38), ['aura-flash-tap', 'catch-the-aura']);
    });

    test('category, search and sort combine', () {
      expect(
        ids(arcadeGamesFor(category: 'Aura IQ', query: 'the', sort: ArcadeSort.nameAz)),
        ids(arcadeGamesFor(category: 'Aura IQ', query: 'the')).toList()..sort(
          (a, b) => kArcadeGames
              .firstWhere((g) => g.id == a)
              .title
              .toLowerCase()
              .compareTo(kArcadeGames.firstWhere((g) => g.id == b).title.toLowerCase()),
        ),
      );
      expect(arcadeGamesFor(category: 'Aura Arcade', query: 'maths'), isEmpty);
    });
  });

  group('game rules', () {
    test('True or False: a "true" sum is right and a "false" one is wrong', () {
      final rng = Random(7);
      for (var level = 0; level < 300; level++) {
        final (text, isTrue) = TrueOrFalseGame.equation(rng, level % 20);
        final m = RegExp(r'^(\d+) ([+−×]) (\d+) = (-?\d+)$').firstMatch(text)!;
        final a = int.parse(m[1]!), b = int.parse(m[3]!), shown = int.parse(m[4]!);
        final real = switch (m[2]) {
          '+' => a + b,
          '−' => a - b,
          _ => a * b,
        };
        expect(shown == real, isTrue == true, reason: text);
        expect(shown, greaterThanOrEqualTo(0), reason: text);
      }
    });

    test('Target Sum: every puzzle has a pair that adds up', () {
      final rng = Random(3);
      for (var level = 0; level < 200; level++) {
        final (target, numbers) = TargetSumGame.puzzle(rng, level % 15);
        expect(numbers, hasLength(6));
        var found = false;
        for (var i = 0; i < 6; i++) {
          for (var j = i + 1; j < 6; j++) {
            if (numbers[i] + numbers[j] == target) found = true;
          }
        }
        expect(found, isTrue, reason: '$target from $numbers');
      }
    });

    test('Unscramble: letters are the same, never already in order', () {
      final rng = Random(1);
      for (final w in UnscrambleGame.words) {
        final s = UnscrambleGame.scramble(w, rng);
        expect(s.join(), isNot(w));
        expect((s..sort()).join(), (w.split('')..sort()).join());
      }
    });

    test('Number Hunt: faster is more, with a floor', () {
      expect(NumberHuntGame.scoreFor(30000), 600);
      expect(NumberHuntGame.scoreFor(10000), greaterThan(NumberHuntGame.scoreFor(20000)));
      expect(NumberHuntGame.scoreFor(500000), 50);
    });
  });

  group('every new game plays through to a score', () {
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

    Future<void> waitOut(WidgetTester tester, int seconds) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    for (final (id, seconds, tapKey) in const [
      ('glow-hunt', 31, 'glow-cell-4'),
      ('odd-shade', 31, 'odd-shade-0'),
      ('color-clash', 31, 'color-clash-match'),
      ('true-or-false', 31, 'true-false-true'),
      ('unscramble', 46, 'unscramble-skip'),
      ('target-sum', 41, 'target-sum-0'),
    ]) {
      testWidgets('$id: tapping along until the clock runs out', (tester) async {
        final scores = await open(tester, id);
        for (var t = 0; t < 10; t++) {
          await tester.tap(find.byKey(Key(tapKey)), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(scores, isEmpty);
        await waitOut(tester, seconds);
        expect(scores, hasLength(1));
        expect(scores.single, inInclusiveRange(0, 100));
        expect(find.textContaining(' / 100'), findsWidgets);
        expect(find.byKey(const Key('arcade-score')), findsOneWidget);
        expect(find.text('PLAY AGAIN'), findsOneWidget);
      });
    }

    testWidgets('odd-shade: a wrong tap costs points, shown at once (Suhani, 11 Dec 2026)', (tester) async {
      await open(tester, 'odd-shade');
      int shown() => int.parse(
        tester.widgetList<Text>(find.textContaining('0:')).map((t) => t.data!).first.split('·').last.trim(),
      );
      Color colourOf(int i) => ((tester.widget<DecoratedBox>(
        find.descendant(of: find.byKey(Key('odd-shade-$i')), matching: find.byType(DecoratedBox)),
      ).decoration) as BoxDecoration).color!;
      // The odd tile is the one whose colour differs from the rest.
      int tiles() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('odd-shade-')).evaluate().length;
      int odd() {
        final n = tiles();
        final colours = [for (var i = 0; i < n; i++) colourOf(i)];
        return [for (var i = 0; i < n; i++) i].firstWhere((i) => colours.where((c) => c == colours[i]).length == 1);
      }
      // Score a few right taps, then tap a wrong tile.
      for (var r = 0; r < 3; r++) {
        await tester.tap(find.byKey(Key('odd-shade-${odd()}')));
        await tester.pump();
      }
      final before = shown();
      expect(before, greaterThan(0));
      await tester.tap(find.byKey(Key('odd-shade-${(odd() + 1) % tiles()}')));
      await tester.pump();
      expect(shown(), lessThan(before));
      expect(find.textContaining('Not that one  −'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
    });

    testWidgets('number-hunt: three boards of 1 to 16', (tester) async {
      final scores = await open(tester, 'number-hunt');
      for (var board = 0; board < 3; board++) {
        for (var n = 1; n <= 16; n++) {
          await tester.tap(find.byKey(Key('number-hunt-$n')));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(scores, hasLength(1));
      expect(scores.single, 100, reason: 'three boards in under 3 s is a perfect run');
    });

    testWidgets('perfect-stop: eight stops', (tester) async {
      final scores = await open(tester, 'perfect-stop');
      for (var round = 0; round < 8; round++) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('perfect-stop-board')));
        await tester.pump(const Duration(milliseconds: 800));
      }
      expect(scores, hasLength(1));
      expect(scores.single, inInclusiveRange(0, 100));
    });

    testWidgets('dot-count: ten answers', (tester) async {
      final scores = await open(tester, 'dot-count');
      for (var round = 0; round < 10; round++) {
        await tester.pump(const Duration(milliseconds: 1500));
        final option = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('dot-count-'),
        );
        expect(option, findsNWidgets(4));
        await tester.tap(option.first);
        await tester.pump(const Duration(milliseconds: 900));
      }
      expect(scores, hasLength(1));
    });

    testWidgets('echo-sequence: a wrong pad ends the run', (tester) async {
      final scores = await open(tester, 'echo-sequence');
      for (var i = 0; i < 200 && scores.isEmpty; i++) {
        await tester.pump(const Duration(seconds: 4)); // the sequence plays
        await tester.tap(find.byKey(const Key('echo-pad-0')));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(scores, hasLength(1));
      expect(find.text('Wrong pad'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  // Seen on a phone, 7 Dec 2026: holding TRUE in True or False without reading scored 100 / 100
  // (63 right, 59 wrong), and tapping every Glow Hunt cell scored 62. Scores are Aura and only
  // the best counts, so guessing or mashing must end at 0, however often it is tried.
  group('mashing earns nothing', () {
    Future<int> mash(
      WidgetTester tester,
      Widget game,
      List<String> keys, {
      required int seconds,
      Duration every = const Duration(milliseconds: 120),
    }) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late int score;
      await tester.pumpWidget(MaterialApp(home: game));
      await tester.tap(find.byKey(const Key('arcade-start')));
      await tester.pump();
      final end = seconds * 1000;
      for (var t = 0; t < end; t += every.inMilliseconds) {
        for (final k in keys) {
          final f = find.byKey(Key(k));
          if (f.evaluate().isNotEmpty) await tester.tap(f, warnIfMissed: false);
        }
        await tester.pump(every);
      }
      await tester.pump(const Duration(seconds: 2));
      score = int.parse(tester.widget<Text>(find.byKey(const Key('arcade-score'))).data!.split(' ').first);
      return score;
    }

    for (final seed in [1, 2, 3]) {
      testWidgets('True or False: holding TRUE (seed $seed)', (tester) async {
        final s = await mash(
          tester,
          TrueOrFalseGame(bestScore: 0, onBack: () {}, onFinish: (_) {}, random: Random(seed)),
          ['true-false-true'],
          seconds: 31,
        );
        expect(s, kArcadeMinScore);
      });

      testWidgets('Colour Clash: holding MATCH (seed $seed)', (tester) async {
        final s = await mash(
          tester,
          ColorClashGame(bestScore: 0, onBack: () {}, onFinish: (_) {}, random: Random(seed)),
          ['color-clash-match'],
          seconds: 31,
        );
        expect(s, kArcadeMinScore);
      });

      testWidgets('Glow Hunt: tapping every cell (seed $seed)', (tester) async {
        final s = await mash(
          tester,
          GlowHuntGame(bestScore: 0, onBack: () {}, onFinish: (_) {}, random: Random(seed)),
          [for (var i = 0; i < 9; i++) 'glow-cell-$i'],
          seconds: 31,
          every: const Duration(milliseconds: 150),
        );
        expect(s, kArcadeMinScore);
      });
    }

    Future<List<int>> openOld(WidgetTester tester, Widget Function(void Function(int)) build, String start) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final scores = <int>[];
      await tester.pumpWidget(MaterialApp(home: build(scores.add)));
      await tester.tap(find.text(start));
      await tester.pump();
      return scores;
    }

    testWidgets('Pattern Rush: always the first choice', (tester) async {
      final scores = await openOld(
        tester,
        (fin) => PatternRushGame(bestScore: 0, onBack: () {}, onFinish: fin),
        'START RUN',
      );
      for (var round = 0; round < 10; round++) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('pattern-option-0')));
        await tester.pump(const Duration(milliseconds: 1200));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(scores.single, lessThanOrEqualTo(5));
    });

    testWidgets('Rule Breaker: always the first number', (tester) async {
      final scores = await openOld(
        tester,
        // Seeded: with a fresh Random each run, always-the-first-number was sometimes lucky
        // enough to pass the bar and sometimes not (a flaky test, seen 9 Dec 2026).
        (fin) => RuleBreakerGame(bestScore: 0, onBack: () {}, onFinish: fin, random: Random(7)),
        'START RUN',
      );
      for (var round = 0; round < 10; round++) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('rule-option-0')));
        await tester.pump(const Duration(milliseconds: 1200));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(scores.single, lessThanOrEqualTo(5));
    });

    testWidgets('Swipe Rush: swiping right every time', (tester) async {
      final scores = await openOld(
        tester,
        (fin) => SwipeDirectionRushGame(bestScore: 0, onBack: () {}, onFinish: fin),
        'START RUSH',
      );
      for (var t = 0; t < 22000; t += 400) {
        await tester.drag(find.byKey(const Key('swipe-board')), const Offset(200, 0), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(scores.single, lessThanOrEqualTo(5));
    });

    testWidgets('Catch The Aura: tapping all over the board', (tester) async {
      final scores = await openOld(
        tester,
        (fin) => CatchTheAuraGame(bestScore: 0, onBack: () {}, onFinish: fin),
        'START RUN',
      );
      await tester.pump(const Duration(milliseconds: 100));
      final board = tester.getRect(find.byKey(const Key('catch-board')));
      for (var t = 0; t < 22000; t += 150) {
        for (var x = board.left + 40; x < board.right; x += 120) {
          for (var y = board.top + 40; y < board.bottom; y += 120) {
            await tester.tapAt(Offset(x, y));
          }
        }
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(scores.single, kArcadeMinScore);
    });

    testWidgets('Catch The Aura: tapping the orb itself still scores', (tester) async {
      final scores = await openOld(
        tester,
        (fin) => CatchTheAuraGame(bestScore: 0, onBack: () {}, onFinish: fin),
        'START RUN',
      );
      for (var t = 0; t < 22000; t += 300) {
        final orb = find.byKey(const Key('catch-orb'));
        if (orb.evaluate().isNotEmpty) await tester.tapAt(tester.getCenter(orb.first));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(scores.single, greaterThan(30));
    });

    testWidgets('Dot Count: always the first choice', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: DotCountGame(bestScore: 0, onBack: () {}, onFinish: (_) {}, random: Random(5))),
      );
      await tester.tap(find.byKey(const Key('arcade-start')));
      for (var round = 0; round < 10; round++) {
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.tap(
          find
              .byWidgetPredicate(
                (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('dot-count-'),
              )
              .first,
        );
        await tester.pump(const Duration(milliseconds: 900));
      }
      final s = int.parse(tester.widget<Text>(find.byKey(const Key('arcade-score'))).data!.split(' ').first);
      expect(s, lessThanOrEqualTo(10));
    });

    testWidgets('True or False: actually answering still scores well', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: TrueOrFalseGame(bestScore: 0, onBack: () {}, onFinish: (_) {}, random: Random(4))),
      );
      await tester.tap(find.byKey(const Key('arcade-start')));
      await tester.pump();
      for (var i = 0; i < 25; i++) {
        final text = tester.widget<Text>(find.byKey(const Key('true-false-equation'))).data!;
        final m = RegExp(r'^(\d+) ([+−×]) (\d+) = (-?\d+)$').firstMatch(text)!;
        final a = int.parse(m[1]!), b = int.parse(m[3]!), shown = int.parse(m[4]!);
        final real = switch (m[2]) {
          '+' => a + b,
          '−' => a - b,
          _ => a * b,
        };
        await tester.tap(find.byKey(Key(shown == real ? 'true-false-true' : 'true-false-false')));
        await tester.pump(const Duration(milliseconds: 1000));
      }
      await tester.pump(const Duration(seconds: 7));
      final s = int.parse(tester.widget<Text>(find.byKey(const Key('arcade-score'))).data!.split(' ').first);
      expect(s, 100, reason: '25 right in 30 s is a perfect run');
    });
  });

  group('Arcade screen', () {
    // A tiny fake of the arcade API (backend ADR 170): the best per game, and a new best earns
    // the difference.
    late Map<String, int> serverBests;
    late List<Map<String, dynamic>> posted;
    late int chestOpens;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'api_access_token': 't', 'api_user_id': 'u1'});
      serverBests = {'glow-hunt': 40};
      posted = [];
      chestOpens = 0;
      ApiClient.httpClient = MockClient((req) async {
        if (req.url.path.endsWith('/arcade/scores') && req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'games': [
                  for (final g in kArcadeGames)
                    {
                      'gameId': g.id,
                      'bestScore': serverBests[g.id] ?? 0,
                      // Set in the admin panel (backend ADR 175); the rest belong to nobody.
                      'brand': g.id == 'weme-half-half' ? {'id': 'b1', 'displayName': 'Fizz Co', 'avatar': null} : null,
                    },
                ],
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/arcade/scores') && req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          posted.add(body);
          final id = body['gameId'] as String, score = body['score'] as int;
          final prev = serverBests[id] ?? 0;
          if (score > prev) serverBests[id] = score;
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {
                'gameId': id,
                'score': score,
                'bestScore': serverBests[id],
                'previousBest': prev,
                'auraGained': score > prev ? score - prev : 0,
                'auraPoints': 500,
                'held': false,
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/arcade/chest') && req.method == 'POST') {
          chestOpens++;
          return chestOpens == 1
              ? http.Response(
                  jsonEncode({
                    'status': 'success',
                    'data': {'day': '2026-12-10', 'auraGained': 50, 'auraPoints': 550, 'held': false},
                  }),
                  200,
                )
              : http.Response(jsonEncode({'status': 'fail', 'message': "Today's chest is already open."}), 409);
        }
        return http.Response('{"status":"fail"}', 404);
      });
    });
    tearDown(() => ApiClient.httpClient = http.Client());

    Future<void> pumpArcade(WidgetTester tester) async {
      // Tall: the list builds its cards only as they scroll in, and this shows all of them.
      tester.view.physicalSize = const Size(1080, 14000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The arcade's pixel screens run on a clock; reduced motion holds it still, so
      // pumpAndSettle can settle.
      await tester.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
          home: const ArcadeScreen(),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    /// Picks an entry of the "All games" menu.
    Future<void> choose(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(const Key('arcade-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    String pixel(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

    Finder cards() => find.byType(GameCard);

    testWidgets('lists all 40; the menu filters to reflex, brain or sports', (tester) async {
      await pumpArcade(tester);
      expect(cards(), findsNWidgets(40));
      expect(pixel(tester, 'arcade-today'), '0/40');
      await choose(tester, 'arcade-filter-Aura IQ');
      expect(cards(), findsNWidgets(8));
      expect(find.byKey(const Key('arcade-game-glow-hunt')), findsNothing);
      await choose(tester, 'arcade-filter-Sports');
      expect(cards(), findsNWidgets(20));
      expect(find.byKey(const Key('arcade-game-rooftop-runner')), findsOneWidget);
      await choose(tester, 'arcade-filter-all');
      expect(cards(), findsNWidgets(40));
    });

    testWidgets('search narrows the list, names an empty result, and clears', (tester) async {
      await pumpArcade(tester);
      expect(find.byKey(const Key('arcade-search')), findsNothing);
      await tester.tap(find.byKey(const Key('arcade-search-open')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('arcade-search')), 'echo');
      await tester.pump();
      expect(cards(), findsOneWidget);
      expect(find.byKey(const Key('arcade-game-echo-sequence')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('arcade-search')), 'zzz');
      await tester.pump();
      expect(find.text('No games match "zzz"'), findsOneWidget);
      expect(find.byKey(const Key('arcade-daily-pick')), findsNothing, reason: 'only results while searching');

      await tester.tap(find.byKey(const Key('arcade-search-clear')));
      await tester.pump();
      expect(cards(), findsNWidgets(40));
    });

    testWidgets('the first six games are the design\'s, in its order, under PLAY', (tester) async {
      await pumpArcade(tester);
      final titles = tester.widgetList<GameCard>(cards()).take(6).map((c) => c.game.title);
      expect(titles, ['Aura Flash Tap', 'Catch the Aura', 'Swipe Direction', 'Glow Hunt', 'Perfect Stop', 'Odd Shade']);
      expect(find.text('PLAY'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('arcade-daily-pick'))).dy,
        greaterThan(tester.getBottomLeft(find.byKey(const Key('arcade-game-odd-shade'))).dy),
      );
    });

    testWidgets('search, filter and sort work together, and closing search clears it', (tester) async {
      await pumpArcade(tester);
      await choose(tester, 'arcade-filter-Sports');
      await choose(tester, 'arcade-sort-nameZa');
      await tester.tap(find.byKey(const Key('arcade-search-open')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('arcade-search')), 'aim');
      await tester.pump();
      final ids = tester.widgetList<GameCard>(cards()).map((c) => c.game.id).toList();
      expect(ids, ['darts', 'carrom', 'archery']);
      await tester.tap(find.byKey(const Key('arcade-search-open')));
      await tester.pump();
      expect(cards(), findsNWidgets(20));
    });

    for (final (width, scale) in [(320.0, 1.0), (360.0, 2.0)]) {
      testWidgets('the page fits a ${width.round()} wide phone at ${scale}x text, and loads its cards as they scroll in', (tester) async {
        await pumpArcade(tester);
        tester.view.physicalSize = Size(width, 640);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('arcade-game-weme-half-half')), findsNothing);
        await choose(tester, 'arcade-filter-Aura Arcade');
        await tester.scrollUntilVisible(find.byKey(const Key('arcade-game-color-clash')), 300, scrollable: find.byType(Scrollable).first);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the search field and the sticker card survive a scroll to the end of the list', (tester) async {
      await pumpArcade(tester);
      tester.view.physicalSize = const Size(390, 700);
      await tester.tap(find.byKey(const Key('arcade-search-open')));
      await tester.pumpAndSettle();
      final field = tester.state(find.byKey(const Key('arcade-search')));
      final card = tester.element(find.byType(StickerCard, skipOffstage: false));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('arcade-search')), findsNothing, reason: 'scrolled away');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 6000));
      await tester.pumpAndSettle();
      expect(tester.state(find.byKey(const Key('arcade-search'))), same(field));
      expect(tester.element(find.byType(StickerCard, skipOffstage: false)), same(card));
      expect(tester.testTextInput.isVisible, isFalse, reason: 'the keyboard stays away');
    });

    testWidgets('searching hides the sticker card without dropping it, so a sticker won meanwhile still plays', (tester) async {
      await pumpArcade(tester);
      final card = tester.element(find.byType(StickerCard));
      await tester.tap(find.byKey(const Key('arcade-search-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('arcade-search')), 'echo');
      await tester.pumpAndSettle();
      expect(find.byType(StickerCard), findsNothing);
      await tester.tap(find.byKey(const Key('arcade-search-clear')));
      await tester.pumpAndSettle();
      expect(tester.element(find.byType(StickerCard)), same(card));
    });

    testWidgets('the tab bar goes back to the shell, on that tab; Play stays', (tester) async {
      final asked = <int>[];
      final sub = MainShellController.instance.onSelect.listen(asked.add);
      addTearDown(sub.cancel);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
        home: const Scaffold(body: Text('shell')),
      ));
      for (final (tab, index) in [('home', 0), ('leaderboard', 2), ('profile', 3)]) {
        nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const ArcadeScreen()));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('arcade-nav-play')));
        await tester.pumpAndSettle();
        expect(find.byType(ArcadeScreen), findsOneWidget);
        await tester.tap(find.byKey(Key('arcade-nav-$tab')));
        await tester.pumpAndSettle();
        expect(find.byType(ArcadeScreen), findsNothing);
        expect(asked.removeLast(), index);
      }
    });

    testWidgets('sort menu reorders the cards', (tester) async {
      await pumpArcade(tester);
      await choose(tester, 'arcade-sort-nameZa');
      final first = tester.widget<GameCard>(cards().first).game.id;
      expect(first, 'unscramble');
      expect(find.text('Name Z–A'), findsOneWidget);
    });

    testWidgets('a new game opens from its card, and its score is kept', (tester) async {
      await pumpArcade(tester);
      final card = find.byKey(const Key('arcade-game-number-hunt'));
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      // The cabinet opens the pre-game sheet first; INSERT COIN starts the game.
      expect(find.text('Number Hunt'), findsWidgets);
      await tester.tap(find.byKey(const Key('arcade-insert-coin')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('arcade-start')));
      await tester.pump();
      for (var board = 0; board < 3; board++) {
        for (var n = 1; n <= 16; n++) {
          await tester.tap(find.byKey(Key('number-hunt-$n')));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      // The open game's BEST follows the new best right away (it opened with "BEST 0").
      expect(find.text('BEST 100'), findsOneWidget);
      expect(find.text('PLAY AGAIN'), findsOneWidget, reason: 'the run stays on screen');
      await tester.tap(find.byKey(const Key('arcade-back')));
      await tester.pumpAndSettle();
      expect(pixel(tester, 'arcade-today'), '1/40');
      final saved = await ArcadeProgressService.load();
      expect(saved.bestScores['number-hunt'], 100);
      expect(posted, [
        {'gameId': 'number-hunt', 'score': 100},
      ]);
      expect(pixel(tester, 'arcade-aura-total'), '140', reason: '40 from Glow Hunt on the server + 100');
      // First play of a game: two stickers (any game, a new game); play 3 games shows 1/3.
      expect(find.byKey(const Key('arcade-quest-0-done')), findsOneWidget);
      expect(find.byKey(const Key('arcade-quest-3-done')), findsOneWidget);
      expect(find.byKey(const Key('arcade-quest-1')), findsOneWidget, reason: 'play 3 games: 1/3');
      expect(find.textContaining('2/4 stickers · new card in'), findsOneWidget);
    });

    testWidgets("a brand game's sheet names its brand and links to the brand's page", (tester) async {
      await pumpArcade(tester);
      await tester.pumpAndSettle();
      final card = find.byKey(const Key('arcade-game-glow-hunt'));
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('arcade-sheet-brand')), findsNothing, reason: 'not a brand game');
      Navigator.of(tester.element(find.byKey(const Key('arcade-insert-coin')))).pop();
      await tester.pumpAndSettle();

      final weme = find.byKey(const Key('arcade-game-weme-half-half'));
      await tester.ensureVisible(weme);
      await tester.tap(weme);
      await tester.pumpAndSettle();
      expect(find.text('by Fizz Co › more from them'), findsOneWidget);
      await tester.tap(find.byKey(const Key('arcade-sheet-brand')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BrandProfileScreen), findsOneWidget);
    });

    testWidgets("opened from a brand's page, the game's sheet waits for the server and names the brand", (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // A real network takes a while: the sheet must not open before the server's answer.
      final fast = ApiClient.httpClient;
      ApiClient.httpClient = MockClient((req) async {
        if (req.url.path.endsWith('/arcade/scores')) await Future<void>.delayed(const Duration(milliseconds: 400));
        final copy = http.Request(req.method, req.url)..headers.addAll(req.headers);
        if (req is http.Request) copy.bodyBytes = req.bodyBytes;
        return http.Response.fromStream(await fast.send(copy));
      });
      await tester.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
          home: const ArcadeScreen(initialGameId: 'weme-half-half'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('arcade-insert-coin')), findsNothing, reason: 'still waiting for the server');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('arcade-insert-coin')), findsOneWidget);
      expect(find.text('by Fizz Co › more from them'), findsOneWidget);
    });

    testWidgets('a full sticker card: OPEN +50 asks the server, which pays the chest once', (tester) async {
      final now = DateTime.now();
      final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      SharedPreferences.setMockInitialValues({
        'aura_arcade_daily_progress': jsonEncode({
          'lastPlayedDate': today,
          'streak': 1,
          'bestScores': {'glow-hunt': 60, 'dot-count': 30, 'unscramble': 20},
          'completedToday': ['glow-hunt', 'dot-count', 'unscramble'],
          'beatBestToday': true,
          'firstPlaysToday': ['dot-count'],
          'scale': 100,
        }),
      });
      await pumpArcade(tester);
      await tester.pump();
      final open = find.byKey(const Key('arcade-chest-claim'));
      await tester.ensureVisible(open);
      expect(find.text('🎁 Chest ready: +50 Aura'), findsOneWidget);
      await tester.tap(open);
      await tester.pump();
      await tester.pump();
      expect(chestOpens, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('+50 Aura'), findsOneWidget);
      expect(find.text('From today’s chest. You ate 🔥'), findsOneWidget);
      expect(find.byKey(const Key('arcade-chest-open')), findsOneWidget);
      expect(open, findsNothing, reason: 'opened: no second tap');
      expect((await ArcadeProgressService.load()).chestOpenedToday, isTrue);
      ArcadeToast.dismiss();
      await tester.pump();
    });

    testWidgets('the server\'s bests show on the cards, and old local bests (not out of 100) are dropped', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'aura_arcade_daily_progress': jsonEncode({
          'lastPlayedDate': '2026-01-01',
          'streak': 2,
          'bestScores': {'aura-flash-tap': 812},
          'completedToday': [],
        }),
      });
      await pumpArcade(tester);
      await tester.pump();
      await tester.pump();
      final flash = tester.widget<GameCard>(find.byKey(const Key('arcade-game-aura-flash-tap')));
      expect(flash.bestScore, 0, reason: '812 was in the old points');
      final glow = tester.widget<GameCard>(find.byKey(const Key('arcade-game-glow-hunt')));
      expect(glow.bestScore, 40);
      expect(pixel(tester, 'arcade-aura-total'), '40');
    });
  });

  group('scores out of 100', () {
    test('every game has a scale, and each maps into 0–100', () {
      expect(arcadeScaledGames.toSet(), kArcadeGames.map((g) => g.id).toSet());
      for (final id in arcadeScaledGames) {
        expect(arcadeAura(id, 0), kArcadeMinScore, reason: id);
        expect(arcadeAura(id, 999999), 100, reason: id);
        expect(arcadeAura(id, -50), kArcadeMinScore, reason: id);
      }
      expect(arcadeAura('perfect-stop', 400), 50);
      expect(arcadeAura('aura-flash-tap', 1200 - 450), 50, reason: '450 ms average reaction');
      expect(arcadeAura('aura-flash-tap', 1200 - 700), kArcadeMinScore, reason: 'slow, but never 0');
    });

    test('the card after a run says what it earned', () {
      String say(int score, ArcadeRunResult? r) {
        final t = ArcadeToastText.run(score, r);
        return '${t.title} | ${t.detail}';
      }

      expect(say(72, null), 'Score 72 saved | It will be sent when you are online.');
      const better = ArcadeRunResult(score: 72, bestScore: 72, previousBest: 60, auraGained: 12);
      expect(say(72, better), '+12 Aura | New best 72 / 100');
      const birthday = ArcadeRunResult(score: 100, bestScore: 100, previousBest: 0, auraGained: 200, birthdayBonus: 100);
      expect(say(100, birthday), '+200 Aura | New best 100 / 100 · birthday double');
      const worse = ArcadeRunResult(score: 50, bestScore: 72, previousBest: 72, auraGained: 0);
      expect(say(50, worse), 'Best stays 72 / 100 | Beat it to earn more Aura.');
      const held = ArcadeRunResult(score: 80, bestScore: 80, previousBest: 72, auraGained: 0, held: true);
      expect(say(80, held), contains('on hold'));
    });
  });

  group('sending scores', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'api_access_token': 't', 'api_user_id': 'u1'});
    });
    tearDown(() => ApiClient.httpClient = http.Client());

    test('offline runs wait on the phone (best per game) and go with the next flush', () async {
      ApiClient.httpClient = MockClient((_) async => throw const SocketExceptionLike());
      expect(await ArcadeScoreApi.submit('dot-count', 40), isNull);
      expect(await ArcadeScoreApi.submit('dot-count', 70), isNull);
      expect(await ArcadeScoreApi.submit('dot-count', 55), isNull);
      expect(await ArcadeScoreApi.pendingScores(), {'dot-count': 70});

      final sent = <String>[];
      ApiClient.httpClient = MockClient((req) async {
        sent.add(req.body);
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {'gameId': 'dot-count', 'score': 70, 'bestScore': 70, 'previousBest': 0, 'auraGained': 70},
          }),
          200,
        );
      });
      expect(await ArcadeScoreApi.flushPending(), 70);
      expect(sent, [
        jsonEncode({'gameId': 'dot-count', 'score': 70}),
      ]);
      expect(await ArcadeScoreApi.pendingScores(), isEmpty);
    });
  });
}

class SocketExceptionLike implements Exception {
  const SocketExceptionLike();
}
