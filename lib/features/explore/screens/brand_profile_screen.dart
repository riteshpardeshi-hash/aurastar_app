import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/widgets/photo_viewer.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/services/ai_ads_service.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/brands_service.dart';
import '../../../core/services/challenges_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/follow_button.dart';
import '../../../shared/widgets/account_unavailable.dart';
import '../../../shared/widgets/safety_sheets.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/screen_cache.dart';
import '../../../shared/widgets/video_thumbnail_widget.dart';
import '../../../core/services/auth_api_service.dart';
import '../../ai_ads/screens/ai_campaign_screen.dart';
import '../../ai_ads/widgets/ai_campaign_bits.dart';
import '../../arcade/pop/arcade_clock.dart';
import '../../arcade/pop/pop_widgets.dart';
import '../../arcade/screens/arcade_screen.dart';
import '../../arcade/services/arcade_progress_service.dart';
import '../../arcade/widgets/game_card.dart';
import '../../challenges/screens/challenge_detail.dart';
import '../../../core/utils/share_origin.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../brand_page_lists.dart';

/// A brand's page (ADR 046, "Aura glow"): the brand on top, then sticky tabs for its
/// Challenges, AI contests and arcade Games, each with search and sort. Games use the Arcade's
/// tiles and open the game's play sheet in the arcade.
/// The link a shared brand page carries (an App Link / Universal Link on the app's site).
String brandShareUrl(String brandId) => 'https://aura-app-efae1.web.app/brand/$brandId';

class BrandProfileScreen extends StatefulWidget {
  final String brandId;

  /// Where the user came from (explore_brands, search, arcade_game, ...), analytics only.
  final String source;

  const BrandProfileScreen({super.key, required this.brandId, this.source = 'unknown'});

  @override
  State<BrandProfileScreen> createState() => _BrandProfileScreenState();
}

class _BrandProfileScreenState extends State<BrandProfileScreen> {
  static const _bg = Color(0xFF080810);
  static const _panel = Color(0xFF12102A);
  static const _line = Color(0xFF2D1B69);
  static const _violet = Color(0xFF9B30FF);
  static const _pink = Color(0xFFC13BFF);
  static const _accent = Color(0xFF7B2CBF);
  static const _lilac = Color(0xFFD4A8FF);
  static const _glow = LinearGradient(colors: [_accent, _pink]);

  final _service = BrandsService();
  final _search = TextEditingController();

  Map<String, dynamic>? _brand;
  List<Map<String, dynamic>> _challenges = [];
  List<AiCampaignSummary> _ai = [];
  List<BrandGame> _games = [];
  int _followerCount = 0;
  bool _loading = true;
  BrandTab _tab = BrandTab.challenges;
  final Map<BrandTab, String> _sort = {for (final t in BrandTab.values) t: brandSorts[t]!.first.key};

  /// Joining an AI contest is for creators (backend requireRole("creator")); players see the
  /// contests and are told so.
  bool _isCreator = false;

  /// Own brand page: no report / block menu.
  bool _isMe = true;

  Future<void> _loadMe() async {
    final me = await ApiClient().userId;
    if (mounted) setState(() => _isMe = me == widget.brandId);
  }

  @override
  void initState() {
    super.initState();
    AnalyticsService().logBrandPageView(widget.brandId, widget.source);
    _search.addListener(() => setState(() {}));
    _load();
    _loadRole();
    _loadMe();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadRole() async {
    final profile = await AuthApiService().getProfile();
    if (!mounted) return;
    setState(() => _isCreator = profile?['role'] == 'creator');
  }

  Future<List<AiCampaignSummary>> _loadAi() async {
    try {
      return await AiAdsService().listCampaigns(brandId: widget.brandId);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _load() async {
    final results = await Future.wait([
      _service.fetchBrand(widget.brandId),
      _service.fetchBrandChallenges(widget.brandId, limit: 30),
      _service.fetchBrandFollowerCount(widget.brandId),
      _loadAi(),
      _service.fetchBrandGames(widget.brandId),
      ArcadeProgressService.load(),
    ]);
    if (!mounted) return;
    setState(() {
      final raw = results[0] as Map<String, dynamic>?;
      _brand = raw != null ? normaliseBrand(raw) : null;
      _challenges = (results[1] as List<Map<String, dynamic>>).map(normaliseChallenge).toList();
      _followerCount = results[2] as int;
      _ai = results[3] as List<AiCampaignSummary>;
      final byId = {for (final g in kArcadeGames) g.id: g};
      // The same best the arcade shows: the higher of the server's and the phone's (a run
      // played offline waits on the phone until it can be sent).
      final local = (results[5] as ArcadeProgress).bestScores;
      _games = [
        for (final g in results[4] as List<({String gameId, int bestScore, GameCardData? card})>)
          if (byId[g.gameId] ?? g.card case final game?)
            (game: game, bestScore: math.max(g.bestScore, local[g.gameId] ?? 0)),
      ];
      // Open on the first tab that has something in it.
      _tab = _challenges.isNotEmpty
          ? BrandTab.challenges
          : _ai.isNotEmpty
          ? BrandTab.ai
          : _games.isNotEmpty
          ? BrandTab.games
          : BrandTab.challenges;
      _loading = false;
    });
  }

  int _count(BrandTab t) => switch (t) {
    BrandTab.challenges => _challenges.length,
    BrandTab.ai => _ai.length,
    BrandTab.games => _games.length,
  };

  void _share(Map<String, dynamic> brand) {
    final displayName = brand['displayName'] as String;
    final bio = (brand['bio'] as String).trim();
    final website = (brand['website'] as String).trim();

    final msg = StringBuffer('Check out $displayName on Aura Arena 🌟');
    if (bio.isNotEmpty) msg.write('\n\n$bio');

    final stats = <String>[
      if (_followerCount > 0) '${_formatCount(_followerCount)} followers',
      if (_challenges.isNotEmpty) '${_challenges.length} ${_challenges.length == 1 ? 'challenge' : 'challenges'} to take on',
      if (_ai.isNotEmpty) '${_ai.length} AI ${_ai.length == 1 ? 'contest' : 'contests'}',
      if (_games.isNotEmpty) '${_games.length} ${_games.length == 1 ? 'game' : 'games'} to play',
    ];
    if (stats.isNotEmpty) msg.write('\n\n${stats.join(' · ')}');
    if (website.isNotEmpty) msg.write('\n\n👉 $website');
    // A tappable link to this page: opens the app where it's installed, the store page
    // otherwise (Suhani, 14 Dec 2026: the share was text only).
    msg.write('\n\n${brandShareUrl(widget.brandId)}');

    Share.share(msg.toString(), sharePositionOrigin: shareOrigin(context));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: _loading
          ? const SafeArea(child: Center(child: CircularProgressIndicator(color: _accent)))
          : _brand == null
          ? SafeArea(
              child: AccountUnavailable(
                backButton: _circleIconButton(Icons.arrow_back_ios_new_rounded, () => Navigator.pop(context)),
              ),
            )
          : SafeArea(bottom: false, child: ArcadeClock(child: _buildBody(context, _brand!))),
    );
  }

  Widget _buildBody(BuildContext context, Map<String, dynamic> brand) {
    const top = 0.0;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _header(brand, top)),
        SliverPersistentHeader(
          pinned: true,
          // The tabs' height follows how much the phone enlarges their 12 px labels (Android 14
          // scales small text more than big), so bigger text isn't cut off.
          delegate: _TabsDelegate(
            height: 58 + 18 * MediaQuery.textScalerOf(context).scale(12) / 12,
            child: _tabs(),
            topInset: 0,
          ),
        ),
        SliverToBoxAdapter(child: _searchRow()),
        ..._pane(),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );
  }

  // ─── Header ──────────────────────────────────────────────────────────────

  Widget _header(Map<String, dynamic> brand, double top) {
    final displayName = brand['displayName'] as String;
    final username = brand['username'] as String;
    final bio = brand['bio'] as String;
    final avatar = brand['avatar'] as String;
    final website = brand['website'] as String;
    final isFollowing = brand['isFollowing'] as bool;
    final isVerified = brand['isVerified'] as bool;
    const cover = 132.0;

    return Stack(
      children: [
        // The Aura glow behind the brand: the app logo's violet rising from below.
        // The glow fades into the page at its bottom edge, so it never ends in a line.
        SizedBox(
          height: cover + top + 70,
          width: double.infinity,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, .35),
                radius: .95,
                colors: [Color(0xCC9B30FF), Color(0x805A189A), Color(0x331A0533), Color(0x00080810)],
                stops: [0, .3, .62, 1],
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00080810), Color(0x00080810), _bg],
                  stops: [0, .55, 1],
                ),
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12, top + 6, 12, 0),
              child: Row(
                children: [
                  _circleIconButton(Icons.arrow_back_ios_new_rounded, () => Navigator.pop(context)),
                  const Spacer(),
                  _circleIconButton(Icons.ios_share_rounded, () => _share(brand)),
                  if (!_isMe) ...[
                    const SizedBox(width: 10),
                    KeyedSubtree(
                      key: const Key('profile-safety-menu'),
                      child: _circleIconButton(
                        Icons.more_horiz_rounded,
                        () => showProfileSafetyMenu(
                          context,
                          userId: widget.brandId,
                          name: displayName,
                          isBrand: true,
                          onBlocked: () {
                            ScreenCache.clear();
                            if (mounted) Navigator.pop(context);
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: cover - 40 - 46),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _logo(displayName, avatar),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  displayName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'ClashDisplay',
                                    wordSpacing: 4.5,
                                  ),
                                ),
                              ),
                              if (isVerified) ...[
                                const SizedBox(width: 5),
                                const Icon(Icons.verified_rounded, color: _violet, size: 18),
                              ],
                            ],
                          ),
                          Text(
                            [
                              '${_formatCount(_followerCount)} ${_followerCount == 1 ? 'follower' : 'followers'}',
                              if (username.isNotEmpty) '@$username',
                            ].join(' · '),
                            key: const Key('brand-followers'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: FollowButton(
                      targetUserId: widget.brandId,
                      initialIsFollowing: isFollowing,
                      followFn: _service.followBrand,
                      unfollowFn: _service.unfollowBrand,
                      // Server confirmed the toggle — keep the follower count in step.
                      onChanged: (now) =>
                          setState(() => _followerCount = math.max(0, _followerCount + (now ? 1 : -1))),
                    ),
                  ),
                ],
              ),
            ),
            if (bio.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  bio,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
                ),
              ),
            if (website.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Row(
                  children: [
                    const Icon(Icons.link_rounded, color: _lilac, size: 14),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        website,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _lilac, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ],
    );
  }

  // Tapping the logo opens it full screen (client, 18 Dec 2026).
  Widget _logo(String name, String avatar) => PhotoViewerTap(
    url: avatar,
    heroTag: 'brand-logo-$avatar',
    semanticLabel: 'Open $name\'s logo',
    child: Container(
    width: 74,
    height: 74,
    decoration: BoxDecoration(
      color: _bg,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _violet, width: 3),
      boxShadow: [BoxShadow(color: _violet.withValues(alpha: .5), blurRadius: 26)],
    ),
    clipBehavior: Clip.antiAlias,
    child: avatar.isNotEmpty
        ? Image(image: appImageProvider(avatar, maxWidth: 256), fit: BoxFit.cover)
        : Center(
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(color: _lilac, fontWeight: FontWeight.bold, fontSize: 26, fontFamily: 'ClashDisplay', wordSpacing: 5.5),
            ),
          ),
    ),
  );

  Widget _circleIconButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.4),
          border: Border.all(color: _lilac.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

  // ─── Sticky tabs ─────────────────────────────────────────────────────────

  Widget _tabs() {
    Widget tab(BrandTab t, IconData icon, String label) {
      final on = _tab == t;
      return Expanded(
        child: GestureDetector(
          key: Key('brand-tab-${t.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() {
            _tab = t;
            _search.clear();
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              gradient: on ? _glow : null,
              color: on ? null : _panel,
              borderRadius: BorderRadius.circular(18),
              boxShadow: on ? [BoxShadow(color: _violet.withValues(alpha: .35), blurRadius: 18, offset: const Offset(0, 6))] : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: on ? 1.15 : 1,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: Icon(icon, size: 20, color: on ? Colors.white : AppColors.textMuted),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: on ? Colors.white : AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: on ? Colors.white.withValues(alpha: .25) : _line,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_count(t)}',
                        key: Key('brand-tab-${t.name}-count'),
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      color: _bg.withValues(alpha: .96),
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
      child: Row(
        children: [
          tab(BrandTab.challenges, Icons.emoji_events_rounded, 'Challenges'),
          tab(BrandTab.ai, Icons.auto_awesome_rounded, 'AI'),
          tab(BrandTab.games, Icons.sports_esports_rounded, 'Games'),
        ],
      ),
    );
  }

  // ─── Search + sort ───────────────────────────────────────────────────────

  Widget _searchRow() {
    if (_count(_tab) == 0) return const SizedBox(height: 4);
    final sorts = brandSorts[_tab]!;
    final current = sorts.firstWhere((s) => s.key == _sort[_tab], orElse: () => sorts.first);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(14)),
              child: TextField(
                key: const Key('brand-search'),
                controller: _search,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                cursorColor: _violet,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textFaint, size: 19),
                  hintText: switch (_tab) {
                    BrandTab.challenges => 'Search challenges',
                    BrandTab.ai => 'Search AI contests',
                    BrandTab.games => 'Search games',
                  },
                  hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 13.5),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : GestureDetector(
                          key: const Key('brand-search-clear'),
                          onTap: _search.clear,
                          child: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 18),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            key: const Key('brand-sort'),
            initialValue: current.key,
            color: _panel,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (k) => setState(() => _sort[_tab] = k),
            itemBuilder: (_) => [
              for (final s in sorts)
                PopupMenuItem(
                  key: Key('brand-sort-${s.key}'),
                  value: s.key,
                  child: Text(
                    s.label,
                    style: TextStyle(color: s.key == current.key ? _lilac : Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _line),
              ),
              child: Row(
                children: [
                  const Icon(Icons.swap_vert_rounded, color: _lilac, size: 17),
                  const SizedBox(width: 4),
                  Text(current.label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Panes ───────────────────────────────────────────────────────────────

  List<Widget> _pane() {
    final q = _search.text.trim();
    final sort = _sort[_tab]!;
    switch (_tab) {
      case BrandTab.challenges:
        final list = brandChallenges(_challenges, q, sort);
        if (list.isEmpty) return [_empty(Icons.flag_outlined, q, 'No challenges here yet 👀')];
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.78,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => _ChallengeCard(challenge: list[i]),
                childCount: list.length,
              ),
            ),
          ),
        ];
      case BrandTab.ai:
        final list = brandAiContests(_ai, q, sort);
        if (list.isEmpty) return [_empty(Icons.auto_awesome_outlined, q, 'No AI contests running rn')];
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _aiCard(list[i]),
            ),
          ),
        ];
      case BrandTab.games:
        final list = brandGames(_games, q, sort);
        if (list.isEmpty) return [_empty(Icons.sports_esports_outlined, q, 'No games from them yet')];
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                childAspectRatio: 0.8,
              ),
              delegate: SliverChildBuilderDelegate((_, i) => _gameTile(list[i]), childCount: list.length),
            ),
          ),
        ];
    }
  }

  Widget _empty(IconData icon, String q, String none) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, color: Colors.white24, size: 40),
          const SizedBox(height: 10),
          Text(
            q.isEmpty ? none : 'Nothing matches "$q"',
            key: const Key('brand-empty'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textFaint, fontSize: 13),
          ),
        ],
      ),
    ),
  );

  Widget _aiCard(AiCampaignSummary c) {
    final status = c.myStatus;
    return GestureDetector(
      key: Key('brand-ai-${c.id}'),
      onTap: () => _openAi(c),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E1A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _line.withValues(alpha: .6)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(width: 70, height: 88, child: AiCoverBackground(url: c.coverImage, bottomShade: 0.2)),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AiTimeChip(deadline: c.deadline),
                  const SizedBox(height: 6),
                  Text(
                    c.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.25),
                  ),
                  const SizedBox(height: 3),
                  Text('AI video · ${c.format.label}', style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      !_isCreator
                          ? 'Creators only ✦'
                          : switch (status) {
                              'ACTIVE' => 'Create ›',
                              'REQUESTED' => 'Pending',
                              'INVITED' => 'See invite ›',
                              null => 'Join ›',
                              _ => 'View ›',
                            },
                      style: TextStyle(
                        color: _isCreator ? _lilac : AppColors.textFaint,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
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

  Future<void> _openAi(AiCampaignSummary c) async {
    if (!_isCreator) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('brand-ai-creators-only'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: const Text('AI contests are for creators. Become a creator to join this one ✦'),
        ),
      );
      return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AiCampaignScreen(campaignId: c.id)));
    if (!mounted) return;
    final fresh = await _loadAi();
    if (mounted) setState(() => _ai = fresh);
  }

  Widget _gameTile(BrandGame g) {
    final time = ArcadeClock.of(context);
    return GestureDetector(
      key: Key('brand-game-${g.game.id}'),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => ArcadeScreen(initialGameId: g.game.id)),
        );
        // A new best while away: show it here too.
        final fresh = await _service.fetchBrandGames(widget.brandId);
        final local = (await ArcadeProgressService.load()).bestScores;
        if (!mounted) return;
        final best = {
          for (final f in fresh) f.gameId: f.bestScore,
          for (final e in local.entries) e.key: math.max(e.value, fresh.where((f) => f.gameId == e.key).firstOrNull?.bestScore ?? 0),
        };
        setState(() => _games = [for (final x in _games) (game: x.game, bestScore: best[x.game.id] ?? x.bestScore)]);
      },
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1D1240), Color(0xFF100A20)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _line),
          boxShadow: const [BoxShadow(color: Color(0xFF05030C), offset: Offset(0, 5))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: _violet.withValues(alpha: .35), blurRadius: 22)],
                ),
                child: PopGameArt(game: g.game, color: _accent, time: time, radius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              g.game.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay', wordSpacing: 3),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(color: _accent.withValues(alpha: .2), borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    g.bestScore > 0 ? 'Best ${g.bestScore}' : 'New ✦',
                    key: Key('brand-game-${g.game.id}-best'),
                    style: const TextStyle(color: _lilac, fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: _glow),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 19),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '$n';
  }
}

/// Keeps the tabs pinned at the top while the page scrolls under them.
class _TabsDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final double topInset;
  final Widget child;
  _TabsDelegate({required this.height, required this.child, required this.topInset});

  @override
  double get minExtent => height + topInset;
  @override
  double get maxExtent => height + topInset;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Padding(padding: EdgeInsets.only(top: topInset), child: SizedBox(height: height, child: child));

  @override
  bool shouldRebuild(_TabsDelegate old) => true;
}

class _ChallengeCard extends StatelessWidget {
  final Map<String, dynamic> challenge;

  static const _accent = Color(0xFF7B2CBF);

  const _ChallengeCard({required this.challenge});

  @override
  Widget build(BuildContext context) {
    final id = challenge['id'] as String;
    final title = challenge['title'] as String;
    final videoUrl = challenge['videoUrl'] as String;
    final thumbnailUrl = challenge['thumbnailUrl'] as String?;
    final instructions = challenge['instructions'] as String;
    final stars = challenge['starsCount'] as int;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChallengeDetail(
            source: 'brand_page',
            title: title,
            instructions: instructions,
            videoUrl: videoUrl,
            challengeId: id,
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoThumbnailWidget(videoUrl: videoUrl, thumbnailUrl: thumbnailUrl, fit: BoxFit.cover),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.5, 1.0],
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.diamond, color: Colors.white, size: 10),
                    const SizedBox(width: 3),
                    Text(
                      '$stars',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
