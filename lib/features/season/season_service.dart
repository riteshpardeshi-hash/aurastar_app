import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/api_client.dart';
import '../arcade/widgets/game_card.dart';
import 'season_config.dart';

/// The season config (`GET /season`, public) and the player's "Festive effects" switch, for
/// the whole app. Loaded on launch and again when the app comes back to the foreground, at
/// most once a minute (the server caches it for 60 s too). The last config is kept on the
/// phone so a cold start shows the season at once; a failed load keeps what is shown.
class SeasonService {
  SeasonService._();

  static final SeasonService instance = SeasonService._();

  static const _cacheKey = 'season.config.v1';
  static const _switchKey = 'season.festiveEffects';
  static const minRefresh = Duration(seconds: 60);

  /// The season now. [SeasonConfig.off] until it loads.
  final ValueNotifier<SeasonConfig> config = ValueNotifier(SeasonConfig.off);

  /// The Settings switch "Festive effects" (default on). Off hides snow, sleigh, elf and hat.
  final ValueNotifier<bool> festiveEffects = ValueNotifier(true);

  DateTime? _fetchedAt;
  Future<void>? _inFlight;
  bool _initialised = false;

  /// Reads the saved config and switch, then refreshes from the server.
  Future<void> init() async {
    if (!_initialised) {
      _initialised = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        festiveEffects.value = prefs.getBool(_switchKey) ?? true;
        final saved = prefs.getString(_cacheKey);
        if (saved != null) _apply(SeasonConfig.fromJson(jsonDecode(saved) as Map<String, dynamic>));
      } catch (_) {
        // A bad saved copy is ignored; the server's answer replaces it.
      }
    }
    await load();
  }

  /// Fetches the config unless it was fetched in the last [minRefresh] ([force] skips that).
  Future<void> load({bool force = false}) {
    final at = _fetchedAt;
    if (!force && at != null && DateTime.now().difference(at) < minRefresh) return Future.value();
    return _inFlight ??= _fetch().whenComplete(() => _inFlight = null);
  }

  Future<void> _fetch() async {
    try {
      final res = await ApiClient().get('/season');
      if (res['status'] != 'success') return;
      final data = res['data'];
      final json = data is Map<String, dynamic>
          ? (data['season'] is Map<String, dynamic> ? data['season'] as Map<String, dynamic> : data)
          : null;
      if (json == null) return;
      _fetchedAt = DateTime.now();
      _apply(SeasonConfig.fromJson(json));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(config.value.toJson()));
    } catch (_) {
      // Offline or an older server without /season: keep what is shown (off by default).
    }
  }

  void _apply(SeasonConfig c) {
    if (c != config.value) config.value = c;
    final games = c.listedGames;
    if (!setEquals(games, arcadeSeasonGames.value)) arcadeSeasonGames.value = games;
  }

  Future<void> setFestiveEffects(bool on) async {
    festiveEffects.value = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_switchKey, on);
    } catch (_) {}
  }

  /// For tests and previews: show [c] as if the server had sent it.
  @visibleForTesting
  void debugSet(SeasonConfig c, {bool festive = true}) {
    _initialised = true;
    _fetchedAt = DateTime.now();
    festiveEffects.value = festive;
    _apply(c);
  }

  @visibleForTesting
  void debugReset() {
    _initialised = false;
    _fetchedAt = null;
    _inFlight = null;
    festiveEffects.value = true;
    _apply(SeasonConfig.off);
  }

  // ── Elf finds (`POST /season/elf`) ───────────────────────────────────────────

  /// Catching an elf: +5 Aura, at most 3 a day (the server counts, in India time).
  Future<ElfResult> catchElf() async {
    try {
      final res = await ApiClient().send('POST', '/season/elf');
      final d = res.data is Map ? res.data as Map : const {};
      if (res.ok) {
        return ElfResult(
          caught: true,
          held: d['held'] == true,
          aura: (d['aura'] as num?)?.toInt() ?? 5,
          foundToday: (d['foundToday'] as num?)?.toInt() ?? 1,
          max: (d['max'] as num?)?.toInt() ?? 3,
        );
      }
      if (res.statusCode == 429) return const ElfResult(caught: false, maxedOut: true);
      return ElfResult(caught: false, message: res.statusCode == 409 ? 'The elves went home for the season.' : null);
    } catch (_) {
      return const ElfResult(caught: false, message: "Couldn't reach the server. Try again in a sec.");
    }
  }

  // ── 12 Days of Aura (`/season/advent`) ───────────────────────────────────────

  Future<AdventCalendar?> fetchAdvent() async {
    try {
      final res = await ApiClient().send('GET', '/season/advent');
      if (!res.ok || res.data is! Map) return null;
      return AdventCalendar.fromJson(res.data as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<AdventOpenResult> openAdvent(int day) async {
    try {
      final res = await ApiClient().send('POST', '/season/advent/$day/open');
      if (res.ok && res.data is Map) {
        final d = res.data as Map;
        return AdventOpenResult(
          day: day,
          held: d['held'] == true,
          aura: (d['aura'] as num?)?.toInt() ?? 0,
          frame: d['frame'] as String?,
          auraBalance: (d['auraBalance'] as num?)?.toInt(),
        );
      }
      return AdventOpenResult.failed(
        day,
        switch (res.statusCode) {
          // 409 is "already opened", or the season is off (backend ADR 186).
          409 when (res.body['message'] as String? ?? '').toLowerCase().contains('season') =>
            'The 12 Days are over for this season.',
          409 => "You already opened day $day. Fresh gift tomorrow 🎁",
          422 => "Day $day isn't open today.",
          _ => res.body['message'] as String? ?? "Couldn't open the gift. Try again in a sec.",
        },
      );
    } catch (_) {
      return AdventOpenResult.failed(day, "Couldn't reach the server. Try again in a sec.");
    }
  }
}

@immutable
class ElfResult {
  final bool caught;
  final int aura;
  final int foundToday;
  final int max;
  final bool maxedOut;
  final String? message;

  /// The account is on a rewards hold: caught, but no Aura (backend ADR 186).
  final bool held;
  const ElfResult({
    required this.caught,
    this.held = false,
    this.aura = 0,
    this.foundToday = 0,
    this.max = 3,
    this.maxedOut = false,
    this.message,
  });

  /// What the snackbar says.
  String get text {
    if (caught && held) return 'Elf caught 🧝 Aura from extras is on hold for your account.';
    if (caught) {
      return foundToday >= max
          ? '+$aura Aura, elf caught 🧝 That\'s all $max for today'
          : '+$aura Aura, elf caught 🧝 ($foundToday/$max today)';
    }
    if (maxedOut) return "You found all 3 elves today. More tomorrow 👀";
    return message ?? "That elf got away. Try the next one.";
  }
}

enum AdventDayState { opened, missed, today, locked }

@immutable
class AdventDay {
  final int day;
  final String date;
  final int? aura;
  final String? frame;
  final AdventDayState state;
  const AdventDay({required this.day, required this.date, required this.state, this.aura, this.frame});

  factory AdventDay.fromJson(Map<String, dynamic> j) {
    final reward = j['reward'] is Map ? j['reward'] as Map : null;
    return AdventDay(
      day: (j['day'] as num?)?.toInt() ?? 0,
      date: j['date'] as String? ?? '',
      aura: (reward?['aura'] as num?)?.toInt(),
      frame: reward?['frame'] as String?,
      state: switch (j['state']) {
        'opened' => AdventDayState.opened,
        'missed' => AdventDayState.missed,
        'today' => AdventDayState.today,
        _ => AdventDayState.locked,
      },
    );
  }
}

@immutable
class AdventCalendar {
  final String? startsOn;
  final int? today;
  final List<AdventDay> days;
  const AdventCalendar({this.startsOn, this.today, this.days = const []});

  factory AdventCalendar.fromJson(Map<String, dynamic> j) => AdventCalendar(
    startsOn: j['startsOn'] as String?,
    today: (j['today'] as num?)?.toInt(),
    days: [for (final d in (j['days'] as List?) ?? const []) if (d is Map<String, dynamic>) AdventDay.fromJson(d)],
  );

  /// Today's box, while it is still closed.
  AdventDay? get todayClosed => days.where((d) => d.state == AdventDayState.today).firstOrNull;

  int get openedCount => days.where((d) => d.state == AdventDayState.opened).length;

  AdventCalendar withOpened(int day) => AdventCalendar(
    startsOn: startsOn,
    today: today,
    days: [
      for (final d in days)
        d.day == day ? AdventDay(day: d.day, date: d.date, aura: d.aura, frame: d.frame, state: AdventDayState.opened) : d,
    ],
  );
}

@immutable
class AdventOpenResult {
  final int day;
  final int aura;
  final String? frame;
  final int? auraBalance;
  final String? error;

  /// The account is on a rewards hold: the day is opened but gives nothing (backend ADR 186).
  final bool held;
  const AdventOpenResult({required this.day, this.aura = 0, this.frame, this.auraBalance, this.error, this.held = false});
  const AdventOpenResult.failed(this.day, String this.error) : aura = 0, frame = null, auraBalance = null, held = false;

  bool get ok => error == null;
}
