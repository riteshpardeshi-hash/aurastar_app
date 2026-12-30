import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/after_hours/after_hours.dart';
import 'package:aura_app/features/arcade/pop/arcade_clock.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';

// Client, 29 Dec 2026: every game wears After Hours except the Christmas ones (ADR 054).
void main() {
  // The real letters: the test font's are far wider, and overflow where the app doesn't.
  setUpAll(() async {
    for (final (family, file) in [('BarlowCondensed', 'BarlowCondensed-ExtraBoldItalic.ttf'), ('ClashDisplay', 'ClashDisplay-Bold.otf'), ('SpaceGrotesk', 'SpaceGrotesk-Bold.ttf')]) {
      await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file'))).load();
    }
  });

  test('every After Hours game has its own picture', () async {
    final sizes = <String, int>{};
    for (final game in kArcadeGames.where(wearsAfterHours)) {
      final data = await rootBundle.load(AfterHoursArt.assetOf(game));
      sizes[game.id] = Object.hashAll(data.buffer.asUint8List());
      expect(data.lengthInBytes, lessThan(120 * 1024), reason: '${game.id}: keep the app small');
    }
    expect(sizes.values.toSet().length, sizes.length, reason: 'no two games share a picture');
  });

  for (final game in kArcadeGames) {
    final christmas = game.category == kChristmasCategory;
    testWidgets('${game.title} ${christmas ? 'keeps its Christmas look' : 'wears After Hours'}, card and game',
        (tester) async {
      // A small phone: nothing may overflow.
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        home: ArcadeClock(
          child: Center(
            child: SizedBox(width: 170, child: GameCard(game: game, bestScore: 0, completed: false, onTap: () {})),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AfterHoursArt), christmas ? findsNothing : findsOneWidget);

      await tester.pumpWidget(MaterialApp(home: kArcadeGameScreens[game.id]!(0, () {}, (_) {})));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AfterHoursBar), christmas ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  Future<void> start(WidgetTester tester) async {
    final button = find.byKey(const Key('arcade-start'));
    await tester.tap(button.evaluate().isNotEmpty ? button : find.byType(AfterHoursButton));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (width, height, scale) in [(320.0, 568.0, 1.0), (360.0, 640.0, 1.3)]) {
    for (final game in kArcadeGames.where(wearsAfterHours)) {
      testWidgets('${game.title}: nothing is cut off at ${width.round()}x${height.round()}, text ${scale}x', (tester) async {
        tester.view.physicalSize = Size(width, height);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(MaterialApp(home: kArcadeGameScreens[game.id]!(0, () {}, (_) {})));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'before the run');
        await start(tester);
        expect(tester.takeException(), isNull, reason: 'in the run');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2)); // a game's own short waits run out
      });
    }
  }

  // A 360x640 phone without its bars, through answers, timeouts and the result.
  for (final id in ['pattern-rush', 'rule-breaker', 'gully-catch', 'target-sum', 'swipe-direction-rush']) {
    for (final (size, scale) in [(const Size(320, 568), 1.0), (const Size(360, 568), 1.3)]) {
      testWidgets('$id: a whole run fits at ${size.width.round()}x568, text ${scale}x', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(MaterialApp(home: kArcadeGameScreens[id]!(0, () {}, (_) {})));
        await start(tester);
        for (var i = 0; i < 700; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: '${i / 10} s into the run');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }

  // Every frame used to rebuild the whole screen: 42 widgets, 60 times a second.
  for (final id in kArcadeGames.where((g) => g.category == 'Sports' || g.category == 'WeMe').map((g) => g.id)) {
    testWidgets('$id: a frame draws the board, not the whole screen again', (tester) async {
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: kArcadeGameScreens[id]!(0, () {}, (_) {})));
      await start(tester);
      var built = 0;
      debugOnRebuildDirtyWidget = (_, _) => built++;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      debugOnRebuildDirtyWidget = null;
      expect(built / 60, lessThan(20));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
