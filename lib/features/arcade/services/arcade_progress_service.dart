import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

const _kStorageKey = 'aura_arcade_daily_progress';

/// Arcade runs played offline, waiting to be sent (see ArcadeScoreApi).
const kArcadePendingScoresKey = 'aura_arcade_pending_scores';

class ArcadeProgress {
  final String? lastPlayedDate;
  final int streak;
  final Map<String, int> bestScores;
  final List<String> completedToday;

  /// Today's run beat an earlier best (not a first score). Feeds the arcade's daily quests.
  final bool beatBestToday;

  /// Games scored for the very first time today. Feeds the arcade's daily quests.
  final List<String> firstPlaysToday;

  /// Today's chest has been opened (its Aura paid by the server, backend ADR 174).
  final bool chestOpenedToday;

  const ArcadeProgress({
    this.lastPlayedDate,
    this.streak = 0,
    this.bestScores = const {},
    this.completedToday = const [],
    this.beatBestToday = false,
    this.firstPlaysToday = const [],
    this.chestOpenedToday = false,
  });

  /// The streak as it stands now: kept while the last game was today or yesterday, 0 once a
  /// day has been missed (the stored [streak] only resets on the next game).
  int get currentStreak =>
      lastPlayedDate == _todayKey() || lastPlayedDate == _yesterdayKey() ? streak : 0;

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static String _yesterdayKey() {
    final d = DateTime.now().subtract(const Duration(days: 1));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  ArcadeProgress normalized() {
    if (lastPlayedDate == _todayKey()) return this;
    return ArcadeProgress(
      lastPlayedDate: lastPlayedDate,
      streak: streak,
      bestScores: bestScores,
      completedToday: const [],
    );
  }

  ArcadeProgress withScore(String gameId, int score) {
    final today = _todayKey();
    final alreadyPlayedToday = lastPlayedDate == today;
    final playedYesterday = lastPlayedDate == _yesterdayKey();
    final previous = bestScores[gameId] ?? 0;
    final firstEver = previous == 0;
    return ArcadeProgress(
      lastPlayedDate: today,
      streak: alreadyPlayedToday
          ? streak
          : playedYesterday
              ? streak + 1
              : 1,
      completedToday: completedToday.contains(gameId)
          ? completedToday
          : [...completedToday, gameId],
      bestScores: {
        ...bestScores,
        gameId: score > (bestScores[gameId] ?? 0) ? score : (bestScores[gameId] ?? 0),
      },
      beatBestToday: (alreadyPlayedToday && beatBestToday) || (!firstEver && score > previous),
      chestOpenedToday: alreadyPlayedToday && chestOpenedToday,
      firstPlaysToday: [
        if (alreadyPlayedToday) ...firstPlaysToday,
        if (firstEver && score > 0 && !(alreadyPlayedToday && firstPlaysToday.contains(gameId))) gameId,
      ],
    );
  }

  Map<String, dynamic> toJson() => {
        'lastPlayedDate': lastPlayedDate,
        'streak': streak,
        'bestScores': bestScores,
        'completedToday': completedToday,
        'beatBestToday': beatBestToday,
        'firstPlaysToday': firstPlaysToday,
        'chestOpenedToday': chestOpenedToday,
        'scale': 100,
      };

  /// The same progress with the server's bests (the higher of each, in case a run is still
  /// waiting to be sent).
  ArcadeProgress withServerBests(Map<String, int> server) => ArcadeProgress(
        lastPlayedDate: lastPlayedDate,
        streak: streak,
        completedToday: completedToday,
        beatBestToday: beatBestToday,
        firstPlaysToday: firstPlaysToday,
        chestOpenedToday: chestOpenedToday,
        bestScores: {
          // The server lists every game, 0 for one never scored: only real bests come in, so a
          // game played here (even for 0) stays "tried" and an unplayed one stays new.
          for (final e in server.entries)
            if (e.value > 0) e.key: e.value,
          for (final e in bestScores.entries)
            if (e.value > (server[e.key] ?? 0)) e.key: e.value,
        },
      );

  /// Bests saved before 7 Dec 2026 were in each game's own points (up to 1,200); scores are out
  /// of 100 now, so those are dropped (the server's bests replace them).
  factory ArcadeProgress.fromJson(Map<String, dynamic> json) => ArcadeProgress(
        lastPlayedDate: json['lastPlayedDate'] as String?,
        streak: (json['streak'] as num?)?.toInt() ?? 0,
        bestScores: json['scale'] != 100 ? const {} : Map<String, int>.from(
          (json['bestScores'] as Map? ?? {}).map(
            (k, v) => MapEntry(k as String, (v as num).toInt()),
          ),
        ),
        completedToday:
            List<String>.from(json['completedToday'] as List? ?? []),
        beatBestToday: json['beatBestToday'] == true,
        firstPlaysToday: List<String>.from(json['firstPlaysToday'] as List? ?? []),
        chestOpenedToday: json['chestOpenedToday'] == true,
      );

  /// The same progress with today's chest opened.
  ArcadeProgress withChestOpened() => ArcadeProgress(
        lastPlayedDate: lastPlayedDate,
        streak: streak,
        bestScores: bestScores,
        completedToday: completedToday,
        beatBestToday: beatBestToday,
        firstPlaysToday: firstPlaysToday,
        chestOpenedToday: true,
      );
}

class ArcadeProgressService {
  static Future<ArcadeProgress> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kStorageKey);
      if (raw == null) return const ArcadeProgress();
      return ArcadeProgress.fromJson(
              jsonDecode(raw) as Map<String, dynamic>)
          .normalized();
    } catch (_) {
      return const ArcadeProgress();
    }
  }

  /// Bumped after every save, so screens showing arcade progress (Home's "n / 40 today") stay
  /// current wherever the game was played from (a brand page, the arcade, …).
  static final ValueNotifier<int> saved = ValueNotifier(0);

  /// Forgets this phone's arcade progress and unsent runs when a session ends. They were kept
  /// per phone, not per account, so the next account to sign in saw the last one's bests,
  /// streak and stickers, and its unsent runs would have been credited to the new account
  /// (phone test, 14 Dec 2026). The server keeps each account's real bests.
  static Future<void> clearForSignOut() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kStorageKey);
      await prefs.remove(kArcadePendingScoresKey);
    } catch (_) {}
    saved.value++;
  }

  static Future<void> save(ArcadeProgress progress) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kStorageKey, jsonEncode(progress.toJson()));
    } catch (_) {}
    saved.value++;
  }
}
