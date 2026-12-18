import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/widgets/game_card.dart';
import 'package:aura_app/features/dashboard/widgets/home_arcade_grid.dart';

// Ritesh, 11 Dec 2026: Home's 40 tiny arcade icons looked off. The user, 14 Dec 2026: show just
// a few games, newest first.
void main() {
  test('every game has the date it was added', () {
    for (final g in kArcadeGames) {
      expect(kArcadeAddedOn[g.id], isNotNull, reason: '${g.id} needs a date in kArcadeAddedOn');
    }
  });

  test('Home shows the newest few games, newest first', () {
    final shown = homeArcadeGames(kArcadeGames);
    expect(shown.length, kHomeArcadeCount);
    expect(shown.length % kHomeArcadeColumns, 0, reason: 'full rows only');
    final dates = [for (final g in shown) kArcadeAddedOn[g.id]!];
    for (var i = 1; i < dates.length; i++) {
      expect(dates[i].compareTo(dates[i - 1]) <= 0, isTrue, reason: 'sorted newest first');
    }
    // The 10 Dec sports batch is the newest; the June originals never make Home's row.
    expect(shown.first.category, 'Sports');
    expect(shown.map((g) => g.id), isNot(contains('aura-flash-tap')));
    // The seasonal games have their own Christmas row on Home (ADR 049), so they never
    // appear in this one, however new they are.
    expect(shown.where((g) => g.category == kChristmasCategory), isEmpty);
    final newest = [
      for (final g in kArcadeGames)
        if (g.category != kChristmasCategory) kArcadeAddedOn[g.id]!,
    ].reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    expect(kArcadeAddedOn[shown.first.id], newest);
  });
}
