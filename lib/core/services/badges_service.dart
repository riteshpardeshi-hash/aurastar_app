import 'api_client.dart';

/// One badge on the profile (GET /aura/badges, backend ADR 156).
class ProfileBadge {
  final String type;

  /// "challenges" or "squad".
  final String group;
  final String title;
  final String description;
  final String icon;
  final int auraEarned;
  final int target;
  final int current;
  final bool unlocked;

  const ProfileBadge({
    required this.type,
    required this.group,
    required this.title,
    this.description = '',
    this.icon = '',
    this.auraEarned = 0,
    this.target = 1,
    this.current = 0,
    this.unlocked = false,
  });

  double get progress =>
      target <= 0 ? 0 : (current / target).clamp(0, 1).toDouble();

  /// The emoji the badge shows, from the backend's icon name.
  String get emoji => switch (icon) {
    'trophy' => '🏆',
    'star' => '⭐',
    'medal' => '🥇',
    'crown' => '👑',
    'user-plus' => '🤝',
    'users' => '👥',
    'network' => '🌐',
    _ => '🏅',
  };

  factory ProfileBadge.fromJson(Map<String, dynamic> j) => ProfileBadge(
    type: j['type'] as String? ?? '',
    group: j['group'] as String? ?? 'challenges',
    title: j['title'] as String? ?? '',
    description: j['description'] as String? ?? '',
    icon: j['icon'] as String? ?? '',
    auraEarned: (j['auraEarned'] as num?)?.toInt() ?? 0,
    target: (j['target'] as num?)?.toInt() ?? 1,
    current: (j['current'] as num?)?.toInt() ?? 0,
    unlocked: j['unlocked'] == true,
  );
}

class BadgesService {
  final _client = ApiClient();

  /// Every badge with your progress, or null when the server can't say
  /// (offline, or an older backend) — the profile then hides the section.
  Future<List<ProfileBadge>?> fetchBadges() async {
    try {
      final res = await _client.get('/aura/badges', auth: true);
      if (res['status'] != 'success') return null;
      final data = res['data'] as Map<String, dynamic>? ?? {};
      return (data['badges'] as List? ?? [])
          .whereType<Map>()
          .map((b) => ProfileBadge.fromJson(Map<String, dynamic>.from(b)))
          .toList();
    } catch (_) {
      return null;
    }
  }
}
