import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/pop/pop_palette.dart';
import 'package:aura_app/features/arcade/pop/pop_widgets.dart';
import 'package:aura_app/features/arcade/pop/sticker_card.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/arcade/services/arcade_progress_service.dart';
import 'package:aura_app/features/arcade/services/arcade_quests.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

GameCardData _game(String id) => kArcadeGames.firstWhere((g) => g.id == id);

/// The sticker card alone, in a page of the given brightness.
Future<void> _pumpCard(
  WidgetTester tester,
  ArcadeProgress p, {
  Brightness brightness = Brightness.dark,
  VoidCallback? onGo,
  VoidCallback? onOpenChest,
  bool chestOpened = false,
  bool still = true,
}) async {
  final quests = arcadeQuestsFor(p);
  final next = quests.indexWhere((q) => !q.done);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(platformBrightness: brightness, disableAnimations: still),
      child: MaterialApp(
        home: Scaffold(
          body: StickerCard(
            quests: quests,
            time: ValueNotifier(1.3),
            resetIn: '7h 49m',
            nextIndex: next < 0 ? null : next,
            nextGame: next < 0 ? null : arcadeQuestGame(next, p, _game('glow-hunt')),
            onGo: onGo ?? () {},
            chestOpened: chestOpened,
            onOpenChest: onOpenChest ?? () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('daily quests', () {
    test('a first score counts as a new game, not a beaten best', () {
      final p = const ArcadeProgress().withScore('dot-count', 40);
      expect(p.firstPlaysToday, ['dot-count']);
      expect(p.beatBestToday, isFalse);
      final quests = arcadeQuestsFor(p);
      expect(quests.map((q) => q.done), [true, false, false, true]);
      expect(quests[1].label, 'Play 3 games 1/3');
      expect((quests[1].progress, quests[1].goal), (1, 3));
    });

    test('beating an earlier best ticks "beat one of your bests", a worse run does not', () {
      final start = ArcadeProgress(bestScores: const {'glow-hunt': 50}, lastPlayedDate: _day(DateTime(2020)));
      expect(start.withScore('glow-hunt', 45).beatBestToday, isFalse);
      final better = start.withScore('glow-hunt', 45).withScore('glow-hunt', 70);
      expect(better.beatBestToday, isTrue);
      expect(better.firstPlaysToday, isEmpty);
    });

    test('three games and a beaten best and a new game: all four, and they survive a save', () {
      var p = const ArcadeProgress(bestScores: {'glow-hunt': 50});
      p = p.withScore('glow-hunt', 60).withScore('unscramble', 30).withScore('odd-shade', 20);
      expect(arcadeQuestsFor(p).every((q) => q.done), isTrue);
      final back = ArcadeProgress.fromJson(p.toJson());
      expect(back.beatBestToday, isTrue);
      expect(back.firstPlaysToday, ['unscramble', 'odd-shade']);
    });

    test('a new day starts with no quests done', () {
      final old = ArcadeProgress(
        lastPlayedDate: _day(DateTime.now().subtract(const Duration(days: 1))),
        completedToday: const ['dot-count'],
        beatBestToday: true,
        firstPlaysToday: const ['dot-count'],
      ).normalized();
      expect(arcadeQuestsFor(old).any((q) => q.done), isFalse);
    });

    test('the streak shows 0 once a day was missed', () {
      final yesterday = _day(DateTime.now().subtract(const Duration(days: 1)));
      final twoDaysAgo = _day(DateTime.now().subtract(const Duration(days: 2)));
      expect(ArcadeProgress(streak: 4, lastPlayedDate: yesterday).currentStreak, 4);
      expect(ArcadeProgress(streak: 4, lastPlayedDate: twoDaysAgo).currentStreak, 0);
    });
  });

  group('the game a quest\'s GO opens', () {
    final pick = _game('glow-hunt');
    const p = ArcadeProgress(
      bestScores: {'glow-hunt': 70, 'dot-count': 20, 'archery': 100},
      completedToday: ['glow-hunt'],
    );

    test('play any game: today\'s pick', () => expect(arcadeQuestGame(0, p, pick), pick));

    test('play 3 games: a game not played today, never the one just played', () {
      final g = arcadeQuestGame(1, p, pick)!;
      expect(p.completedToday, isNot(contains(g.id)));
      expect(arcadeQuestGame(1, const ArcadeProgress(), pick), pick, reason: 'the pick, while it is unplayed');
    });

    test('beat one of your bests: the lowest best that can still go up (not a 100)', () {
      expect(arcadeQuestGame(2, p, pick)!.id, 'dot-count');
      expect(arcadeQuestGame(2, const ArcadeProgress(), pick), pick, reason: 'no bests yet: the pick');
    });

    test('try a new game: one never scored, the same all day, changing over days', () {
      final a = arcadeQuestGame(3, p, pick, day: DateTime(2026, 12, 10))!;
      expect(p.bestScores[a.id], isNull);
      expect(arcadeQuestGame(3, p, pick, day: DateTime(2026, 12, 10)), a);
      final week = {for (var d = 1; d <= 7; d++) arcadeQuestGame(3, p, pick, day: DateTime(2026, 12, d))!.id};
      expect(week.length, greaterThan(1));
    });
  });

  test('the countdown to a fresh card', () {
    expect(arcadeTimeToReset(DateTime(2026, 12, 10, 16, 11)), '7h 49m');
    expect(arcadeTimeToReset(DateTime(2026, 12, 10, 23, 55)), '5m');
  });

  group('sticker card', () {
    testWidgets('done quests have stickers, the rest show what is left, and GO names a game', (tester) async {
      final p = const ArcadeProgress().withScore('dot-count', 40);
      var went = 0;
      await _pumpCard(tester, p, onGo: () => went++);
      expect(find.byKey(const Key('arcade-quest-0-done')), findsOneWidget);
      expect(find.byKey(const Key('arcade-quest-1')), findsOneWidget);
      expect(find.byKey(const Key('arcade-quest-3-done')), findsOneWidget);
      expect(find.text('2/4 stickers · new card in 7h 49m'), findsOneWidget);
      expect(find.text('Play 3\n1/3'), findsOneWidget);
      expect(find.text('🔁 Play 3 games 1/3'), findsOneWidget);
      expect(find.textContaining('Try '), findsOneWidget);
      expect(find.byKey(const Key('arcade-quest-one-left')), findsNothing);
      expect(find.byKey(const Key('arcade-chest')), findsOneWidget);
      await tester.tap(find.byKey(const Key('arcade-quest-go')));
      expect(went, 1);
    });

    testWidgets('one quest left: "1 left!"; all four: the chest is ready, OPEN +50 opens it', (tester) async {
      var p = const ArcadeProgress(bestScores: {'glow-hunt': 50});
      p = p.withScore('unscramble', 30).withScore('odd-shade', 20).withScore('dot-count', 10);
      await _pumpCard(tester, p);
      expect(find.byKey(const Key('arcade-quest-one-left')), findsOneWidget);
      expect(find.text('🏆 Beat one of your bests'), findsOneWidget);
      expect(find.byKey(const Key('arcade-chest-claim')), findsNothing);

      var opens = 0;
      await _pumpCard(tester, p.withScore('glow-hunt', 60), onOpenChest: () => opens++);
      expect(find.byKey(const Key('arcade-chest-ready')), findsOneWidget);
      expect(find.text('🎁 Chest ready: +50 Aura'), findsOneWidget);
      expect(find.byKey(const Key('arcade-quest-go')), findsNothing);
      await tester.tap(find.byKey(const Key('arcade-chest-claim')));
      await tester.tap(find.byKey(const Key('arcade-chest-ready')));
      expect(opens, 2, reason: 'OPEN and the chest itself both open it');

      await _pumpCard(tester, p.withScore('glow-hunt', 60), chestOpened: true);
      expect(find.byKey(const Key('arcade-chest-open')), findsOneWidget);
      expect(find.text('🎉 Chest opened · +50 Aura'), findsOneWidget);
      expect(find.byKey(const Key('arcade-chest-claim')), findsNothing);
    });

    testWidgets('opening the chest bursts it open with confetti', (tester) async {
      var p = const ArcadeProgress(bestScores: {'glow-hunt': 50});
      p = p.withScore('unscramble', 30).withScore('odd-shade', 20).withScore('glow-hunt', 60);
      final opened = ValueNotifier(false);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: opened,
              builder: (_, o, _) =>
                  StickerCard(quests: arcadeQuestsFor(p), time: ValueNotifier(1.3), resetIn: '5h', chestOpened: o, onOpenChest: () {}),
            ),
          ),
        ),
      );
      final confetti = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ConfettiPainter);
      expect(confetti, findsNothing);
      opened.value = true;
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(confetti, findsWidgets);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('arcade-chest-open')), findsOneWidget);
    });

    testWidgets('a quest done while a game covers the arcade slaps its sticker on when the arcade shows', (tester) async {
      final values = <double>[];
      Widget host({required bool active, required bool showing}) => MaterialApp(
        home: TickerMode(
          enabled: showing,
          child: Celebrate(
            active: active,
            builder: (_, t) {
              values.add(t);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(host(active: false, showing: false));
      await tester.pumpWidget(host(active: true, showing: false));
      await tester.pump(const Duration(seconds: 2));
      expect(values.last, 0, reason: 'still waiting: the game is on top');
      await tester.pumpWidget(host(active: true, showing: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(values.last, inExclusiveRange(0, 1), reason: 'playing now');
      await tester.pump(const Duration(seconds: 1));
      expect(values.last, 1);
    });

    testWidgets('finishing the last quest inside a game: back on the arcade, the sticker slaps on and the chest bursts', (
      tester,
    ) async {
      // Regression (10 Dec 2026, on the phone): the sticker's key changed when its quest was
      // done, so Flutter built a fresh sticker that started out finished and nothing played.
      var p = const ArcadeProgress(bestScores: {'glow-hunt': 50});
      p = p.withScore('unscramble', 30).withScore('odd-shade', 20).withScore('dot-count', 10);
      final progress = ValueNotifier(p);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: Scaffold(
            body: ValueListenableBuilder<ArcadeProgress>(
              valueListenable: progress,
              builder: (_, p, _) => StickerCard(quests: arcadeQuestsFor(p), time: ValueNotifier(1.3), resetIn: '5h'),
            ),
          ),
        ),
      );
      final confetti = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ConfettiPainter);
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();
      progress.value = p.withScore('glow-hunt', 60); // the game ends with a new best
      await tester.pump(const Duration(seconds: 2));
      nav.currentState!.pop();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(confetti, findsWidgets, reason: 'the celebration plays once the arcade shows');
      expect(find.byKey(const Key('arcade-quest-2-done')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(confetti, findsNothing);
      expect(find.byKey(const Key('arcade-chest-ready')), findsOneWidget, reason: 'ready: the player opens it');
    });

    testWidgets('light mode: a parchment card with dark ink, no pure white', (tester) async {
      await _pumpCard(tester, const ArcadeProgress(), brightness: Brightness.light);
      final card = tester.widget<Container>(find.byKey(const Key('arcade-quests')));
      expect((card.decoration as BoxDecoration).color, PopPalette.light.panel);
      expect(tester.widget<Text>(find.text("Today's sticker card")).style!.color, PopPalette.light.ink);
      expect(PopPalette.light.page, isNot(Colors.white));
      expect(PopPalette.dark.page, const Color(0xFF000000), reason: 'true dark');
    });
  });

  test('white text holds 4.5:1 on every game card colour', () {
    double lum(Color c) => c.computeLuminance();
    for (final g in kArcadeGames) {
      final bg = GameCard.accentOf(g);
      final ratio = (1.05) / (lum(bg) + .05);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: '${g.id} ${bg.toARGB32().toRadixString(16)}');
    }
  });

  group('arcade list', () {
    test('the daily pick is the same all day and changes between days', () {
      final a = arcadeGamesFor();
      final morning = ArcadeScreenPick.of(a, DateTime(2026, 12, 9, 8));
      expect(ArcadeScreenPick.of(a, DateTime(2026, 12, 9, 23)), morning);
      final week = {for (var d = 1; d <= 7; d++) ArcadeScreenPick.of(a, DateTime(2026, 12, d))};
      expect(week.length, greaterThan(1));
    });

    test('"New" shows for three weeks after a game was added, until it has a score', () {
      expect(isNewArcadeGame('dot-count', 0, now: DateTime(2026, 12, 9)), isTrue);
      expect(isNewArcadeGame('dot-count', 12, now: DateTime(2026, 12, 9)), isFalse);
      expect(isNewArcadeGame('dot-count', 0, now: DateTime(2027, 1, 5)), isFalse);
      expect(isNewArcadeGame('aura-flash-tap', 0, now: DateTime(2026, 12, 9)), isFalse);
    });
  });

  testWidgets('every game\'s art draws as it moves, without errors', (tester) async {
    final time = ValueNotifier<double>(0);
    await tester.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (final g in kArcadeGames)
              SizedBox(width: 60, height: 42, child: PopGameArt(game: g, color: GameCard.accentOf(g), time: time)),
          ],
        ),
      ),
    );
    for (var t = 0.0; t < 6; t += .37) {
      time.value = t;
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });

  test('the chest and confetti draw at every step', () {
    for (var o = 0.0; o <= 1; o += .25) {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      PopChestPainter(open: o, time: o * 3, wobble: o == 0).paint(canvas, const Size(58, 54));
      ConfettiPainter(t: o).paint(canvas, const Size(100, 100));
      rec.endRecording();
    }
  });
}
