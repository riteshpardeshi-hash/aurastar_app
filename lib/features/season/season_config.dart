import 'package:flutter/foundation.dart';

/// The season config from `GET /season` (Christmas edition, 18 Dec 2026; see
/// docs/decisions/049). The admin switches the season on and off and sets its dates, so one
/// build runs before, during and after Christmas. Anything missing or malformed reads as
/// "off": the app never shows festive things because of a bad response.
@immutable
class SeasonConfig {
  final bool active;
  final String key;
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// The festive layer's parts, each switchable by the admin.
  final bool snow;
  final bool sleigh;
  final bool elf;
  final bool hat;

  /// The seasonal Arcade games listed while the season is active.
  final List<String> games;

  /// The 12 Days of Aura: the first day (IST date) and how many days.
  final String? adventStartsOn;
  final int adventDays;

  /// The rating ask: a run or award worth at least [ratingMinAura], from an account at least
  /// [ratingMinAccountAgeDays] old.
  final int ratingMinAura;
  final int ratingMinAccountAgeDays;

  /// Squads are year-round; the admin can still turn them off.
  final bool squadsEnabled;

  const SeasonConfig({
    this.active = false,
    this.key = '',
    this.startsAt,
    this.endsAt,
    this.snow = false,
    this.sleigh = false,
    this.elf = false,
    this.hat = false,
    this.games = const [],
    this.adventStartsOn,
    this.adventDays = 12,
    this.ratingMinAura = 70,
    this.ratingMinAccountAgeDays = 2,
    this.squadsEnabled = true,
  });

  /// No season: nothing festive, Squads on, the default rating rule.
  static const off = SeasonConfig();

  factory SeasonConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return off;
    final festive = json['festive'] is Map ? json['festive'] as Map : const {};
    final advent = json['advent'] is Map ? json['advent'] as Map : const {};
    final rating = json['ratingAsk'] is Map ? json['ratingAsk'] as Map : const {};
    final squads = json['squads'] is Map ? json['squads'] as Map : const {};
    bool flag(Map m, String k) => m[k] == true;
    return SeasonConfig(
      active: json['active'] == true,
      key: json['key'] as String? ?? '',
      startsAt: DateTime.tryParse(json['startsAt'] as String? ?? ''),
      endsAt: DateTime.tryParse(json['endsAt'] as String? ?? ''),
      snow: flag(festive, 'snow'),
      sleigh: flag(festive, 'sleigh'),
      elf: flag(festive, 'elf'),
      hat: flag(festive, 'hat'),
      games: [for (final g in (json['games'] as List?) ?? const []) if (g is String) g],
      adventStartsOn: advent['startsOn'] as String?,
      adventDays: (advent['days'] as num?)?.toInt() ?? 12,
      ratingMinAura: (rating['minAura'] as num?)?.toInt() ?? 70,
      ratingMinAccountAgeDays: (rating['minAccountAgeDays'] as num?)?.toInt() ?? 2,
      squadsEnabled: squads['enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'active': active,
    'key': key,
    'startsAt': startsAt?.toIso8601String(),
    'endsAt': endsAt?.toIso8601String(),
    'festive': {'snow': snow, 'sleigh': sleigh, 'elf': elf, 'hat': hat},
    'games': games,
    'advent': {'startsOn': adventStartsOn, 'days': adventDays},
    'ratingAsk': {'minAura': ratingMinAura, 'minAccountAgeDays': ratingMinAccountAgeDays},
    'squads': {'enabled': squadsEnabled},
  };

  /// The seasonal games the Arcade lists now: the config's games while active, else none.
  Set<String> get listedGames => active ? games.toSet() : const {};

  @override
  bool operator ==(Object other) =>
      other is SeasonConfig && const DeepCollectionEqualityLite().equals(toJson(), other.toJson());

  @override
  int get hashCode => Object.hash(active, key, games.length, squadsEnabled);
}

/// Just enough deep equality for [SeasonConfig.==] (maps of lists of strings), without a
/// package for it.
class DeepCollectionEqualityLite {
  const DeepCollectionEqualityLite();

  bool equals(Object? a, Object? b) {
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final k in a.keys) {
        if (!b.containsKey(k) || !equals(a[k], b[k])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!equals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }
}

/// Which parts of the festive layer show (snow, the sleigh, the elf, the Santa hat on Home's
/// tab). All off when the season is off, when the phone asks for reduced motion, or when the
/// player switched "Festive effects" off in Settings; otherwise each follows the admin's switch.
@immutable
class FestiveFlags {
  final bool snow;
  final bool sleigh;
  final bool elf;
  final bool hat;
  const FestiveFlags({this.snow = false, this.sleigh = false, this.elf = false, this.hat = false});

  static const none = FestiveFlags();

  bool get any => snow || sleigh || elf || hat;

  @override
  bool operator ==(Object other) =>
      other is FestiveFlags && other.snow == snow && other.sleigh == sleigh && other.elf == elf && other.hat == hat;

  @override
  int get hashCode => Object.hash(snow, sleigh, elf, hat);

  @override
  String toString() => 'FestiveFlags(snow: $snow, sleigh: $sleigh, elf: $elf, hat: $hat)';
}

FestiveFlags festiveFlags({required SeasonConfig season, required bool switchOn, required bool reduceMotion}) {
  if (!season.active || !switchOn || reduceMotion) return FestiveFlags.none;
  return FestiveFlags(snow: season.snow, sleigh: season.sleigh, elf: season.elf, hat: season.hat);
}
