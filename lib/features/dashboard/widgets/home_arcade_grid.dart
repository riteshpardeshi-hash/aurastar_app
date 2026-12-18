import '../../arcade/widgets/game_card.dart';

/// How many games Home's Arcade card shows: the newest few, the rest are one tap away in the
/// Arcade (the user, 14 Dec 2026: "just show few games sorted descending, new games first").
const kHomeArcadeCount = 10;

/// Icons per row on Home's Arcade card, so the [kHomeArcadeCount] games make two full rows.
const kHomeArcadeColumns = 5;

/// [games] newest first, by [kArcadeAddedOn]; games added together keep the catalogue's order
/// reversed (the later entry is the newer one). A game with no date counts as oldest.
List<GameCardData> arcadeNewestFirst(List<GameCardData> games) {
  final indexed = [for (var i = 0; i < games.length; i++) (i, games[i])];
  indexed.sort((a, b) {
    final da = kArcadeAddedOn[a.$2.id] ?? '';
    final db = kArcadeAddedOn[b.$2.id] ?? '';
    final byDate = db.compareTo(da);
    return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// The games Home's Arcade row shows: the [kHomeArcadeCount] newest available ones. Seasonal
/// games have their own Christmas row (ADR 049), so they are left out here.
List<GameCardData> homeArcadeGames(List<GameCardData> games) => arcadeNewestFirst(
  games.where((g) => g.available && g.category != kChristmasCategory).toList(),
).take(kHomeArcadeCount).toList();
