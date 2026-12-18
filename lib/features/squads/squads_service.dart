import 'package:flutter/foundation.dart';

import '../../core/services/api_client.dart';

/// Squads (Christmas edition, ADR 049; contract: design/christmas/api-contract.md §7): a private
/// room of 2–8 friends with its own leaderboard, timed matches and prizes.
class SquadLimits {
  SquadLimits._();
  static const maxMembers = 8;
  static const maxSquads = 3;
  static const minName = 2;
  static const maxName = 30;

  /// `AAA-AAAA`: uppercase letters and digits without 0, O, 1 or I.
  static final codePattern = RegExp(r'^[A-HJ-NP-Z2-9]{3}-[A-HJ-NP-Z2-9]{4}$');

  /// What the player typed, as a code: uppercased, spaces dropped, the dash added when they
  /// typed seven characters without it.
  static String normaliseCode(String raw) {
    final s = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (s.length == 7) return '${s.substring(0, 3)}-${s.substring(3)}';
    return raw.toUpperCase().trim();
  }

  /// Null when [name] is fine, else why not (plain words).
  static String? nameError(String name) {
    final n = name.trim();
    if (n.length < minName) return 'Give it at least $minName characters.';
    if (n.length > maxName) return 'Keep it under ${maxName + 1} characters.';
    return null;
  }

  /// The squad link for [code] (the same site as /ref).
  static String inviteUrl(String code) => 'https://aura-app-efae1.web.app/s/$code';
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int _int(Object? v, [int fallback = 0]) => (v as num?)?.toInt() ?? fallback;

@immutable
class SquadSeasonInfo {
  final String key;
  final String name;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final List<SquadPrize> prizes;
  final int minActiveMembers;
  const SquadSeasonInfo({
    this.key = '',
    this.name = '',
    this.startsAt,
    this.endsAt,
    this.prizes = const [],
    this.minActiveMembers = 3,
  });

  factory SquadSeasonInfo.fromJson(Object? j) {
    if (j is! Map) return const SquadSeasonInfo();
    return SquadSeasonInfo(
      key: j['key'] as String? ?? '',
      name: j['name'] as String? ?? '',
      startsAt: _date(j['startsAt']),
      endsAt: _date(j['endsAt']),
      prizes: [for (final p in (j['prizes'] as List?) ?? const []) if (p is Map) SquadPrize.fromJson(p)],
      minActiveMembers: _int(j['minActiveMembers'], 3),
    );
  }
}

@immutable
class SquadPrize {
  final int rank;
  final int aura;
  final String? frame;
  const SquadPrize({required this.rank, required this.aura, this.frame});
  factory SquadPrize.fromJson(Map j) => SquadPrize(rank: _int(j['rank']), aura: _int(j['aura']), frame: j['frame'] as String?);
}

@immutable
class SquadSummary {
  final String id;
  final String name;
  final String code;
  final int members;
  final int? myRank;
  final SquadSeasonInfo season;
  const SquadSummary({
    required this.id,
    required this.name,
    required this.code,
    this.members = 1,
    this.myRank,
    this.season = const SquadSeasonInfo(),
  });

  factory SquadSummary.fromJson(Map<String, dynamic> j) => SquadSummary(
    id: (j['id'] ?? j['_id'] ?? '') as String,
    name: j['name'] as String? ?? '',
    code: j['code'] as String? ?? '',
    members: _int(j['members'], 1),
    myRank: (j['myRank'] as num?)?.toInt(),
    season: SquadSeasonInfo.fromJson(j['season']),
  );
}

@immutable
class SquadMember {
  final String userId;
  final String displayName;
  final String profileName;
  final String avatar;
  final String? frame;
  final DateTime? joinedAt;
  const SquadMember({
    required this.userId,
    required this.displayName,
    this.profileName = '',
    this.avatar = '',
    this.frame,
    this.joinedAt,
  });

  factory SquadMember.fromJson(Map j) => SquadMember(
    userId: (j['userId'] ?? j['_id'] ?? '') as String,
    displayName: (j['displayName'] as String?)?.trim().isNotEmpty == true
        ? j['displayName'] as String
        : (j['profileName'] as String? ?? 'Player'),
    profileName: j['profileName'] as String? ?? '',
    avatar: j['avatar'] as String? ?? '',
    frame: j['frame'] as String?,
    joinedAt: _date(j['joinedAt']),
  );
}

@immutable
class Squad {
  final String id;
  final String name;
  final String code;
  final String ownerId;
  final bool isOwner;
  final List<SquadMember> members;
  final int maxMembers;
  final SquadSeasonInfo season;
  final String inviteUrl;
  const Squad({
    required this.id,
    required this.name,
    required this.code,
    this.ownerId = '',
    this.isOwner = false,
    this.members = const [],
    this.maxMembers = SquadLimits.maxMembers,
    this.season = const SquadSeasonInfo(),
    this.inviteUrl = '',
  });

  factory Squad.fromJson(Map<String, dynamic> j) {
    final code = j['code'] as String? ?? '';
    return Squad(
      id: (j['id'] ?? j['_id'] ?? '') as String,
      name: j['name'] as String? ?? '',
      code: code,
      ownerId: j['ownerId'] as String? ?? '',
      isOwner: j['isOwner'] == true,
      members: [for (final m in (j['members'] as List?) ?? const []) if (m is Map) SquadMember.fromJson(m)],
      maxMembers: _int(j['maxMembers'], SquadLimits.maxMembers),
      season: SquadSeasonInfo.fromJson(j['season']),
      inviteUrl: (j['inviteUrl'] as String?)?.isNotEmpty == true ? j['inviteUrl'] as String : SquadLimits.inviteUrl(code),
    );
  }

  bool get full => members.length >= maxMembers;
}

@immutable
class SquadRow {
  final int rank;
  final String userId;
  final String displayName;
  final String profileName;
  final String avatar;
  final String? frame;
  final int score;
  const SquadRow({
    required this.rank,
    required this.userId,
    required this.displayName,
    this.profileName = '',
    this.avatar = '',
    this.frame,
    this.score = 0,
  });

  factory SquadRow.fromJson(Map j) => SquadRow(
    rank: _int(j['rank']),
    userId: (j['userId'] ?? '') as String,
    displayName: (j['displayName'] as String?)?.trim().isNotEmpty == true
        ? j['displayName'] as String
        : (j['profileName'] as String? ?? 'Player'),
    profileName: j['profileName'] as String? ?? '',
    avatar: j['avatar'] as String? ?? '',
    frame: j['frame'] as String?,
    score: _int(j['score']),
  );
}

@immutable
class SquadBoard {
  final List<SquadRow> rows;
  final SquadRow? me;
  final SquadSeasonInfo season;
  const SquadBoard({this.rows = const [], this.me, this.season = const SquadSeasonInfo()});

  factory SquadBoard.fromJson(Map<String, dynamic> j) => SquadBoard(
    rows: [for (final r in (j['rows'] as List?) ?? const []) if (r is Map) SquadRow.fromJson(r)],
    me: j['me'] is Map ? SquadRow.fromJson(j['me'] as Map) : null,
    season: SquadSeasonInfo.fromJson(j['season']),
  );
}

@immutable
class SquadMatch {
  final String id;
  final String gameId;
  final String startedByName;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String status;
  final int played;
  final int members;
  final int? myScore;
  final String? winnerName;
  final List<({String userId, String displayName, int score})> runs;
  const SquadMatch({
    required this.id,
    required this.gameId,
    this.startedByName = '',
    this.startsAt,
    this.endsAt,
    this.status = 'live',
    this.played = 0,
    this.members = 0,
    this.myScore,
    this.winnerName,
    this.runs = const [],
  });

  factory SquadMatch.fromJson(Map<String, dynamic> j) {
    final by = j['startedBy'] is Map ? j['startedBy'] as Map : const {};
    final my = j['myRun'] is Map ? j['myRun'] as Map : null;
    final winner = j['winner'] is Map ? j['winner'] as Map : null;
    return SquadMatch(
      id: (j['id'] ?? j['_id'] ?? '') as String,
      gameId: j['gameId'] as String? ?? '',
      startedByName: by['displayName'] as String? ?? '',
      startsAt: _date(j['startsAt']),
      endsAt: _date(j['endsAt']),
      status: j['status'] as String? ?? 'live',
      played: _int(j['played']),
      members: _int(j['members']),
      myScore: my == null ? null : _int(my['score']),
      winnerName: winner?['displayName'] as String?,
      runs: [
        for (final r in (j['runs'] as List?) ?? const [])
          if (r is Map) (userId: r['userId'] as String? ?? '', displayName: r['displayName'] as String? ?? 'Player', score: _int(r['score'])),
      ],
    );
  }

  bool get live => status == 'live';
}

@immutable
class SquadFeedEvent {
  final String type;
  final String userName;
  final String text;
  final DateTime? at;
  const SquadFeedEvent({required this.type, this.userName = '', this.text = '', this.at});
  factory SquadFeedEvent.fromJson(Map j) =>
      SquadFeedEvent(type: j['type'] as String? ?? '', userName: j['userName'] as String? ?? '', text: j['text'] as String? ?? '', at: _date(j['at']));
}

@immutable
class SquadPreview {
  final String name;
  final int members;
  final int maxMembers;
  final String ownerName;
  const SquadPreview({required this.name, this.members = 0, this.maxMembers = SquadLimits.maxMembers, this.ownerName = ''});
}

@immutable
class PublicSquadRow {
  final int rank;
  final String squadId;
  final String name;
  final int members;
  final int score;
  const PublicSquadRow({required this.rank, required this.squadId, required this.name, this.members = 0, this.score = 0});
  factory PublicSquadRow.fromJson(Map j) => PublicSquadRow(
    rank: _int(j['rank']),
    squadId: (j['squadId'] ?? '') as String,
    name: j['name'] as String? ?? '',
    members: _int(j['members']),
    score: _int(j['score']),
  );
}

@immutable
class PublicSquadBoard {
  final List<PublicSquadRow> rows;
  final int total;
  final PublicSquadRow? me;
  const PublicSquadBoard({this.rows = const [], this.total = 0, this.me});
}

/// A call's outcome: the value, or a plain message for the player.
@immutable
class SquadResult<T> {
  final T? value;
  final String? error;
  final int status;
  const SquadResult.ok(T this.value, {this.status = 200}) : error = null;
  const SquadResult.failed(String this.error, {this.status = 0}) : value = null;
  bool get ok => error == null;
}

const _offline = "Couldn't reach the server. Try again in a sec.";

class SquadsService {
  SquadsService._();
  static final SquadsService instance = SquadsService._();

  /// Bumped whenever the player's squads change (create, join, leave), so Home's squad card
  /// and the Squads tab reload.
  final ValueNotifier<int> changed = ValueNotifier(0);

  ApiClient get _api => ApiClient();

  Future<List<SquadSummary>?> mySquads() async {
    try {
      final res = await _api.send('GET', '/squads');
      if (!res.ok || res.data is! Map) return null;
      return [for (final s in ((res.data as Map)['squads'] as List?) ?? const []) if (s is Map<String, dynamic>) SquadSummary.fromJson(s)];
    } catch (_) {
      return null;
    }
  }

  Future<SquadResult<Squad>> create(String name) => _squadCall('POST', '/squads', {'name': name.trim()}, (status, msg) {
    if (status == 409) return msg ?? "You're in ${SquadLimits.maxSquads} squads already. Leave one to start another.";
    if (status == 422) return msg ?? "That name won't work. Try another.";
    return null;
  });

  Future<SquadResult<Squad>> join(String code) =>
      _squadCall('POST', '/squads/join', {'code': SquadLimits.normaliseCode(code)}, (status, msg) {
        if (status == 404) return 'No squad with that code. Check it and try again.';
        // 409: full, already in it, or at 3 squads; the server's message says which.
        if (status == 409) return msg ?? "Can't join this squad right now.";
        if (status == 422) return 'That code looks off. It goes like ELF-7K2Q.';
        return null;
      });

  Future<SquadResult<Squad>> get(String id) => _squadCall('GET', '/squads/$id', null, (status, _) {
    if (status == 404) return "This squad isn't there anymore, or you're not in it.";
    return null;
  });

  Future<SquadResult<Squad>> rename(String id, String name) =>
      _squadCall('PATCH', '/squads/$id', {'name': name.trim()}, (status, msg) => msg);

  Future<SquadResult<Squad>> _squadCall(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? Function(int status, String? message) errorFor,
  ) async {
    try {
      final res = await _api.send(method, path, body: body);
      if (res.ok && res.data is Map<String, dynamic>) {
        final d = res.data as Map<String, dynamic>;
        final squad = Squad.fromJson(d['squad'] is Map<String, dynamic> ? d['squad'] as Map<String, dynamic> : d);
        if (method != 'GET') changed.value++;
        return SquadResult.ok(squad, status: res.statusCode);
      }
      final msg = res.body['message'] as String?;
      return SquadResult.failed(errorFor(res.statusCode, msg) ?? msg ?? 'Something went wrong. Try again.', status: res.statusCode);
    } catch (_) {
      return const SquadResult.failed(_offline);
    }
  }

  Future<SquadResult<bool>> leave(String id) => _boolCall('POST', '/squads/$id/leave');

  Future<SquadResult<bool>> kick(String id, String userId) => _boolCall('DELETE', '/squads/$id/members/$userId');

  Future<SquadResult<bool>> _boolCall(String method, String path) async {
    try {
      final res = await _api.send(method, path);
      if (res.ok) {
        changed.value++;
        return const SquadResult.ok(true);
      }
      return SquadResult.failed(res.body['message'] as String? ?? 'Something went wrong. Try again.', status: res.statusCode);
    } catch (_) {
      return const SquadResult.failed(_offline);
    }
  }

  /// [window] is `season`, `week` or `today`.
  Future<SquadBoard?> board(String id, {String window = 'season', String search = ''}) async {
    try {
      final q = Uri(queryParameters: {'window': window, if (search.trim().isNotEmpty) 'search': search.trim()}).query;
      final res = await _api.send('GET', '/squads/$id/board?$q');
      if (!res.ok || res.data is! Map<String, dynamic>) return null;
      return SquadBoard.fromJson(res.data as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<SquadMatch?> activeMatch(String id) async {
    try {
      final res = await _api.send('GET', '/squads/$id/matches/active');
      if (!res.ok) return null;
      final d = res.data;
      if (d is! Map<String, dynamic>) return null;
      final m = d['match'] is Map<String, dynamic> ? d['match'] as Map<String, dynamic> : (d.containsKey('gameId') ? d : null);
      return m == null ? null : SquadMatch.fromJson(m);
    } catch (_) {
      return null;
    }
  }

  Future<SquadResult<SquadMatch>> startMatch(String id, String gameId, {int durationMinutes = 120}) async {
    try {
      final res = await _api.send('POST', '/squads/$id/matches', body: {'gameId': gameId, 'durationMinutes': durationMinutes});
      if (res.ok && res.data is Map<String, dynamic>) {
        final d = res.data as Map<String, dynamic>;
        return SquadResult.ok(SquadMatch.fromJson(d['match'] is Map<String, dynamic> ? d['match'] as Map<String, dynamic> : d));
      }
      if (res.statusCode == 409) return const SquadResult.failed('A match is already live. Play your run there first.', status: 409);
      if (res.statusCode == 429) {
        return const SquadResult.failed('Your squad has started 3 matches today. Start the next one tomorrow.', status: 429);
      }
      return SquadResult.failed(res.body['message'] as String? ?? "Couldn't start the match.", status: res.statusCode);
    } catch (_) {
      return const SquadResult.failed(_offline);
    }
  }

  Future<List<SquadFeedEvent>> feed(String id, {int limit = 30}) async {
    try {
      final res = await _api.send('GET', '/squads/$id/feed?limit=$limit');
      if (!res.ok || res.data is! Map) return const [];
      return [for (final e in ((res.data as Map)['events'] as List?) ?? const []) if (e is Map) SquadFeedEvent.fromJson(e)];
    } catch (_) {
      return const [];
    }
  }

  /// The public squad board (ranked by the members' season Aura; search only, no sort).
  Future<PublicSquadBoard?> publicBoard({int page = 1, int limit = 20, String search = ''}) async {
    try {
      final q = Uri(queryParameters: {'page': '$page', 'limit': '$limit', if (search.trim().isNotEmpty) 'search': search.trim()}).query;
      final res = await _api.send('GET', '/squads/leaderboard?$q');
      if (!res.ok || res.data is! Map) return null;
      final d = res.data as Map;
      return PublicSquadBoard(
        rows: [for (final r in (d['responses'] as List?) ?? const []) if (r is Map) PublicSquadRow.fromJson(r)],
        total: _int(d['totalCount']),
        me: d['me'] is Map ? PublicSquadRow.fromJson(d['me'] as Map) : null,
      );
    } catch (_) {
      return null;
    }
  }

  /// The public preview behind an invite (`GET /squads/by-code/:code`, no sign-in needed).
  Future<SquadPreview?> preview(String code) async {
    try {
      final res = await _api.get('/squads/by-code/${Uri.encodeComponent(SquadLimits.normaliseCode(code))}');
      if (res['status'] != 'success' || res['data'] is! Map) return null;
      final d = res['data'] as Map;
      return SquadPreview(
        name: d['name'] as String? ?? '',
        members: _int(d['members']),
        maxMembers: _int(d['maxMembers'], SquadLimits.maxMembers),
        ownerName: d['ownerName'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

/// "2h 14m", "08:42" (under an hour), or "ended", for a match's countdown.
String squadCountdown(DateTime? endsAt, {DateTime? now}) {
  if (endsAt == null) return '';
  final left = endsAt.difference(now ?? DateTime.now());
  if (left.isNegative || left == Duration.zero) return 'ended';
  if (left.inHours >= 1) return '${left.inHours}h ${left.inMinutes % 60}m';
  return '${(left.inMinutes).toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// "6 days left", "1 day left", "ends today", for a season.
String squadSeasonLeft(DateTime? endsAt, {DateTime? now}) {
  if (endsAt == null) return '';
  final left = endsAt.difference(now ?? DateTime.now());
  if (left.isNegative) return 'season over';
  final days = left.inHours ~/ 24;
  if (days == 0) return 'ends today';
  return days == 1 ? '1 day left' : '$days days left';
}

/// The members matching every word of [query] (any order, any case) in their display name
/// or handle; [rows] keep their order.
List<SquadRow> searchSquadRows(List<SquadRow> rows, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return rows;
  return rows.where((r) {
    final text = '${r.displayName} ${r.profileName}'.toLowerCase();
    return words.every(text.contains);
  }).toList();
}
