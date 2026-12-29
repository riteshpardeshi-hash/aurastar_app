import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/brand_game_id.dart';
import '../widgets/game_card.dart';
import 'arcade_progress_service.dart';

/// What the server said about one finished run (backend ADR 170).
class ArcadeRunResult {
  final int score;
  final int bestScore;
  final int previousBest;
  final int auraGained;

  /// The part of [auraGained] that is a birthday's double Aura (backend ADR 198).
  final int birthdayBonus;
  final int? auraPoints;
  final bool held;

  /// The brand's game was paused or ended meanwhile, so the run can't count.
  final bool gone;

  const ArcadeRunResult({
    required this.score,
    required this.bestScore,
    required this.previousBest,
    required this.auraGained,
    this.birthdayBonus = 0,
    this.auraPoints,
    this.held = false,
    this.gone = false,
  });

  static const notLive = ArcadeRunResult(score: 0, bestScore: 0, previousBest: 0, auraGained: 0, gone: true);

  bool get isNewBest => bestScore == score && score > previousBest;

  factory ArcadeRunResult.fromJson(Map<String, dynamic> d) => ArcadeRunResult(
    score: (d['score'] as num?)?.toInt() ?? 0,
    bestScore: (d['bestScore'] as num?)?.toInt() ?? 0,
    previousBest: (d['previousBest'] as num?)?.toInt() ?? 0,
    auraGained: (d['auraGained'] as num?)?.toInt() ?? 0,
    birthdayBonus: (d['birthdayBonus'] as num?)?.toInt() ?? 0,
    auraPoints: (d['auraPoints'] as num?)?.toInt(),
    held: d['held'] == true,
  );
}

/// Today's daily quests as the server sees them (backend ADR 174).
class ArcadeToday {
  final bool chestReady;
  final bool chestClaimed;
  final int chestAura;
  const ArcadeToday({this.chestReady = false, this.chestClaimed = false, this.chestAura = 50});

  factory ArcadeToday.fromJson(Map<String, dynamic> d) => ArcadeToday(
    chestReady: d['chestReady'] == true,
    chestClaimed: d['chestClaimed'] == true,
    chestAura: (d['chestAura'] as num?)?.toInt() ?? 50,
  );
}

/// The brand an arcade game belongs to (backend ADR 175): set in the admin panel, shown on the
/// game's sheet with a link to the brand's page.
class ArcadeGameBrand {
  final String id;
  final String name;
  final String? avatar;
  const ArcadeGameBrand({required this.id, required this.name, this.avatar});

  static ArcadeGameBrand? fromJson(Object? d) {
    if (d is! Map<String, dynamic>) return null;
    final id = d['id'] as String?;
    if (id == null || id.isEmpty) return null;
    return ArcadeGameBrand(id: id, name: (d['displayName'] as String?) ?? '', avatar: d['avatar'] as String?);
  }
}

/// What opening the daily chest did. [opened] is false when the server refused ([message] says
/// why) or couldn't be reached ([message] is null then).
class ArcadeChestResult {
  final bool opened;
  final bool alreadyOpen;
  final int auraGained;
  final bool held;
  final String? message;
  const ArcadeChestResult({required this.opened, this.alreadyOpen = false, this.auraGained = 0, this.held = false, this.message});
}

/// Aura Arcade scores on the server: every game scores 0–100, that score is Aura, and only a
/// player's best score in a game counts. A run that can't be sent (offline) waits on the phone
/// and goes with the next one; only the best waiting score per game is kept, since only the
/// best can earn anything.
class ArcadeScoreApi {
  static const _pendingKey = kArcadePendingScoresKey;

  /// My best score in every game, from the server; null when it can't be reached.
  static Future<Map<String, int>?> fetchBests() async => (await fetchStanding())?.bests;

  /// My best score in every game, today's quests and chest, and the brand each brand game
  /// belongs to; also lists the brands' live games ([arcadeBrandGames]). Null when the server can't be reached.
  static Future<({Map<String, int> bests, ArcadeToday today, Map<String, ArcadeGameBrand> brands})?> fetchStanding() async {
    try {
      final res = await ApiClient().get('/arcade/scores', auth: true);
      if (res['status'] != 'success') return null;
      final data = res['data'] as Map<String, dynamic>;
      final games = data['games'] as List? ?? const [];
      arcadeBrandGames.value = [
        for (final g in games.cast<Map<String, dynamic>>())
          if (GameCardData.brandGame(g) case final card?) card,
      ];
      return (
        bests: {
          for (final g in games.cast<Map<String, dynamic>>())
            g['gameId'] as String: (g['bestScore'] as num?)?.toInt() ?? 0,
        },
        today: data['today'] is Map<String, dynamic>
            ? ArcadeToday.fromJson(data['today'] as Map<String, dynamic>)
            : const ArcadeToday(),
        brands: {
          for (final g in games.cast<Map<String, dynamic>>())
            if (ArcadeGameBrand.fromJson(g['brand']) case final b?) g['gameId'] as String: b,
        },
      );
    } catch (e) {
      debugPrint('[Arcade] scores not loaded: $e');
      return null;
    }
  }

  /// Opens today's chest: the server checks the four quests and credits the Aura, once a day.
  static Future<ArcadeChestResult> openChest() async {
    try {
      final res = await ApiClient().post('/arcade/chest', const {}, auth: true);
      if (res['status'] == 'success') {
        final d = res['data'] as Map<String, dynamic>;
        return ArcadeChestResult(
          opened: true,
          auraGained: (d['auraGained'] as num?)?.toInt() ?? 0,
          held: d['held'] == true,
        );
      }
      final message = res['message'] as String?;
      return ArcadeChestResult(
        opened: false,
        alreadyOpen: message?.contains('already open') ?? false,
        message: message ?? 'The chest didn\'t open. Try again in a sec.',
      );
    } catch (e) {
      debugPrint('[Arcade] chest not opened: $e');
      return const ArcadeChestResult(opened: false);
    }
  }

  /// Sends one finished run. Returns the server's answer, or null when it couldn't be sent (the
  /// run then waits on the phone for [flushPending]).
  static Future<ArcadeRunResult?> submit(String gameId, int score) async {
    final result = await _send(gameId, score);
    if (result == null) await _keepPending(gameId, score);
    return result;
  }

  /// Sends the runs that waited on the phone. Returns the Aura they earned.
  static Future<int> flushPending() async {
    final pending = await pendingScores();
    if (pending.isEmpty) return 0;
    var earned = 0;
    final left = <String, int>{};
    for (final e in pending.entries) {
      final r = await _send(e.key, e.value);
      if (r == null) {
        left[e.key] = e.value;
      } else {
        earned += r.auraGained;
      }
    }
    await _savePending(left);
    return earned;
  }

  /// Runs waiting to be sent: game → its best waiting score.
  static Future<Map<String, int>> pendingScores() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pendingKey);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  static Future<ArcadeRunResult?> _send(String gameId, int score) async {
    try {
      final res = await ApiClient().send('POST', '/arcade/scores', body: {'gameId': gameId, 'score': score});
      if (res.body['status'] != 'success') {
        debugPrint('[Arcade] score refused: ${res.message}');
        // The backend's own answer ('fail'), not a proxy's 404 page: waiting would never help.
        final gone = res.statusCode == 404 && res.body['status'] == 'fail' && isBrandGameId(gameId);
        return gone ? ArcadeRunResult.notLive : null;
      }
      return ArcadeRunResult.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      debugPrint('[Arcade] score not sent: $e');
      return null;
    }
  }

  static Future<void> _keepPending(String gameId, int score) async {
    final pending = await pendingScores();
    if ((pending[gameId] ?? -1) >= score) return;
    pending[gameId] = score;
    await _savePending(pending);
  }

  static Future<void> _savePending(Map<String, int> pending) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (pending.isEmpty) {
        await prefs.remove(_pendingKey);
      } else {
        await prefs.setString(_pendingKey, jsonEncode(pending));
      }
    } catch (_) {}
  }
}
