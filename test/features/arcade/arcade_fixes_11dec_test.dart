import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/arcade_scoring.dart';
import 'package:aura_app/features/arcade/games/catch_the_aura_game.dart';
import 'package:aura_app/features/arcade/games/glow_hunt_game.dart';
import 'package:aura_app/features/arcade/games/swipe_direction_rush_game.dart';
import 'package:aura_app/features/arcade/pop/arcade_clock.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';

// Suhani's arcade reports, 11 Dec 2026, each with the test that would have caught it.
void main() {
  Future<List<int>> open(WidgetTester tester, Widget Function(void Function(int)) build, String start) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scores = <int>[];
    await tester.pumpWidget(MaterialApp(home: build(scores.add)));
    await tester.tap(find.text(start));
    await tester.pump();
    return scores;
  }

  group('a move\'s message shows what the shown score did', () {
    test('raw points become the change out of 100', () {
      // Glow Hunt: 300 raw points = 100. A red glow is −15 raw = −5 shown.
      expect(arcadeChange('glow-hunt', 30, 15), '−5');
      expect(arcadeChange('glow-hunt', 0, 30), '+9'); // the shown score floors at 1, so 1 → 10
      // Already at 0: nothing to lose, so no number.
      expect(arcadeChange('glow-hunt', 0, -15), '');
      expect(arcadeChangeLabel('Red!', 'glow-hunt', 0, -15), 'Red!');
      expect(arcadeChangeLabel('Red!', 'glow-hunt', 30, 15), 'Red!  −5');
    });

    testWidgets('Glow Hunt never says "−15" while the score moves by 5 or not at all', (tester) async {
      await open(tester, (fin) => GlowHuntGame(bestScore: 0, onBack: () {}, onFinish: fin), 'START RUN');
      for (var t = 0; t < 30000; t += 200) {
        for (var cell = 0; cell < 9; cell++) {
          final f = find.byKey(Key('glow-cell-$cell'));
          if (f.evaluate().isNotEmpty) await tester.tap(f, warnIfMissed: false);
        }
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('−15'), findsNothing);
      }
    });
  });

  testWidgets('Catch The Aura: once the run is over, the combo stat is the best combo', (tester) async {
    await open(tester, (fin) => CatchTheAuraGame(bestScore: 0, onBack: () {}, onFinish: fin), 'START RUN');
    for (var t = 0; t < 22000; t += 300) {
      final orb = find.byType(IgnorePointer).evaluate().where((e) {
        final w = e.widget as IgnorePointer;
        return w.ignoring && w.child is Container;
      });
      if (orb.isNotEmpty) await tester.tapAt(tester.getCenter(find.byWidget(orb.first.widget)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('BEST COMBO'), findsOneWidget);
    expect(find.text('x0'), findsNothing, reason: 'the summary has a best combo above 0');
  });

  testWidgets('Swipe Rush: the panel spans the screen, so its hint never touches the border', (tester) async {
    await open(tester, (fin) => SwipeDirectionRushGame(bestScore: 0, onBack: () {}, onFinish: fin), 'START RUSH');
    await tester.pump(const Duration(milliseconds: 300));
    final panel = tester.getRect(find.byKey(const Key('swipe-board')));
    final hint = tester.getRect(find.text('Swipe anywhere in this panel'));
    expect(panel.width, greaterThan(900));
    expect(hint.left - panel.left, greaterThan(16));
    expect(panel.right - hint.right, greaterThan(16));
  });

  testWidgets('a game played for 0 is not "Not tried yet"', (tester) async {
    final game = kArcadeGames.first;
    Future<void> card({required bool tried}) => tester.pumpWidget(
      MaterialApp(
        home: ArcadeClock(
          child: Center(
            child: SizedBox(
              width: 200,
              height: 300,
              child: GameCard(game: game, bestScore: 0, completed: false, tried: tried, onTap: () {}),
            ),
          ),
        ),
      ),
    );
    await card(tried: false);
    expect(find.text('Not tried yet'), findsOneWidget);
    await card(tried: true);
    expect(find.text('Not tried yet'), findsNothing);
    expect(find.text('Best 0 · +100 to farm'), findsOneWidget);
  });
}
