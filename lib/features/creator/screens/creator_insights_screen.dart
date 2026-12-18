import 'package:flutter/material.dart';

import '../../../core/services/app_config_service.dart';
import '../../../core/services/creator_account_service.dart';
import '../../../core/services/creator_economy_service.dart';
import '../../../shared/widgets/avatar_widget.dart';
import '../../leaderboard/leaderboard_screen.dart';
import '../../leaderboard/widgets/leaderboard_widgets.dart';
import '../widgets/creator_insights_chart.dart';
import 'creator_challenge_analytics_screen.dart';
import 'founder_creator_screen.dart';
import '../../../shared/widgets/app_network_image.dart';

// Creator Insights, round two (client, 30 Nov 2026): participants first, every
// statistic the old three-tab screen showed still here, and the date as ONE
// filter instead of a row of buttons. Data: GET /creator/insights/players
// (players, entries, Aura from players, daily players, top fans, Top Creators
// rank, Founder) plus the existing /creator/insights (totals, gates),
// /insights/chart (other metrics) and /insights/top-challenges (sorted list).

const _bg = Color(0xFF080810);
const _card = Color(0xFF12101E);
const _muted = Color(0xFF9A94B8);
const _lilac = Color(0xFFD4A8FF);
const _gold = Color(0xFFF5C451);

/// The date filter's choices: (value, label, emoji, subtitle).
const insightsRanges = [
  ('today', 'Today', '☀️', 'Since midnight'),
  ('7d', 'Last 7 days', '⚡', 'This week of farming'),
  ('30d', 'Last 30 days', '📅', 'The last month'),
  ('90d', 'Last 90 days', '🗓️', 'The last three months'),
  ('year', 'This year', '🎆', 'Since 1 January'),
  ('lifetime', 'All time', '👑', 'Since your first drop'),
];

/// Chart metrics: (value, label). "players" is the new ledger series; the
/// rest are the old screen's metrics from /creator/insights/chart.
const insightsChartMetrics = [
  ('players', 'Players'),
  ('attempts', 'Entries'),
  ('views', 'Views'),
  ('likes', 'Likes'),
  ('shares', 'Shares'),
  ('followers', 'Followers'),
  ('auraEarned', 'Aura'),
  ('rewardEarned', 'Reward'),
];

/// The challenge list's sorts — the same eight the old Top Challenges tab had.
const insightsSorts = [
  ('most_participated', 'Most players'),
  ('most_viewed', 'Most viewed'),
  ('most_liked', 'Most liked'),
  ('most_shared', 'Most shared'),
  ('highest_aura', 'Highest Aura'),
  ('highest_reward', 'Highest reward'),
  ('newest', 'Newest'),
  ('oldest', 'Oldest'),
];

class CreatorInsightsScreen extends StatefulWidget {
  const CreatorInsightsScreen({super.key});

  @override
  State<CreatorInsightsScreen> createState() => _CreatorInsightsScreenState();
}

class _CreatorInsightsScreenState extends State<CreatorInsightsScreen> {
  final _economy = CreatorEconomyService();
  final _account = CreatorAccountService();

  String _range = '7d';
  String _metric = 'players';
  String _sort = 'most_participated';
  String _status = 'all';

  PlayerInsights? _players;
  Map<String, dynamic> _summary = const {};
  Map<String, dynamic> _growth = const {};
  List<MapEntry<String, num>> _chart = const [];
  List<Map<String, dynamic>> _challenges = const [];
  bool _loading = true;
  bool _failed = false;
  int _request = 0;

  /// The older endpoints don't take "lifetime": no range = all-time there.
  String? get _legacyRange => _range == 'lifetime' ? null : _range;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await Future.wait([
        _economy.fetchPlayerInsights(_range),
        _account
            .fetchInsights(dateRange: _legacyRange)
            .catchError((_) => <String, dynamic>{}),
        _account.fetchTopChallenges(
          sort: _sort,
          dateRange: _legacyRange,
          limit: 50,
        ),
      ]);
      if (!mounted || request != _request) return;
      final insights = results[1] as Map<String, dynamic>;
      setState(() {
        _players = results[0] as PlayerInsights;
        _summary = _map(insights['summary']);
        _growth = _map(insights['growth']);
        _challenges = List<Map<String, dynamic>>.from(
          (results[2] as Map<String, dynamic>)['items'] as List? ?? const [],
        );
        _loading = false;
      });
      await _loadChart();
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _failed = _players == null;
      });
    }
  }

  Future<void> _loadChart() async {
    if (_metric == 'players') {
      setState(() => _chart = _players?.series ?? const []);
      return;
    }
    final points = await _account.fetchInsightsChart(
      metric: _metric,
      // The chart needs a window; "All time" charts the year.
      dateRange: _legacyRange ?? 'year',
    );
    if (!mounted) return;
    setState(() {
      _chart = [
        for (final p in points)
          MapEntry(
            '${p['date'] ?? p['_id'] ?? ''}',
            (p['value'] as num?) ?? (p['count'] as num?) ?? 0,
          ),
      ];
    });
  }

  Future<void> _loadChallenges() async {
    final res = await _account.fetchTopChallenges(
      sort: _sort,
      dateRange: _legacyRange,
      limit: 50,
    );
    if (!mounted) return;
    setState(
      () =>
          _challenges = List<Map<String, dynamic>>.from(
            res['items'] as List? ?? const [],
          ),
    );
  }

  static Map<String, dynamic> _map(Object? v) =>
      v is Map ? v.cast<String, dynamic>() : const {};
  static int _int(Map<String, dynamic> m, String k) =>
      (m[k] as num?)?.toInt() ?? 0;
  static String _fmt(num n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n % 1 == 0 ? '${n.toInt()}' : n.toStringAsFixed(1);
  }

  String get _rangeLabel => insightsRanges.firstWhere((r) => r.$1 == _range).$2;
  String get _metricLabel =>
      insightsChartMetrics.firstWhere((m) => m.$1 == _metric).$2;
  String get _sortLabel => insightsSorts.firstWhere((s) => s.$1 == _sort).$2;

  Future<void> _pickRange() async {
    final picked = await showLbOptionSheet<String>(
      context,
      title: 'Pick your window 📅',
      options: [
        for (final r in insightsRanges) LbOption(r.$1, r.$3, r.$2, r.$4),
      ],
      current: _range,
    );
    if (picked != null && picked != _range) {
      setState(() => _range = picked);
      _load();
    }
  }

  Future<void> _pickMetric() async {
    final picked = await showLbOptionSheet<String>(
      context,
      title: 'Chart it 📈',
      options: [
        for (final m in insightsChartMetrics) LbOption(m.$1, '✦', m.$2, ''),
      ],
      current: _metric,
    );
    if (picked != null && picked != _metric) {
      setState(() => _metric = picked);
      _loadChart();
    }
  }

  Future<void> _pickSort() async {
    final picked = await showLbOptionSheet<String>(
      context,
      title: 'Sort your challenges',
      options: [for (final s in insightsSorts) LbOption(s.$1, '↕', s.$2, '')],
      current: _sort,
    );
    if (picked != null && picked != _sort) {
      setState(() => _sort = picked);
      _loadChallenges();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(),
            Expanded(
              child: RefreshIndicator(
                color: _lilac,
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: _body(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        const Expanded(
          child: Text(
            'Insights 📈',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              fontFamily: 'ClashDisplay',
              wordSpacing: 5,
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> _body() {
    final filter = Align(
      alignment: Alignment.centerLeft,
      child: _pill(
        key: const Key('insights-range'),
        label: '📅 $_rangeLabel',
        onTap: _pickRange,
      ),
    );
    if (_loading && _players == null) {
      return [
        filter,
        const SizedBox(height: 140),
        const Center(child: CircularProgressIndicator(color: _lilac)),
      ];
    }
    if (_failed) {
      return [
        filter,
        const SizedBox(height: 120),
        const Center(
          child: Text(
            "Couldn't load your insights — check your connection",
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ),
        Center(
          child: TextButton(
            key: const Key('insights-retry'),
            onPressed: _load,
            child: const Text('Try again', style: TextStyle(color: _lilac)),
          ),
        ),
      ];
    }
    final p = _players!;
    return [
      filter,
      const SizedBox(height: 10),
      _hero(p),
      _section('The numbers'),
      _numbers(p),
      ..._standing(p),
      _section(
        'Your challenges',
        trailing: _pill(
          key: const Key('insights-sort'),
          label: 'Sort: $_sortLabel',
          onTap: _pickSort,
          small: true,
        ),
      ),
      ..._challengeList(p),
      _section('Top fans 🔥'),
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Text(
          'Players who took the most of your challenges',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
      ),
      _fans(p),
      _section('Gates & rewards'),
      _gates(),
      const SizedBox(height: 12),
      _howYouEarn(),
    ];
  }

  Widget _pill({
    required Key key,
    required String label,
    required VoidCallback onTap,
    bool small = false,
  }) => GestureDetector(
    key: key,
    onTap: onTap,
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 10 : 13,
        vertical: small ? 5 : 8,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: const Color(0xFF7B2CBF).withValues(alpha: 0.18),
        border: Border.all(color: _lilac.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: small ? 11 : 13,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.expand_more_rounded, color: _lilac, size: 18),
        ],
      ),
    ),
  );

  Widget _section(String title, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'ClashDisplay',
              fontWeight: FontWeight.w600,
              fontSize: 17,
              wordSpacing: 4,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    ),
  );

  Widget _hero(PlayerInsights p) {
    final best = p.bestDay;
    return Container(
      key: const Key('insights-hero'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _lilac.withValues(alpha: 0.35)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A1460), Color(0xFF140D2A), Color(0xFF15265C)],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'PLAYERS',
                style: TextStyle(
                  color: Color(0xFFE6DCFF),
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              _pill(
                key: const Key('insights-metric'),
                label: 'Chart: $_metricLabel',
                onTap: _pickMetric,
                small: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _fmt(p.players),
                key: const Key('insights-players'),
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'ClashDisplay',
                  fontWeight: FontWeight.w600,
                  fontSize: 34,
                  wordSpacing: 7,
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(bottom: 7),
                child: Text(
                  'unique players',
                  style: TextStyle(color: Color(0xFFE6DCFF), fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Nothing to chart: one line, not an empty 150 px chart box (Suhani, 14 Dec 2026:
          // "why is there so much space in the player card").
          if (_chart.every((e) => e.value == 0))
            const Padding(
              key: Key('insights-chart-empty'),
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Nothing to chart yet — drop a challenge ✦',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            )
          else
            SizedBox(
              height: 150,
              child: CreatorInsightsChart(points: _chart, color: _lilac),
            ),
          if (_metric == 'players' && best != null && best.players > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Best day: ${best.date} · ${best.players} new player${best.players == 1 ? '' : 's'} 🔥',
                key: const Key('insights-best-day'),
                style: const TextStyle(color: Color(0xFFE6DCFF), fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _numbers(PlayerInsights p) {
    final s = _summary;
    final tiles = <(String, String, String)>[
      ('players', _fmt(p.players), 'Players'),
      ('entries', _fmt(p.entries), 'Entries'),
      ('per-player', _fmt(p.entriesPerPlayer), 'Entries / player'),
      ('aura', '${_fmt(p.auraFromPlayers)} ✦', 'Aura from players'),
      ('reward', _fmt(_int(s, 'rewardEarned')), 'Reward earned'),
      ('new-followers', '+${_fmt(p.newFollowers)}', 'New followers'),
      ('followers', _fmt(_int(s, 'followers')), 'Total followers'),
      ('views', _fmt(_int(s, 'totalViews')), 'Views'),
      ('likes', _fmt(_int(s, 'totalLikes')), 'Likes'),
      ('shares', _fmt(_int(s, 'shares')), 'Shares'),
      ('challenges', _fmt(_int(s, 'totalChallenges')), 'Challenges'),
      (
        'status',
        '${_int(s, 'activeChallenges')} · ${_int(s, 'completedChallenges')}',
        'Live · Completed',
      ),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.45,
      children: [
        for (final (key, value, label) in tiles)
          Container(
            key: Key('insights-stat-$key'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'ClashDisplay',
                      fontWeight: FontWeight.w600,
                      fontSize: 17,
                      wordSpacing: 4,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  style: const TextStyle(color: _muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// The Founder card and the Top Creators rank card, each only while the
  /// admin has that feature on.
  List<Widget> _standing(PlayerInsights p) {
    final cfg = AppConfigService.instance;
    final f = p.founder;
    final out = <Widget>[const SizedBox(height: 12)];
    if (cfg.founderCreators.value &&
        f.enabled &&
        (f.isFounder || f.joinedInTime)) {
      out.add(
        GestureDetector(
          key: const Key('insights-founder'),
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FounderCreatorScreen()),
              ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _gold.withValues(alpha: 0.55)),
              gradient: LinearGradient(
                colors: [
                  _gold.withValues(alpha: 0.2),
                  const Color(0xFF7B2CBF).withValues(alpha: 0.16),
                  _card,
                ],
              ),
            ),
            child: Row(
              children: [
                const Text('👑', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.isFounder
                            ? 'Founder Creator'
                            : 'Become a Founder Creator',
                        style: const TextStyle(
                          color: _gold,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        f.isFounder
                            ? 'Every Aura you earn as a creator counts ×${_fmt(f.multiplier)} ✦'
                            : '${f.qualifyingChallenges} / ${f.minChallenges} challenges with ${f.minPlayersPerChallenge}+ players — then ×${_fmt(f.multiplier)} Aura',
                        style: const TextStyle(
                          color: Color(0xFFF3E6C4),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: _gold),
              ],
            ),
          ),
        ),
      );
      out.add(const SizedBox(height: 8));
    }
    if (cfg.creatorLeaderboard.value) {
      final rank = p.rank;
      out.add(
        GestureDetector(
          key: const Key('insights-rank'),
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LeaderboardScreen(initialTab: LeaderboardScreen.creatorsTab),
                ),
              ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _lilac.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rank == null
                            ? 'Not on Top Creators yet'
                            : '#$rank on Top Creators',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rank == null
                            ? 'Get players in your challenges to get ranked ✦'
                            : rank == 1
                            ? "You're the GOAT of creators 🐐"
                            : '${p.gapToNext} more player${p.gapToNext == 1 ? '' : 's'} to pass #${rank - 1} — lock in',
                        style: const TextStyle(color: _muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: _muted),
              ],
            ),
          ),
        ),
      );
    }
    return out;
  }

  List<Widget> _challengeList(PlayerInsights p) {
    final playersOf = {for (final c in p.challenges) '${c['challengeId']}': c};
    bool isLive(Map<String, dynamic> c) => c['status'] == 'LIVE';
    final live = _challenges.where(isLive).length;
    final done = _challenges.length - live;
    final shown = switch (_status) {
      'live' => _challenges.where(isLive).toList(),
      'completed' => _challenges.where((c) => !isLive(c)).toList(),
      _ => _challenges,
    };
    Widget chip(String key, String label) {
      final on = _status == key;
      return GestureDetector(
        key: Key('insights-status-$key'),
        onTap: () => setState(() => _status = key),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: on ? const Color(0xFFF4F1FF) : _card,
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? const Color(0xFF120C22) : Colors.white,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    return [
      Row(
        children: [
          chip('all', 'All ${_challenges.length}'),
          chip('live', 'Live $live'),
          chip('completed', 'Completed $done'),
        ],
      ),
      const SizedBox(height: 10),
      if (shown.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Text(
            'No challenges here yet',
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ),
      for (final c in shown)
        _challengeCard(c, playersOf['${c['challengeId']}']),
    ];
  }

  Widget _challengeCard(Map<String, dynamic> c, Map<String, dynamic>? ledger) {
    final id = '${c['challengeId'] ?? c['_id'] ?? ''}';
    // Players from the ledger when the window has them; the older stat otherwise.
    final players =
        (ledger?['players'] as num?)?.toInt() ?? _int(c, 'participants');
    final entries = (ledger?['entries'] as num?)?.toInt();
    final aura = _int(c, 'auraEarned');
    final reward = _int(c, 'rewardEarned');
    final thumb = c['thumbnail'] as String? ?? '';
    return GestureDetector(
      key: Key('insights-challenge-$id'),
      onTap:
          id.isEmpty
              ? null
              : () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => CreatorChallengeAnalyticsScreen(challengeId: id),
                ),
              ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 46,
                height: 58,
                child:
                    thumb.isEmpty
                        ? const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF5B3A8F), Color(0xFF1D1440)],
                            ),
                          ),
                        )
                        : AppNetworkImage(
                          thumb,
                          fit: BoxFit.cover,
                          error: const ColoredBox(color: Color(0xFF1D1440)),
                        ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (c['title'] as String?) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      '$players player${players == 1 ? '' : 's'}',
                      if (entries != null) '$entries entries',
                      '${_fmt(_int(c, 'views'))} views',
                    ].join(' · '),
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                  Text(
                    '❤️ ${_fmt(_int(c, 'likes'))} · ↗ ${_fmt(_int(c, 'shares'))}',
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '+${_fmt(aura)} ✦',
                  style: const TextStyle(
                    color: _gold,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                if (reward > 0)
                  Text(
                    '+${_fmt(reward)} reward',
                    style: const TextStyle(color: _muted, fontSize: 10.5),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _fans(PlayerInsights p) {
    if (p.topFans.isEmpty) {
      return const Text(
        'Your top fans show up here once players take your challenges ✦',
        key: Key('insights-fans-empty'),
        style: TextStyle(color: _muted, fontSize: 12.5),
      );
    }
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: p.topFans.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final f = p.topFans[i];
          final name =
              ((f['displayName'] as String?)?.trim().isNotEmpty ?? false)
                  ? f['displayName'] as String
                  : (f['profileName'] as String? ?? 'Player');
          final taken = _int(f, 'challenges');
          return Container(
            key: Key('insights-fan-$i'),
            width: 86,
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color:
                    i == 0
                        ? _gold.withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              children: [
                AvatarWidget(
                  photoUrl: f['avatar'] as String? ?? '',
                  fallbackText: name.isEmpty ? '?' : name[0].toUpperCase(),
                  radius: 18,
                ),
                const SizedBox(height: 5),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  i == 0 ? '#1 fan · $taken taken' : '$taken taken',
                  maxLines: 1,
                  style: TextStyle(
                    color: i == 0 ? _gold : _muted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _gates() {
    final g = _growth;
    final tiles = [
      (
        'gate-reward',
        _fmt(_int(g, 'totalGateRewardEarned')),
        'Gate reward earned',
      ),
      (
        'gates-completed',
        _fmt(_int(g, 'totalCompletedGates')),
        'Gates completed',
      ),
      (
        'gates-challenges',
        _fmt(_int(g, 'challengesWithGateProgress')),
        'Challenges with gates',
      ),
      ('gates-all-done', _fmt(_int(g, 'completedAllGates')), 'All gates done'),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.4,
      children: [
        for (final (key, value, label) in tiles)
          Container(
            key: Key('insights-stat-$key'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'ClashDisplay',
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    wordSpacing: 3.5,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(color: _muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _howYouEarn() {
    final cfg = AppConfigService.instance;
    final per = cfg.auraPerPlayer;
    final text =
        per > 0
            ? '+$per Aura for every player in each challenge. Same player twice in one challenge = $per. Same player in two of your challenges = ${per * 2}.'
                '${cfg.founderCreators.value ? ' Founder Creators get ×${_fmt(cfg.founderMultiplier)}.' : ''}'
            : 'Creators earn no Aura per player right now.';
    return Container(
      key: const Key('insights-how-you-earn'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'HOW YOU EARN AURA ✦',
            style: TextStyle(color: _muted, fontSize: 10.5, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
