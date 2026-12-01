import 'package:flutter/material.dart';

import '../../../core/services/creator_hq_service.dart';
import '../../../shared/widgets/app_bottom_nav.dart';
import '../open_create_challenge.dart';
import 'creator_challenge_status_screen.dart';
import 'creator_challenges_screen.dart';
import 'creator_insights_screen.dart';
import 'creator_settings_screen.dart';
import '../../../shared/widgets/app_network_image.dart';

// Aura Arena colours (the same as the profile galaxy's).
const _hqPurple = Color(0xFF7B2CBF);
const _hqMagenta = Color(0xFFB62FD6);
const _hqBlue = Color(0xFF2F7BFF);
const _hqLilac = Color(0xFFD4A8FF);

/// Creator HQ — the Creator Tools screen (client's pick P1, 30 Nov 2026):
/// this week's numbers, your live challenges with how close each is to its
/// player target (and the Aura it pays), Challenges / Insights tiles, and a
/// floating + to drop a new challenge. Data: backend `GET /creator/hq`.
class CreatorActivityScreen extends StatefulWidget {
  const CreatorActivityScreen({super.key});

  @override
  State<CreatorActivityScreen> createState() => _CreatorActivityScreenState();
}

class _CreatorActivityScreenState extends State<CreatorActivityScreen> {
  static const _bg = Color(0xFF080810);
  static const _card = Color(0xFF12101E);
  static const _muted = Color(0xFF9A94B8);

  CreatorHq? _hq;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final hq = await CreatorHqService().fetch();
      if (!mounted) return;
      setState(() {
        _hq = hq;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _hq == null;
      });
    }
  }

  void _push(Widget screen) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => screen),
  ).then((_) => _load());

  static String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: _buildContent()),
                // Floating + (client's pick, from option C2): sits above the
                // bottom nav, never over it.
                Positioned(right: 18, bottom: 18, child: _buildFab()),
              ],
            ),
          ),
          const AppBottomNav(),
        ],
      ),
    );
  }

  Widget _buildContent() => SafeArea(
    bottom: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        Expanded(
          child: RefreshIndicator(
            color: _hqLilac,
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
              children: _buildBody(),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildFab() => GestureDetector(
    key: const Key('creator-hq-create'),
    onTap: () => openCreateChallenge(context),
    child: Semantics(
      button: true,
      label: 'Create challenge',
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_hqMagenta, _hqBlue],
          ),
          boxShadow: [
            BoxShadow(
              color: _hqPurple.withValues(alpha: 0.6),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
      ),
    ),
  );

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Expanded(
            child: Text(
              'Creator HQ ✦',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                fontFamily: 'ClashDisplay',
                wordSpacing: 5,
              ),
            ),
          ),
          IconButton(
            key: const Key('creator-hq-settings'),
            tooltip: 'Creator settings',
            onPressed: () => _push(const CreatorSettingsScreen()),
            icon: const Icon(Icons.settings_outlined, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBody() {
    if (_loading && _hq == null) {
      return const [
        SizedBox(height: 160),
        Center(child: CircularProgressIndicator(color: _hqLilac)),
      ];
    }
    if (_failed) {
      return [
        const SizedBox(height: 120),
        const Center(
          child: Text(
            "Couldn't load your HQ — check your connection",
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            key: const Key('creator-hq-retry'),
            onPressed: _load,
            child: const Text('Try again', style: TextStyle(color: _hqLilac)),
          ),
        ),
        const SizedBox(height: 24),
        _buildTools(const CreatorHq()),
      ];
    }
    final hq = _hq!;
    return [
      _buildWeek(hq),
      _section(
        'Your live drops 🔥',
        onAll: () => _push(const CreatorChallengesScreen()),
      ),
      if (hq.auraPerPlayer > 0)
        Padding(
          key: const Key('creator-hq-per-player'),
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: Text(
            '+${hq.auraPerPlayer} Aura for every new player in each challenge ✦',
            style: const TextStyle(color: _hqLilac, fontSize: 12),
          ),
        ),
      if (hq.live.isEmpty)
        _emptyLive()
      else
        for (final c in hq.live) _liveCard(c, hq.targetRewardAura),
      _section('Tools'),
      _buildTools(hq),
    ];
  }

  Widget _buildWeek(CreatorHq hq) {
    Widget stat(String key, String value, String label) => Column(
      key: Key(key),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'ClashDisplay',
            fontWeight: FontWeight.w600,
            fontSize: 22,
            wordSpacing: 5,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Color(0xFFE6DCFF), fontSize: 11),
        ),
      ],
    );
    return Container(
      key: const Key('creator-hq-week'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _hqLilac.withValues(alpha: 0.35)),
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
                'THIS WEEK',
                style: TextStyle(
                  color: Color(0xFFE6DCFF),
                  fontSize: 11,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (hq.isFounder)
                Container(
                  key: const Key('creator-hq-founder'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: const Color(0xFFF5C451),
                  ),
                  child: Text(
                    '👑 FOUNDER ×${hq.founderMultiplier % 1 == 0 ? hq.founderMultiplier.toInt() : hq.founderMultiplier}',
                    style: const TextStyle(
                      color: Color(0xFF1A1200),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              stat('creator-hq-views', _fmt(hq.weekViews), 'views'),
              stat('creator-hq-entries', _fmt(hq.weekEntries), 'entries'),
              stat(
                'creator-hq-followers',
                '+${_fmt(hq.weekNewFollowers)}',
                'followers',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(String title, {VoidCallback? onAll}) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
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
        if (onAll != null)
          GestureDetector(
            key: const Key('creator-hq-all-challenges'),
            onTap: onAll,
            child: const Text(
              'All ›',
              style: TextStyle(color: _hqLilac, fontSize: 13),
            ),
          ),
      ],
    ),
  );

  Widget _emptyLive() => Container(
    key: const Key('creator-hq-empty'),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: const Text(
      'No live drops yet — tap + to drop your first challenge ✦',
      style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
    ),
  );

  Widget _liveCard(HqLiveChallenge c, int rewardAura) {
    // The flat target bonus is off by default since ADR 158 (creators earn per
    // player), so only promise it when the backend says it's paid.
    final of = c.target == null ? '' : ' / ${c.target}';
    final line =
        c.targetHit
            ? '${c.participants}$of · target hit, W 🏆'
            : c.target == null
            ? '${c.participants} player${c.participants == 1 ? '' : 's'}'
            : rewardAura > 0
            ? '${c.participants}$of players · ${c.toGo} more for +$rewardAura Aura'
            : '${c.participants}$of players · ${c.toGo} to go';
    return GestureDetector(
      key: Key('creator-hq-live-${c.challengeId}'),
      onTap:
          () => _push(CreatorChallengeStatusScreen(challengeId: c.challengeId)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 54,
                height: 68,
                child:
                    c.thumbnailUrl.isEmpty
                        ? const _ThumbFallback()
                        : AppNetworkImage(
                          c.thumbnailUrl,
                          fit: BoxFit.cover,
                          error: const _ThumbFallback(),
                        ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    line,
                    style: const TextStyle(color: _muted, fontSize: 11.5),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 6,
                      child: Stack(
                        children: [
                          Container(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          FractionallySizedBox(
                            widthFactor: c.progress,
                            child: Container(
                              decoration: const BoxDecoration(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(999),
                                ),
                                gradient: LinearGradient(
                                  colors: [_hqMagenta, _hqBlue],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTools(CreatorHq hq) {
    Widget tile(
      String key,
      IconData icon,
      String title,
      String sub,
      Widget screen,
    ) => Expanded(
      child: GestureDetector(
        key: Key(key),
        onTap: () => _push(screen),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: _hqLilac.withValues(alpha: 0.16),
                ),
                child: Icon(icon, color: _hqLilac, size: 20),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(color: _muted, fontSize: 11.5)),
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        tile(
          'creator-hq-challenges',
          Icons.movie_creation_outlined,
          'Challenges',
          hq.totalChallenges == 0
              ? 'Drafts, reviews & live'
              : '${hq.totalChallenges} total · ${hq.liveCount} live',
          const CreatorChallengesScreen(),
        ),
        const SizedBox(width: 10),
        tile(
          'creator-hq-insights',
          Icons.insights_rounded,
          'Insights',
          'Views, players & Aura',
          const CreatorInsightsScreen(),
        ),
      ],
    );
  }
}

class _ThumbFallback extends StatelessWidget {
  const _ThumbFallback();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5B3A8F), Color(0xFF1D1440)],
      ),
    ),
    child: Center(
      child: Icon(Icons.play_arrow_rounded, color: Colors.white54, size: 22),
    ),
  );
}
