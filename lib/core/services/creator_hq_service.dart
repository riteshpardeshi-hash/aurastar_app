import 'api_client.dart';

/// One live challenge on Creator HQ, with its progress toward the
/// participant target (backend `GET /creator/hq`).
class HqLiveChallenge {
  final String challengeId;
  final String title;
  final String thumbnailUrl;
  final int participants;
  final int? target;
  final int toGo;
  final bool targetHit;

  const HqLiveChallenge({
    required this.challengeId,
    required this.title,
    this.thumbnailUrl = '',
    this.participants = 0,
    this.target,
    this.toGo = 0,
    this.targetHit = false,
  });

  /// 0–1 toward the target (1 once it's hit; 0 when there's no target).
  double get progress {
    if (targetHit) return 1;
    final t = target;
    if (t == null || t <= 0) return 0;
    return (participants / t).clamp(0.0, 1.0);
  }

  factory HqLiveChallenge.fromJson(Map<String, dynamic> j) => HqLiveChallenge(
    challengeId: '${j['challengeId'] ?? j['_id'] ?? ''}',
    title: (j['title'] as String?)?.trim() ?? '',
    thumbnailUrl: j['thumbnailUrl'] as String? ?? '',
    participants: (j['participants'] as num?)?.toInt() ?? 0,
    target: (j['target'] as num?)?.toInt(),
    toGo: (j['toGo'] as num?)?.toInt() ?? 0,
    targetHit: j['targetHit'] == true,
  );
}

/// The Creator Tools screen's data (client design P1, 30 Nov 2026).
class CreatorHq {
  final int weekViews;
  final int weekEntries;
  final int weekNewFollowers;
  final List<HqLiveChallenge> live;
  final int liveCount;
  final int totalChallenges;
  final int targetRewardAura;

  /// Aura each new player earns this creator now (× Founder multiplier; 0 when
  /// off), and the creator's Founder status (backend ADR 158).
  final int auraPerPlayer;
  final bool isFounder;
  final num founderMultiplier;

  const CreatorHq({
    this.weekViews = 0,
    this.weekEntries = 0,
    this.weekNewFollowers = 0,
    this.live = const [],
    this.liveCount = 0,
    this.totalChallenges = 0,
    this.targetRewardAura = 0,
    this.auraPerPlayer = 0,
    this.isFounder = false,
    this.founderMultiplier = 1,
  });

  factory CreatorHq.fromJson(Map<String, dynamic> j) {
    final week = (j['week'] as Map?)?.cast<String, dynamic>() ?? const {};
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    return CreatorHq(
      weekViews: n(week['views']),
      weekEntries: n(week['entries']),
      weekNewFollowers: n(week['newFollowers']),
      live: [
        for (final e in (j['live'] as List? ?? const []))
          if (e is Map) HqLiveChallenge.fromJson(e.cast<String, dynamic>()),
      ],
      liveCount: n(j['liveCount']),
      totalChallenges: n(j['totalChallenges']),
      targetRewardAura: n(j['targetRewardAura']),
      auraPerPlayer: n(j['auraPerPlayer']),
      isFounder: (j['founder'] as Map?)?['isFounder'] == true,
      founderMultiplier: ((j['founder'] as Map?)?['multiplier'] as num?) ?? 1,
    );
  }
}

class CreatorHqService {
  final _client = ApiClient();

  /// `GET /creator/hq`. Throws on failure so the screen can offer a retry.
  Future<CreatorHq> fetch() async {
    final res = await _client.get('/creator/hq', auth: true);
    if (res['status'] != 'success') {
      throw Exception(res['message'] as String? ?? "Couldn't load Creator HQ");
    }
    final hq = (res['data'] as Map?)?['hq'];
    return CreatorHq.fromJson(
      hq is Map ? hq.cast<String, dynamic>() : const {},
    );
  }
}
