import 'api_client.dart';

/// One challenge on the Founding 1,000 screen.
typedef FounderChallenge =
    ({
      String challengeId,
      String title,
      String? status,
      String? thumbnailUrl,
      int players,
      bool qualifies,
    });

/// Founder Creator status (backend `GET /creator/founder`, ADR 158 + 162:
/// "Founding 1,000", the first creators to complete the milestone).
class FounderStatus {
  final bool enabled;
  final bool isFounder;
  final int? founderNumber;
  final num multiplier;
  final int multiplierMonths;
  final DateTime? multiplierEndsAt;
  final int? joinRank;
  final int maxCreators;
  final int spotsLeft;
  final bool joinedInTime;
  final int minChallenges;
  final int minPlayersPerChallenge;
  final int qualifyingChallenges;
  final int approvedChallenges;
  final int inReviewChallenges;
  final int totalPlayers;
  final List<FounderChallenge> challenges;

  const FounderStatus({
    this.enabled = false,
    this.isFounder = false,
    this.founderNumber,
    this.multiplier = 1,
    this.multiplierMonths = 0,
    this.multiplierEndsAt,
    this.joinRank,
    this.maxCreators = 0,
    this.spotsLeft = 0,
    this.joinedInTime = false,
    this.minChallenges = 0,
    this.minPlayersPerChallenge = 0,
    this.qualifyingChallenges = 0,
    this.approvedChallenges = 0,
    this.inReviewChallenges = 0,
    this.totalPlayers = 0,
    this.challenges = const [],
  });

  /// Challenges still to bring up to the player count.
  int get challengesToGo =>
      (minChallenges - qualifyingChallenges).clamp(0, minChallenges);

  /// Challenges that reached the player count.
  List<FounderChallenge> get completed =>
      challenges.where((c) => c.qualifies).toList();

  /// Challenges that still need players, closest to done first.
  List<FounderChallenge> get needPlayers =>
      challenges.where((c) => !c.qualifies).toList()
        ..sort((a, b) => b.players.compareTo(a.players));

  /// Challenges still to add before there are enough to complete.
  int get challengesToAdd =>
      (minChallenges - challenges.length).clamp(0, minChallenges);

  factory FounderStatus.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    return FounderStatus(
      enabled: j['enabled'] == true,
      isFounder: j['isFounder'] == true,
      founderNumber: (j['founderNumber'] as num?)?.toInt(),
      multiplier: (j['multiplier'] as num?) ?? 1,
      multiplierMonths: n(j['multiplierMonths']),
      multiplierEndsAt: DateTime.tryParse('${j['multiplierEndsAt'] ?? ''}'),
      joinRank: (j['joinRank'] as num?)?.toInt(),
      maxCreators: n(j['maxCreators']),
      spotsLeft: n(j['spotsLeft']),
      joinedInTime: j['joinedInTime'] == true,
      minChallenges: n(j['minChallenges']),
      minPlayersPerChallenge: n(j['minPlayersPerChallenge']),
      qualifyingChallenges: n(j['qualifyingChallenges']),
      approvedChallenges: n(j['approvedChallenges']),
      inReviewChallenges: n(j['inReviewChallenges']),
      totalPlayers: n(j['totalPlayers']),
      challenges: [
        for (final c in (j['challenges'] as List? ?? const []))
          if (c is Map)
            (
              challengeId: '${c['challengeId'] ?? ''}',
              title: (c['title'] as String?) ?? '',
              status: c['status'] as String?,
              thumbnailUrl: c['thumbnailUrl'] as String?,
              players: n(c['players']),
              qualifies: c['qualifies'] == true,
            ),
      ],
    );
  }
}

/// Insights, participants first (backend `GET /creator/insights/players`).
class PlayerInsights {
  final int players;
  final int playerChallenges;
  final int entries;
  final num entriesPerPlayer;
  final int auraFromPlayers;
  final int newFollowers;
  final List<MapEntry<String, num>> series;
  final ({String date, int players})? bestDay;
  final List<Map<String, dynamic>> challenges;
  final List<Map<String, dynamic>> topFans;
  final int? rank;
  final int gapToNext;
  final FounderStatus founder;

  const PlayerInsights({
    this.players = 0,
    this.playerChallenges = 0,
    this.entries = 0,
    this.entriesPerPlayer = 0,
    this.auraFromPlayers = 0,
    this.newFollowers = 0,
    this.series = const [],
    this.bestDay,
    this.challenges = const [],
    this.topFans = const [],
    this.rank,
    this.gapToNext = 0,
    this.founder = const FounderStatus(),
  });

  factory PlayerInsights.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final t = (j['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
    final best = j['bestDay'] as Map?;
    final rank = (j['rank'] as Map?)?.cast<String, dynamic>() ?? const {};
    List<Map<String, dynamic>> list(Object? v) => [
      for (final e in (v as List? ?? const []))
        if (e is Map) e.cast<String, dynamic>(),
    ];
    return PlayerInsights(
      players: n(t['players']),
      playerChallenges: n(t['playerChallenges']),
      entries: n(t['entries']),
      entriesPerPlayer: (t['entriesPerPlayer'] as num?) ?? 0,
      auraFromPlayers: n(t['auraFromPlayers']),
      newFollowers: n(t['newFollowers']),
      series: [
        for (final p in list(j['series']))
          MapEntry('${p['date'] ?? ''}', (p['players'] as num?) ?? 0),
      ],
      bestDay:
          best == null
              ? null
              : (date: '${best['date'] ?? ''}', players: n(best['players'])),
      challenges: list(j['challenges']),
      topFans: list(j['topFans']),
      rank: (rank['rank'] as num?)?.toInt(),
      gapToNext: n(rank['gapToNext']),
      founder:
          j['founder'] is Map
              ? FounderStatus.fromJson((j['founder'] as Map).cast())
              : const FounderStatus(),
    );
  }
}

class CreatorEconomyService {
  final _client = ApiClient();

  /// `GET /creator/insights/players?dateRange=…` — throws on failure.
  Future<PlayerInsights> fetchPlayerInsights(String dateRange) async {
    final res = await _client.get(
      '/creator/insights/players?dateRange=$dateRange',
      auth: true,
    );
    if (res['status'] != 'success') {
      throw Exception(res['message'] ?? "Couldn't load insights");
    }
    final data = (res['data'] as Map?)?['insights'];
    return PlayerInsights.fromJson(
      data is Map ? data.cast<String, dynamic>() : const {},
    );
  }

  /// `GET /creator/founder` — throws on failure.
  Future<FounderStatus> fetchFounder() async {
    final res = await _client.get('/creator/founder', auth: true);
    if (res['status'] != 'success') {
      throw Exception(res['message'] ?? "Couldn't load Founder status");
    }
    final data = (res['data'] as Map?)?['founder'];
    return FounderStatus.fromJson(
      data is Map ? data.cast<String, dynamic>() : const {},
    );
  }
}
