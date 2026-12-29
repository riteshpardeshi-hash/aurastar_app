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
    for (final (family, file) in [('ClashDisplay', 'ClashDisplay-Bold.otf'), ('SpaceGrotesk', 'SpaceGrotesk-Bold.ttf')]) {
      await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file'))).load();
    }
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
}
