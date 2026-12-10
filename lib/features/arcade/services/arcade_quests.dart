import 'dart:math' as math;

import '../widgets/game_card.dart';
import 'arcade_progress_service.dart';

/// One of the day's four quests, worked out from today's progress on the phone.
class ArcadeQuest {
  final String label;

  /// The few words under its sticker.
  final String short;
  final String emoji;
  final int progress;
  final int goal;

  const ArcadeQuest(this.label, {required this.short, required this.emoji, required this.progress, this.goal = 1});

  bool get done => progress >= goal;
}

/// Today's quests, in a fixed order (their stickers keep their spots on the card).
List<ArcadeQuest> arcadeQuestsFor(ArcadeProgress p) {
  final played = p.completedToday.length;
  return [
    ArcadeQuest('Play any game', short: 'Play 1', emoji: '🎮', progress: math.min(1, played)),
    ArcadeQuest('Play 3 games ${math.min(3, played)}/3', short: 'Play 3', emoji: '🔁', progress: math.min(3, played), goal: 3),
    ArcadeQuest('Beat one of your bests', short: 'Beat best', emoji: '🏆', progress: p.beatBestToday ? 1 : 0),
    ArcadeQuest('Try a new game', short: 'New game', emoji: '✨', progress: p.firstPlaysToday.isNotEmpty ? 1 : 0),
  ];
}

/// The game the "GO" on the quest at [index] opens: one that can finish it.
/// - Play any game: today's [pick].
/// - Play 3 games: the pick if it isn't played yet today, else the next game not played today.
/// - Beat one of your bests: the game with the lowest best above 0 (the most room to beat).
/// - Try a new game: a game never scored, chosen by the day so it changes daily.
/// Falls back to [pick] when nothing fits (e.g. every game already has a best).
GameCardData? arcadeQuestGame(int index, ArcadeProgress p, GameCardData? pick, {DateTime? day}) {
  final games = kArcadeGames.where((g) => g.available).toList();
  final notToday = games.where((g) => !p.completedToday.contains(g.id)).toList();
  switch (index) {
    case 1:
      if (pick != null && !p.completedToday.contains(pick.id)) return pick;
      return notToday.isNotEmpty ? notToday.first : pick;
    case 2:
      final scored = games.where((g) => (p.bestScores[g.id] ?? 0) > 0 && (p.bestScores[g.id] ?? 0) < 100).toList()
        ..sort((a, b) => p.bestScores[a.id]!.compareTo(p.bestScores[b.id]!));
      return scored.isNotEmpty ? scored.first : pick;
    case 3:
      final fresh = games.where((g) => (p.bestScores[g.id] ?? 0) == 0).toList();
      if (fresh.isEmpty) return pick;
      final d = day ?? DateTime.now();
      return fresh[(d.year * 372 + d.month * 31 + d.day) % fresh.length];
    default:
      return pick;
  }
}

/// "7h 49m" until midnight, when the sticker card starts over.
String arcadeTimeToReset(DateTime now) {
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final left = midnight.difference(now);
  final h = left.inHours, m = left.inMinutes % 60;
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}m' : '${m}m';
}
