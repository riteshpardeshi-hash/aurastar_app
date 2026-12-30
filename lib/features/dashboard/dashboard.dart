import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/api_client.dart';
import '../../core/services/auth_api_service.dart';
import '../../core/services/connectivity_probe.dart';
import '../../core/services/challenges_service.dart';
import '../../core/services/home_service.dart';
import '../../core/services/meta_ads_service.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/services/video_prewarm_cache.dart';
import '../../core/models/aura_tier.dart';
import '../../core/utils/streak_date.dart';
import '../../shared/widgets/video_thumbnail_widget.dart';
import '../../shared/widgets/thumbnail_stats_badge.dart';
import '../../shared/widgets/level_up_sheet.dart';
import '../../shared/widgets/wallet_screen.dart';
import '../challenges/screens/all_general_challenges_screen.dart';
import '../challenges/screens/challenge_detail.dart';
import '../challenges/screens/trending_screen.dart';
import '../explore/screens/brands_list_screen.dart';
import '../explore/screens/brand_profile_screen.dart';
import '../../core/services/brands_service.dart';
import '../explore/screens/creator_profile_screen.dart';
import '../explore/screens/creator_videos_screen.dart';
import '../../shared/widgets/notification_bell_button.dart';
import '../admin/screens/admin_screen.dart';
import '../video/screens/preview_screen.dart';
import '../../core/services/upload_queue_service.dart';
import '../../shared/theme/app_text_styles.dart';
import '../../shared/theme/app_colors.dart';
import '../../core/utils/error_message.dart';
import '../../shared/widgets/app_bottom_nav.dart';
import '../../shared/widgets/screen_skeleton.dart';
import '../../core/services/safety_service.dart';
import '../ai_ads/widgets/ai_campaign_spotlight.dart';
import '../arcade/screens/arcade_screen.dart';
import '../arcade/services/arcade_progress_service.dart';
import '../arcade/widgets/game_card.dart';
import 'widgets/home_jump_index.dart';
import 'widgets/founder_spotlight_row.dart';
import 'widgets/ai_vote_row.dart';
import '../offers/screens/offers_screen.dart';
import 'package:aura_app/shared/widgets/see_all_link.dart';
import '../../shared/widgets/app_network_image.dart';
import 'widgets/home_arcade_grid.dart';
import 'widgets/christmas_home.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../season/advent.dart';
import '../season/frames_picker.dart';
import '../squads/squad_link.dart';
import '../squads/squad_sheets.dart';

int profileAutoRetryDelaySeconds(int attemptNumber) {
  return (8 * (1 << (attemptNumber - 1))).clamp(0, 60);
}

class Dashboard extends StatefulWidget {
  final bool embeddedInShell;

  const Dashboard({super.key, this.embeddedInShell = false});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  // Streak feature disabled for now (product decision). Gates the banner's
  // call site and the at-risk alert below; fetchStreak() and the data itself
  // are left running so re-enabling later is just flipping this back.
  static const _streakFeatureEnabled = false;

  String? _lastKnownTier;
  bool _atRiskAlertShown = false;

  // Shared across the Hero/Brand Videos/Trending/Banners sections so they
  // don't each fire their own REST call (and re-fetch on every rebuild).
  // Reassigned by [_refresh] (pull-to-refresh), so not `final`.
  late Future<List<Map<String, dynamic>>> _challengesFuture = _fetchChallenges();

  // Home's "Brand Videos": only challenges brands posted (client, 25 Nov 2026). It used to
  // show the first challenges of the general list, whoever posted them. No brand
  // challenges → no section.
  late Future<List<Map<String, dynamic>>> _brandVideosFuture = _fetchBrandVideos();

  Future<List<Map<String, dynamic>>> _fetchBrandVideos() => ChallengesService()
      .fetchChallenges(sourceType: 'Brand', limit: 30)
      .then((raw) => brandVideosMix(raw.map(normaliseChallenge).where((c) => c['sourceType'] == 'Brand').toList()));

  // Home's "Top Creators": a fixed 5, most followers first (client, 25 Nov 2026; the
  // backend ranks them, ADR 149). Always 5, whatever the screen width.
  static const _topCreatorsCount = 5;

  // Home's "Trending videos": the backend's ranking (most joined, then most starred, then
  // newest) across every joinable challenge. It used to show the 3 newest challenges.
  late Future<List<Map<String, dynamic>>> _trendingFuture = _fetchTrending();

  Future<List<Map<String, dynamic>>> _fetchTrending() =>
      HomeService().fetchTrending(limit: 3).then((raw) => raw.map(normaliseChallenge).toList());

  // Creator-page-tagged pages for the "Creator Videos" shelf.
  late Future<List<Map<String, dynamic>>> _trendingCreatorsFuture =
      HomeService().fetchTrendingCreators(limit: _topCreatorsCount);

  // Home's "Brands": the newest brands, like Top Creators but no ranking or follower counts
  // (client, 14 Dec 2026). The API lists brands newest first.
  static const _homeBrandsCount = 5;
  late Future<List<Map<String, dynamic>>> _homeBrandsFuture =
      BrandsService().fetchBrands(limit: _homeBrandsCount);

  // Bumped by [_refresh]. The Featured carousel is keyed on it, so a pull
  // disposes + recreates it → its initState re-fetches the admin-curated list.
  int _refreshTick = 0;

  static const _challengesPageSize = 20;

  Future<List<Map<String, dynamic>>> _fetchChallenges() => ChallengesService()
      .fetchChallenges(limit: _challengesPageSize)
      .then((raw) {
        _moreHasMore = raw.length == _challengesPageSize;
        return raw.map(normaliseChallenge).toList();
      });

  // "More Challenges" shows every challenge once, then ends (client, 25 Nov
  // 2026). It used to repeat the first 20 up to 9000 tiles. Page 1 is
  // _challengesFuture (shared with the sections above); later pages load here
  // as the user nears the bottom.
  final List<Map<String, dynamic>> _moreExtra = [];
  int _morePage = 1;
  bool _moreHasMore = true;
  bool _moreLoading = false;

  Future<void> _loadMoreChallenges() async {
    if (_moreLoading || !_moreHasMore) return;
    _moreLoading = true;
    try {
      final first = await _challengesFuture;
      final next = _morePage + 1;
      final raw = await ChallengesService()
          .fetchChallenges(page: next, limit: _challengesPageSize);
      if (!mounted) return;
      // A challenge added while scrolling shifts the pages: never show one twice.
      final seen = {for (final c in [...first, ..._moreExtra]) c['id']};
      setState(() {
        _morePage = next;
        _moreExtra.addAll(
            raw.map(normaliseChallenge).where((c) => seen.add(c['id'])));
        _moreHasMore = raw.length == _challengesPageSize;
      });
    } catch (_) {
      // Keep what's shown; the next scroll near the bottom tries again.
    } finally {
      _moreLoading = false;
    }
  }

  bool _onHomeScroll(ScrollNotification n) {
    // Only the page's own vertical scroll (not the horizontal shelves inside it).
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      if (n.metrics.extentAfter < 800) _loadMoreChallenges();
      _scheduleJumpBarUpdate();
    }
    return false;
  }

  // ── Jump buttons (client, 7 Dec 2026, design H2) ──────────────────────────────
  // A grid of shortcuts under the header, one per section; once it scrolls away a slim pill
  // bar pins at the top and highlights the section on screen. A section that ended up empty
  // (it shrinks to nothing) loses its button; "Ai Contests" shows only while contests are
  // live (otherwise that slot shows the Featured carousel).
  final _homeScroll = ScrollController();
  final _gridKey = GlobalKey();
  final _sectionKeys = {for (final s in kHomeSections) s.id: GlobalKey()};
  final _sectionHeights = <String, double>{};
  bool _hasAiContests = false;
  bool _showJumpBar = false;
  String? _activeSection;

  List<HomeSection> get _jumpSections => [
        for (final s in kHomeSections)
          if ((_sectionHeights[s.id] ?? 0) > 1 && (s.id != 'ai' || _hasAiContests)) s,
      ];

  Widget _anchor(String id, Widget child) => KeyedSubtree(
        key: _sectionKeys[id],
        child: MeasureSize(
          onChange: (size) {
            if (!mounted || _sectionHeights[id] == size.height) return;
            setState(() => _sectionHeights[id] = size.height);
          },
          child: child,
        ),
      );

  /// Where [key]'s widget starts in Home's scroll, or null while it isn't laid out.
  double? _scrollOffsetOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box == null || !box.attached) return null;
    final viewport = RenderAbstractViewport.maybeOf(box);
    return viewport?.getOffsetToReveal(box, 0).offset;
  }

  double get _pinnedBarExtent => MediaQuery.paddingOf(context).top + HomeJumpBar.height;

  // Scroll notifications can arrive while Home is still being laid out (the list growing,
  // a pull-to-refresh), when reading section sizes isn't allowed: measure after the frame,
  // once per frame however many notifications came.
  bool _jumpBarUpdateScheduled = false;

  void _scheduleJumpBarUpdate() {
    if (_jumpBarUpdateScheduled) return;
    _jumpBarUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpBarUpdateScheduled = false;
      if (mounted) _updateJumpBar();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _updateJumpBar() {
    if (!_homeScroll.hasClients) return;
    final offset = _homeScroll.offset;
    final gridTop = _scrollOffsetOf(_gridKey);
    final gridBox = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    final show = gridTop != null &&
        gridBox != null &&
        offset > gridTop + gridBox.size.height - MediaQuery.paddingOf(context).top;
    final sections = _jumpSections;
    // The buttons keep their own order, which isn't the order of the sections on the page:
    // the active one is the section starting nearest above the pinned bar.
    String? active, firstId, lastId;
    var best = double.negativeInfinity, first = double.infinity, last = double.negativeInfinity;
    for (final s in sections) {
      final top = _scrollOffsetOf(_sectionKeys[s.id]!);
      if (top == null) continue;
      if (top < first) {
        first = top;
        firstId = s.id;
      }
      if (top > last) {
        last = top;
        lastId = s.id;
      }
      if (top <= offset + _pinnedBarExtent + 40 && top > best) {
        best = top;
        active = s.id;
      }
    }
    active ??= firstId;
    final pos = _homeScroll.position;
    if (lastId != null && pos.extentAfter < 4) active = lastId;
    if (show != _showJumpBar || active != _activeSection) {
      setState(() {
        _showJumpBar = show;
        _activeSection = active;
      });
    }
  }

  Future<void> _jumpTo(HomeSection section) async {
    final top = _scrollOffsetOf(_sectionKeys[section.id]!);
    if (top == null || !_homeScroll.hasClients) return;
    AnalyticsService().logScreen('home_jump_${section.id}');
    setState(() => _activeSection = section.id);
    final target = (top - _pinnedBarExtent - 4).clamp(0.0, _homeScroll.position.maxScrollExtent);
    await _homeScroll.animateTo(
      target,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
    );
  }

  void _openOffers() {
    AnalyticsService().logScreen('home_offers');
    Navigator.push(context, MaterialPageRoute(builder: (_) => const OffersScreen()));
  }

  // ── Arcade ───────────────────────────────────────────────────────────────────
  late Future<ArcadeProgress> _arcadeProgress = ArcadeProgressService.load();

  Future<void> _openArcade({String? gameId, String? category}) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ArcadeScreen(initialGameId: gameId, initialCategory: category)));
    if (mounted) setState(() { _arcadeProgress = ArcadeProgressService.load(); });
  }

  // Pull-to-refresh on the home feed — re-fetches everything the screen shows
  // (the shared challenge list, trending creators, the profile header, and via
  // the key bump the Featured carousel) and holds the spinner until the
  // primary feed data settles.
  Future<void> _refresh() async {
    final challenges = _fetchChallenges();
    final creators = HomeService().fetchTrendingCreators(limit: _topCreatorsCount);
    if (!mounted) return;
    setState(() {
      _challengesFuture = challenges;
      _brandVideosFuture = _fetchBrandVideos();
      _trendingFuture = _fetchTrending();
      _moreExtra.clear();
      _morePage = 1;
      _moreHasMore = true;
      _trendingCreatorsFuture = creators;
      _homeBrandsFuture = BrandsService().fetchBrands(limit: _homeBrandsCount);
      _refreshTick++;
      final uid = _profileUserId;
      if (uid != null) _profileFuture = _fetchDashboardProfile(uid);
    });
    await Future.wait<void>([
      challenges.then<void>((_) {}, onError: (_) {}),
      creators.then<void>((_) {}, onError: (_) {}),
    ]);
  }

  String? _profileUserId;
  Future<Map<String, dynamic>>? _profileFuture;
  Timer? _profilePollTimer;

  int _autoRetryCount = 0;
  static const _maxAutoRetries = 4;
  Timer? _autoRetryTimer;

  static const _bg = Color(0xFF000000);
  static const _accent = Color(0xFF7B2CBF);

  @override
  void initState() {
    super.initState();
    _profilePollTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      final uid = _profileUserId;
      if (uid != null && _autoRetryTimer == null) _loadProfile(uid);
    });
    // One OS prompt at a time: push permission, then (iOS) App Tracking
    // Transparency for Meta ad attribution (ADR 052).
    PushNotificationService().initialize().whenComplete(MetaAdsService().start);
    // Blocking / unblocking someone elsewhere reloads this (kept-alive) screen at once.
    _safetySub = SafetyService.changes.listen((_) => _refresh());
    // A game played anywhere (a brand page, the arcade) updates Home's "n / 40 today".
    ArcadeProgressService.saved.addListener(_reloadArcade);
    // A squad invite opened before sign-in (ADR 049): its join sheet, now that we're in.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final code = await SquadLink.takePending();
      if (code != null && mounted) await joinSquadFromInvite(context, code);
    });
  }

  void _reloadArcade() {
    if (mounted) setState(() { _arcadeProgress = ArcadeProgressService.load(); });
  }

  StreamSubscription<void>? _safetySub;

  @override
  void dispose() {
    ArcadeProgressService.saved.removeListener(_reloadArcade);
    _safetySub?.cancel();
    _homeScroll.dispose();
    _profilePollTimer?.cancel();
    _autoRetryTimer?.cancel();
    super.dispose();
  }

  void _loadProfile(String userId) {
    if (!mounted) return;
    if (userId != _profileUserId) _lastProfile = null;
    setState(() {
      _profileUserId = userId;
      _profileFuture = _fetchDashboardProfile(userId);
    });
  }

  /// The last profile that loaded. The 20 s poll and pull-to-refresh fetch it again; when one
  /// of those fails (often right after coming back to the app, before the network wakes up),
  /// Home keeps showing this instead of swapping to "Couldn't reach Aura's servers" (Ritesh,
  /// 11 Dec 2026). The error screen is only for a first load that fails.
  Map<String, dynamic>? _lastProfile;

  Future<Map<String, dynamic>> _fetchDashboardProfile(String userId) async {
    try {
      final profile = await _fetchProfileWithRetry(userId);
      if (userId == _profileUserId) _lastProfile = profile;
      return profile;
    } catch (e) {
      final last = _lastProfile;
      if (last != null && userId == _profileUserId) return last;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _fetchProfileWithRetry(String userId) async {
    try {
      return await _fetchDashboardProfileOnce(userId);
    } catch (e) {
      if (isNetworkError(e) && !(await ConnectivityProbe.confirmUnreachable())) {
        return _fetchDashboardProfileOnce(userId);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _fetchDashboardProfileOnce(
      String userId) async {
    final results = await Future.wait([
      AuthApiService().getProfileOrThrow(),
      AuthApiService().fetchStreak(),
    ]);
    final profile = results[0]!;
    final streak = results[1];
    final role = profile['role'] as String?;

    final displayName =
        (profile['displayName'] as String?)?.trim().isNotEmpty == true
            ? profile['displayName'] as String
            : (profile['profileName'] as String? ??
                profile['username'] as String? ??
                profile['name'] as String? ??
                'User');
    final username =
        profile['profileName'] as String? ??
        profile['username'] as String? ??
        '';
    final photoUrl =
        (profile['avatar'] as String? ?? '').isNotEmpty
            ? profile['avatar'] as String
            : profile['profileImageUrl'] as String? ?? '';
    final serverPoints =
        (profile['auraPoints'] as num?)?.toInt() ??
        (profile['totalRewards'] as num?)?.toInt() ??
        0;
    // Server-authoritative — the backend now debits Aura on video delete
    // itself, so the raw balance is already correct (no client offset).
    final points = serverPoints;
    // Server-computed and authoritative — do not recompute level/tier from
    // `points` locally (see aura_tier.dart's auraTierForName).
    final level = (profile['level'] as num?)?.toInt() ?? 1;
    final tierName = profile['tier'] as String?;
    final streakDay = (streak?['currentStreak'] as num?)?.toInt() ?? 0;
    final lastStreakDate = deriveLastStreakDate(streak);
    AnalyticsService()
      ..setUserProperty('user_level', '$level')
      ..setUserProperty('account_type', role ?? 'player');

    return {
      'points': points,
      'level': level,
      'tierName': tierName,
      'displayName': displayName,
      'username': username,
      'photoUrl': photoUrl,
      'role': role,
      'streakDay': streakDay,
      'lastStreakDate': lastStreakDate,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: ApiClient().userId,
      builder: (context, uidSnap) {
        final userId = uidSnap.data;
        if (!uidSnap.hasData || userId == null || userId.isEmpty) {
          return _buildScaffold(
            context,
            points: 0,
            level: 1,
            tierName: null,
            isAdmin: false,
            isBrand: false,
            isCreator: false,
            showAiCampaigns: false,
            userId: '',
            displayName: 'Guest',
            username: '',
            photoUrl: '',
            streakDay: 0,
            lastStreakDate: '',
          );
        }
        if (_profileUserId != userId) {
          _autoRetryCount = 0;
          _autoRetryTimer?.cancel();
          _autoRetryTimer = null;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _loadProfile(userId);
          });
        }
        return _buildProfileLoader(context, userId);
      },
    );
  }

  Widget _buildProfileLoader(BuildContext context, String userId) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _profileFuture,
      builder: (context, snap) {
        if (snap.hasError) {
          if (_autoRetryTimer == null && _autoRetryCount < _maxAutoRetries) {
            _autoRetryCount++;
            final delay =
                Duration(seconds: profileAutoRetryDelaySeconds(_autoRetryCount));
            _autoRetryTimer = Timer(delay, () {
              _autoRetryTimer = null;
              if (mounted) _loadProfile(userId);
            });
          }
          final error = snap.error!;
          final networkIssue = isNetworkError(error);
          return Scaffold(
            backgroundColor: _bg,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      networkIssue
                          ? Icons.wifi_off_rounded
                          : Icons.error_outline_rounded,
                      color: Colors.white38,
                      size: 40,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      networkIssue
                          ? humanizeError(error)
                          : 'Failed to load profile: ${humanizeError(error)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => _loadProfile(userId),
                      style: ElevatedButton.styleFrom(backgroundColor: _accent),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Scaffold(
            backgroundColor: _bg,
            body: ScreenSkeleton(),
          );
        }

        _autoRetryCount = 0;

        final data = snap.data!;
        final points = data['points'] as int;
        final role = data['role'] as String?;
        final isAdmin = role == 'admin';
        final isBrand = role == 'brand' || role == 'creator' || isAdmin;
        final isCreator = isBrand;
        final displayName = data['displayName'] as String;
        final username = data['username'] as String;
        final photoUrl = data['photoUrl'] as String;
        final streakDay = data['streakDay'] as int;
        final lastStreakDate = data['lastStreakDate'] as String;
        final level = data['level'] as int;
        final tierName = data['tierName'] as String?;
        final newTier = auraTierForName(tierName);

        if (_lastKnownTier != null && _lastKnownTier != tierName) {
          final oldTier = auraTierForName(_lastKnownTier);
          if (auraTiers.indexOf(newTier) > auraTiers.indexOf(oldTier)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _showLevelUpModal(context, level, newTier);
            });
          }
        }
        _lastKnownTier = tierName;

        // At-risk streak alert: show once per session after 7 pm
        if (_streakFeatureEnabled &&
            !_atRiskAlertShown &&
            streakDay > 0 &&
            DateTime.now().hour >= 19) {
          final now = DateTime.now();
          final todayStr =
              '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
          if (lastStreakDate != todayStr) {
            _atRiskAlertShown = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: const Row(
                      children: [
                        Text('⚠️', style: TextStyle(fontSize: 18)),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Your streak ends at midnight — play now to save it!',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF2D1800),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    duration: const Duration(seconds: 5),
                    persist: false,
                    action: SnackBarAction(
                      label: 'Play',
                      textColor: Colors.amber,
                      onPressed:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => const AllGeneralChallengesScreen(),
                            ),
                          ),
                    ),
                  ),
                );
            });
          }
        }

        return _buildScaffold(
          context,
          points: points,
          level: level,
          tierName: tierName,
          isAdmin: isAdmin,
          isBrand: isBrand,
          isCreator: isCreator,
          // Only real creators can join AI ad campaigns (the API is creator-only), so only they
          // get the campaign spotlight (backend ADR 141).
          // Every signed-in user sees the AI campaigns banner; non-creators are invited to
          // become one when they tap it (client, 24 Nov).
          showAiCampaigns: true,
          isAiCreator: role == 'creator',
          userId: userId,
          displayName: displayName,
          username: username,
          photoUrl: photoUrl,
          streakDay: streakDay,
          lastStreakDate: lastStreakDate,
        );
      },
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required int points,
    required int level,
    required String? tierName,
    required bool isAdmin,
    required bool isBrand,
    required bool isCreator,
    required bool showAiCampaigns,
    bool isAiCreator = false,
    required String userId,
    required String displayName,
    required String username,
    required String photoUrl,
    required int streakDay,
    required String lastStreakDate,
  }) {
    final tier = auraTierForName(tierName, level: level);

    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: RefreshIndicator(
              onRefresh: _refresh,
              color: _accent,
              backgroundColor: const Color(0xFF12102A),
              child: NotificationListener<ScrollNotification>(
                onNotification: _onHomeScroll,
                child: CustomScrollView(
                controller: _homeScroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: SafeArea(
                      bottom: false,
                      child: _buildHeader(
                        context,
                        points,
                        tier,
                        displayName,
                        username,
                        userId,
                        photoUrl,
                      ),
                    ),
                  ),
                  // Christmas edition (ADR 049): the 12 Days on top and the festive tiles, while
                  // the season is on.
                  SliverToBoxAdapter(
                    child: WhileSeason(
                      builder: (_) => Column(
                        children: [
                          AdventCard(key: ValueKey('advent-$_refreshTick')),
                          ChristmasTiles(
                            onArcade: () => _openArcade(category: kChristmasCategory),
                            onSquads: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const LeaderboardScreen(initialTab: LeaderboardScreen.squadsTab)),
                            ),
                            onFrames: () => showFramesSheet(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: KeyedSubtree(
                      key: _gridKey,
                      child: HomeShortcutGrid(
                        sections: [..._jumpSections, kOffersShortcut],
                        onTap: (s) => s.id == kOffersShortcut.id ? _openOffers() : _jumpTo(s),
                      ),
                    ),
                  ),
                  // Streak banner disabled for now — see _buildStreakBanner.
                  const SliverToBoxAdapter(child: _PendingUploadBanner()),
                  // Order (client via Ritesh, 18 Dec 2026): the shortcut buttons above stay as they
                  // are, then Aura Arcade, the Aura Arena banner, Trending, Top Creators, Brands and
                  // More Challenges. The sections that list leaves out keep their place in Jignesh's
                  // order (Challenges, then AI) just before More Challenges, so their buttons still
                  // have somewhere to jump to. Each is wrapped in an anchor the jump buttons use.
                  SliverToBoxAdapter(
                    child: WhileSeason(
                      builder: (_) => ChristmasArcadeRow(
                        progress: _arcadeProgress,
                        onPlay: (id) => _openArcade(gameId: id),
                        onAll: () => _openArcade(category: kChristmasCategory),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(child: WhileSeason.squads(builder: (_) => HomeSquadCard(key: ValueKey('squad-$_refreshTick')))),
                  SliverToBoxAdapter(child: WhileSeason(builder: (_) => ChristmasChallengesRow(refreshTick: _refreshTick))),
                  SliverToBoxAdapter(child: _anchor('arcade', _buildArcadeSection(context))),
                  SliverToBoxAdapter(child: _buildBannersSection(context)),
                  SliverToBoxAdapter(child: _anchor('trending', _buildTrendingSection(context))),
                  SliverToBoxAdapter(child: _anchor('creators', _buildCreatorVideosSection(context))),
                  // Founder Spotlights (backend ADR 181): hides itself while there are none.
                  SliverToBoxAdapter(child: FounderSpotlightRow(key: ValueKey('founder-spotlights-$_refreshTick'))),
                  SliverToBoxAdapter(child: _buildBrandsSection(context)),
                  SliverToBoxAdapter(child: _anchor('challenges', _buildBrandVideosSection(context))),
                  // Admin-curated Featured carousel (backend ADR 092), or for creators the open AI
                  // ad campaigns ("campaign spotlight", backend ADR 141); with none open, Featured
                  // shows. Keyed on _refreshTick so pull-to-refresh re-fetches it.
                  SliverToBoxAdapter(
                    child: _anchor(
                      'ai',
                      showAiCampaigns
                          ? AiCampaignSpotlight(
                              key: ValueKey('ai-spotlight-$_refreshTick'),
                              isCreator: isAiCreator,
                              onHasCampaigns: (has) {
                                if (mounted && has != _hasAiContests) {
                                  setState(() => _hasAiContests = has);
                                }
                              },
                              fallback: _FeaturedCarousel(key: ValueKey('featured-$_refreshTick')),
                            )
                          : _FeaturedCarousel(key: ValueKey('featured-$_refreshTick')),
                    ),
                  ),
                  // AI contests open for the public Most Liked vote (backend ADR 183); hidden when none.
                  SliverToBoxAdapter(child: AiVoteRow(key: ValueKey('ai-votes-$_refreshTick'))),
                  if (isAdmin)
                    SliverToBoxAdapter(child: _buildAdminButton(context)),
                  SliverToBoxAdapter(
                    child: _anchor(
                      'more',
                      _hideWhenNoChallenges(_buildEndlessChallengesHeader(context)),
                    ),
                  ),
                  _buildEndlessChallengesGrid(context),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
              ),
            ),
                ),
                // The slim bar, pinned once the shortcut grid has scrolled away.
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    ignoring: !_showJumpBar,
                    child: AnimatedSlide(
                      offset: _showJumpBar ? Offset.zero : const Offset(0, -1),
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: AnimatedOpacity(
                        opacity: _showJumpBar ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          color: _bg,
                          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                          child: HomeJumpBar(
                            sections: _jumpSections,
                            activeId: _activeSection,
                            onTap: _jumpTo,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Inside MainShell the shell owns the one shared bottom nav.
          if (!widget.embeddedInShell)
            const AppBottomNav(activeTab: AppNavTab.home),
        ],
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────────
  Widget _buildHeader(
    BuildContext context,
    int points,
    AuraTier tier,
    String displayName,
    String username,
    String userId,
    String photoUrl,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Logo text ─────────────────────────────────
          SizedBox(
            height: 26,
            width: 140,
            child: Image.asset(
              'assets/images/Aura arena.png',
              fit: BoxFit.contain,
              alignment: Alignment.centerLeft,
            ),
          ),

          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    username.isNotEmpty ? '@$username' : displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'SpaceGrotesk',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const WalletScreen()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A0A2E),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _accent.withValues(alpha: 0.6)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/homescreen/separate elements/coin icon.png',
                          height: 11,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$points',
                          // Clamp accessibility text scaling for this chip so
                          // a large system font can't blow the header out.
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.2),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'SpaceGrotesk',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const NotificationBellButton(
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(minWidth: 40, minHeight: 40),
                  alignment: Alignment.centerRight,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Streak Banner ──────────────────────────────────────────────────────────
  // Feature disabled for now (product decision) — the call site below is
  // skipped rather than this method deleted, since fetchStreak() and the
  // underlying data are still wanted for a later re-enable.
  // ignore: unused_element
  Widget _buildStreakBanner(int streakDay, String lastStreakDate) {
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final yesterday = now.subtract(const Duration(days: 1));
    final yesterdayStr =
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

    final qualifiedToday = lastStreakDate == todayStr;
    final qualifiedYesterday = lastStreakDate == yesterdayStr;
    final bonusJustCredited = streakDay == 0 && qualifiedToday;

    // Broken: had an active streak but missed at least one full day
    final broken =
        streakDay > 0 &&
        !qualifiedToday &&
        !qualifiedYesterday &&
        lastStreakDate.isNotEmpty;

    // At risk: after 7 pm, streak active, haven't played today yet
    final atRisk =
        !broken && streakDay > 0 && !qualifiedToday && now.hour >= 19;

    if (streakDay == 0 && !bonusJustCredited) return const SizedBox.shrink();

    final displayDay = bonusJustCredited ? 7 : streakDay;
    const streakColor = Color(0xFFFF6B35);

    // State-driven appearance
    late Color borderColor;
    late Color labelColor;
    late String emoji;
    late String label;

    if (broken) {
      borderColor = const Color(0xFFFF4444).withValues(alpha: 0.45);
      labelColor = const Color(0xFFFF6B6B);
      emoji = '💔';
      label = 'Streak broken — play today to start a new one!';
    } else if (bonusJustCredited) {
      borderColor = streakColor.withValues(alpha: 0.50);
      labelColor = streakColor;
      emoji = '🎉';
      label = '7-Day Streak complete! +50 Auras awarded';
    } else if (atRisk) {
      borderColor = Colors.amber.withValues(alpha: 0.65);
      labelColor = Colors.amber;
      emoji = '⚠️';
      label = 'Streak ends at midnight — play now to save it!';
    } else if (qualifiedToday) {
      borderColor = streakColor.withValues(alpha: 0.40);
      labelColor = streakColor;
      emoji = '🔥';
      label = 'Day $displayDay/7 — keep it up!';
    } else {
      borderColor = streakColor.withValues(alpha: 0.20);
      labelColor = AppColors.textMuted;
      emoji = '🔥';
      label = 'Day $displayDay/7 — play a challenge to continue';
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0820),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Day dot tracker ──────────────────────────────────────
                Row(
                  children: List.generate(7, (i) {
                    final dayNum = i + 1;
                    final isCompleted =
                        broken
                            ? false
                            : (dayNum < displayDay ||
                                (dayNum == displayDay &&
                                    (qualifiedToday || bonusJustCredited)));
                    final isCurrent =
                        !broken &&
                        !bonusJustCredited &&
                        dayNum == displayDay &&
                        !qualifiedToday;
                    final isPast = broken && dayNum <= displayDay;

                    Color dotBg;
                    Border? dotBorder;
                    Widget dotChild;

                    if (isPast) {
                      dotBg = const Color(0xFFFF4444).withValues(alpha: 0.18);
                      dotChild = const Icon(
                        Icons.close_rounded,
                        color: Color(0xFFFF6B6B),
                        size: 11,
                      );
                    } else if (isCompleted) {
                      dotBg = streakColor;
                      dotChild = const Icon(
                        Icons.local_fire_department_rounded,
                        color: Colors.white,
                        size: 12,
                      );
                    } else if (isCurrent) {
                      dotBg = Colors.transparent;
                      dotBorder = Border.all(
                        color: atRisk ? Colors.amber : streakColor,
                        width: 1.5,
                      );
                      dotChild = Text(
                        '$dayNum',
                        style: TextStyle(
                          color: atRisk ? Colors.amber : streakColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    } else {
                      dotBg = Colors.white.withValues(alpha: 0.06);
                      dotChild = Text(
                        '$dayNum',
                        style: const TextStyle(
                          color: Colors.white24,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }

                    return Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i < 6 ? 4 : 0),
                        height: 28,
                        decoration: BoxDecoration(
                          color: dotBg,
                          shape: BoxShape.circle,
                          border: dotBorder,
                        ),
                        child: Center(child: dotChild),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 7),
                Text(
                  label,
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Brand Videos ──────────────────────────────────────────────────────────
  // Brand Videos, Trending and More Challenges all list _challengesFuture. Once it has
  // loaded empty (e.g. after blocking the only creators/brands with challenges) drop the
  // whole section instead of leaving a heading with nothing under it. While loading the
  // section stays, so the layout doesn't jump.
  Widget _hideWhenNoChallenges(Widget section) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _challengesFuture,
      builder: (context, snap) {
        final loadedEmpty =
            snap.connectionState == ConnectionState.done && (snap.data ?? []).isEmpty;
        return loadedEmpty ? const SizedBox.shrink() : section;
      },
    );
  }

  Widget _buildBrandVideosSection(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _brandVideosFuture,
      builder: (context, brandSnap) {
        // Only when brands have posted challenges; hidden while loading too, so the
        // heading never flashes on a Home with no brand videos.
        if ((brandSnap.data ?? const []).isEmpty) return const SizedBox.shrink();
        return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Brand Challenges', style: AppTextStyles.sectionHeader),
              SeeAllLink(
                onTap: () {
                  AnalyticsService().logExploreBrandsClick();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BrandsListScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        Builder(
          builder: (context) {
            final docs = brandSnap.data ?? [];
            if (docs.isEmpty) return const SizedBox.shrink();

            return Column(
                  children: [
                    // Top row: 3 square thumbnails
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: List.generate(docs.length.clamp(0, 3), (i) {
                          final data = docs[i];
                          final title = data['title'] as String? ?? '';
                          final videoUrl = data['videoUrl'] as String? ?? '';
                          final thumbnailUrl =
                              data['thumbnailUrl'] as String? ?? '';
                          final challengeId = data['id'] as String? ?? '';
                          final instructions =
                              data['instructions'] as String? ?? '';
                          final participants =
                              data['submissionsCount'] as int? ?? 0;
                          final brandLogoUrl = data['creatorAvatar'] as String? ?? '';
                          final brandName = data['creatorName'] as String? ?? '';

                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                              child: GestureDetector(
                                onTap:
                                    () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (_) => ChallengeDetail(
                                              source: 'home',
                                              title: title,
                                              instructions: instructions,
                                              videoUrl: videoUrl,
                                              challengeId: challengeId,
                                            ),
                                      ),
                                    ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    height: 122,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        VideoThumbnailWidget(
                                          videoUrl: videoUrl,
                                          thumbnailUrl: thumbnailUrl,
                                          impressionChallengeId: challengeId,
                                        ),
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          child: ThumbnailStatsBadge(
                                            participants: participants,
                                          ),
                                        ),
                                        if (brandLogoUrl.isNotEmpty || brandName.isNotEmpty)
                                          Positioned(
                                            top: 6,
                                            right: 6,
                                            child: _BrandBadge(logoUrl: brandLogoUrl, name: brandName),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    // Bottom row: 2 feature cards
                    if (docs.length > 3) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: List.generate(
                            (docs.length - 3).clamp(0, 2),
                            (i) {
                              final data = docs[3 + i];
                              final title = data['title'] as String? ?? '';
                              final description =
                                  data['instructions'] as String? ?? '';
                              final videoUrl =
                                  data['videoUrl'] as String? ?? '';
                              final thumbnailUrl =
                                  data['thumbnailUrl'] as String? ?? '';
                              final participants =
                                  data['submissionsCount'] as int? ?? 0;
                              final brandLogoUrl = data['creatorAvatar'] as String? ?? '';
                              final brandName = data['creatorName'] as String? ?? '';
                              final challengeId = data['id'] as String? ?? '';

                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    left: i == 0 ? 0 : 8,
                                  ),
                                  child: GestureDetector(
                                    onTap:
                                        () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder:
                                                (_) => ChallengeDetail(
                                                  source: 'home',
                                                  title: title,
                                                  instructions: description,
                                                  videoUrl: videoUrl,
                                                  challengeId: challengeId,
                                                ),
                                          ),
                                        ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: SizedBox(
                                        height: 132,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            VideoThumbnailWidget(
                                              videoUrl: videoUrl,
                                              thumbnailUrl: thumbnailUrl,
                                              impressionChallengeId: challengeId,
                                            ),
                                            Container(
                                              color: Colors.black.withValues(
                                                alpha: 0.45,
                                              ),
                                            ),
                                            Positioned(
                                              left: 0,
                                              right: 0,
                                              bottom: 0,
                                              child: ThumbnailStatsBadge(
                                                participants: participants,
                                              ),
                                            ),
                                            if (brandLogoUrl.isNotEmpty || brandName.isNotEmpty)
                                              Positioned(
                                                top: 8,
                                                right: 8,
                                                child: _BrandBadge(logoUrl: brandLogoUrl, name: brandName, size: 26),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                );
          },
        ),
        const SizedBox(height: 24),
      ],
    );
      },
    );
  }

  // ── Trending ───────────────────────────────────────────────────────────────
  Widget _buildTrendingSection(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _trendingFuture,
      builder: (context, trendSnap) {
        // Hidden while loading and when there's nothing to rank, so the heading never
        // sits over an empty row.
        if ((trendSnap.data ?? const []).isEmpty) return const SizedBox.shrink();
        return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Trending Challenges', style: AppTextStyles.sectionHeader),
              SeeAllLink(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TrendingScreen()),
                    ),
              ),
            ],
          ),
        ),
        Builder(
          builder: (context) {
            final docs = trendSnap.data ?? [];
            if (docs.isEmpty) return const SizedBox.shrink();

            return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: List.generate(docs.length.clamp(0, 3), (i) {
                      final data = docs[i];
                      final title = data['title'] as String? ?? '';
                      final videoUrl = data['videoUrl'] as String? ?? '';
                      final thumbnailUrl =
                          data['thumbnailUrl'] as String? ?? '';
                      final challengeId = data['id'] as String? ?? '';
                      final instructions =
                          data['instructions'] as String? ?? '';
                      final participants =
                          data['submissionsCount'] as int? ?? 0;
                      const brandLogoUrl = '';

                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                          child: GestureDetector(
                            onTap:
                                () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => ChallengeDetail(
                                          source: 'home',
                                          title: title,
                                          instructions: instructions,
                                          videoUrl: videoUrl,
                                          challengeId: challengeId,
                                        ),
                                  ),
                                ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                height: 122,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    VideoThumbnailWidget(
                                      videoUrl: videoUrl,
                                      thumbnailUrl: thumbnailUrl,
                                      impressionChallengeId: challengeId,
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: ThumbnailStatsBadge(
                                        participants: participants,
                                      ),
                                    ),
                                    if (brandLogoUrl.isNotEmpty)
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: ClipOval(
                                          child: AppNetworkImage(
                                            brandLogoUrl,
                                            width: 22,
                                            height: 22,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
          },
        ),
        const SizedBox(height: 24),
      ],
    );
      },
    );
  }

  // ── Endless challenges grid ───────────────────────────────────────────────
  Widget _buildEndlessChallengesHeader(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Text('More Challenges', style: AppTextStyles.sectionHeader),
    );
  }

  Widget _buildEndlessChallengesGrid(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _challengesFuture,
      builder: (context, snap) {
        final first = snap.data ?? [];
        if (first.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        final docs = [...first, ..._moreExtra];
        return SliverMainAxisGroup(slivers: [
          SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.75,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _EndlessChallengeCard(data: docs[i]),
              // Each challenge once (client, 25 Nov 2026): no repeating the list.
              childCount: docs.length,
            ),
          ),
        ),
          SliverToBoxAdapter(
            child: _moreHasMore
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _accent),
                      ),
                    ),
                  )
                : const Padding(
                    key: Key('home-challenges-end'),
                    padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                    child: Text(
                      "You've seen all the challenges",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
          ),
        ]);
      },
    );
  }

  // ── Creator Videos ────────────────────────────────────────────────────────
  Widget _buildCreatorVideosSection(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _trendingCreatorsFuture,
      builder: (context, snap) {
        final docs = snap.data ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Top Creators',
                    style: AppTextStyles.sectionHeader,
                  ),
                  SeeAllLink(
                    onTap:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CreatorVideosScreen(),
                          ),
                        ),
                  ),
                ],
              ),
            ),
            // A fixed 5 in one row, spread evenly: no scrolling, the same on every phone.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final data in docs.take(_topCreatorsCount))
                    Expanded(child: Builder(builder: (context) {
                  final creatorId =
                      data['_id'] as String? ?? data['id'] as String? ?? '';
                  final pageName =
                      data['pageName'] as String? ??
                      data['displayName'] as String? ??
                      data['name'] as String? ??
                      'Creator';
                  // Missing from a backend older than ADR 149: then no count line, rather than "0".
                  final followers = (data['followersCount'] as num?)?.toInt();
                  final imgUrl =
                      data['profileImageUrl'] as String? ??
                      data['avatar'] as String? ??
                      data['profileImage'] as String? ??
                      '';

                  return GestureDetector(
                    onTap:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) =>
                                    creatorId.isNotEmpty
                                        ? CreatorProfileScreen(
                                          source: 'home',
                                          creatorId: creatorId,
                                        )
                                        : const CreatorVideosScreen(),
                          ),
                        ),
                    child: Container(
                      key: Key('top-creator-$creatorId'),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF7B2FF7), Color(0xFFF107A3)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: _accent.withValues(alpha: 0.6),
                                width: 2,
                              ),
                            ),
                            child:
                                imgUrl.isNotEmpty
                                    ? ClipOval(
                                      child: AppNetworkImage(
                                        imgUrl,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                    : Center(
                                      child: Text(
                                        pageName.isNotEmpty
                                            ? pageName[0].toUpperCase()
                                            : 'C',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            pageName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'SpaceGrotesk',
                            ),
                          ),
                          if (followers != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${_compactCount(followers)} ${followers == 1 ? 'follower' : 'followers'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                          ),
                          ],
                        ],
                      ),
                    ),
                  );
                    })),
                  // Fewer than 5 creators: keep each one the same width.
                  for (var i = docs.length; i < _topCreatorsCount; i++)
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  // ── Brands ─────────────────────────────────────────────────────────────────
  // The newest brands in one row, the same size as Top Creators: logo and name, nothing else.
  Widget _buildBrandsSection(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _homeBrandsFuture,
      builder: (context, snap) {
        final brands = (snap.data ?? const []).take(_homeBrandsCount).toList();
        if (brands.isEmpty) return const SizedBox.shrink();
        return Column(
          key: const Key('home-brands'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Brands', style: AppTextStyles.sectionHeader),
                  SeeAllLink(
                    onTap: () {
                      AnalyticsService().logExploreBrandsClick();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BrandsListScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final b in brands) Expanded(child: _homeBrand(context, b)),
                  for (var i = brands.length; i < _homeBrandsCount; i++)
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _homeBrand(BuildContext context, Map<String, dynamic> b) {
    final id = b['_id'] as String? ?? b['id'] as String? ?? '';
    final name =
        (b['displayName'] as String?)?.trim().isNotEmpty == true
            ? (b['displayName'] as String).trim()
            : 'Brand';
    final logo = b['avatar'] as String? ?? '';
    return GestureDetector(
      key: Key('home-brand-$id'),
      onTap:
          id.isEmpty
              ? null
              : () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BrandProfileScreen(brandId: id, source: 'home')),
              ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1C1C2E),
                border: Border.all(color: _accent.withValues(alpha: 0.6), width: 2),
              ),
              child:
                  logo.isNotEmpty
                      ? ClipOval(child: AppNetworkImage(logo, fit: BoxFit.cover))
                      : Center(
                        child: Text(
                          name[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
            ),
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Banners ────────────────────────────────────────────────────────────────
  // Static promo banner (decorative, no tap action) — was previously faking
  // a "banner" by rendering the challenges list with a diamond/aura-points
  // overlay, which showed a challenge card instead of an actual banner.
  // ── Arcade section ─────────────────────────────────────────────────────────
  // The arcade games under lib/features/arcade had no way in since the June redesign; Home now
  // opens them (client, 7 Dec 2026).
  Widget _buildArcadeSection(BuildContext context) {
    // The seasonal games have their own row above; this row and its count are the rest.
    final games = arcadeListedGames.where((g) => g.category != kChristmasCategory).toList();
    final shown = homeArcadeGames(games);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Aura Arcade', style: AppTextStyles.sectionHeader),
              FutureBuilder<ArcadeProgress>(
                future: _arcadeProgress,
                builder: (context, snap) {
                  final played = snap.data?.normalized().completedToday.length ?? 0;
                  return Text(
                    '$played / ${games.length} today',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontFamily: 'SpaceGrotesk',
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        // The same game cards as inside the Arcade (client, 17 Dec 2026: "the aura arcade has
        // to be same as inside"): the newest few in a row, each opening its game, then a
        // button into the whole Arcade.
        FutureBuilder<ArcadeProgress>(
          future: _arcadeProgress,
          builder: (context, snap) {
            final progress = snap.data?.normalized() ?? const ArcadeProgress();
            return SizedBox(
              height: 181,
              child: ListView.separated(
                key: const Key('home-arcade-games'),
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final g = shown[i];
                  return SizedBox(
                    width: 180,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: GameCard(
                        key: Key('home-arcade-game-${g.id}'),
                        game: g,
                        bestScore: progress.bestScores[g.id] ?? 0,
                        completed: progress.completedToday.contains(g.id),
                        tried: progress.bestScores.containsKey(g.id),
                        onTap: () => _openArcade(gameId: g.id),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Up to 100 Aura a game. Only your best score counts 🔥',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontFamily: 'SpaceGrotesk'),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: const Color(0xFFF4F1FF),
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  key: const Key('home-arcade-card'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: _openArcade,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    child: Text(
                      'All ${games.length} games',
                      style: const TextStyle(
                        color: Color(0xFF120C22),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'SpaceGrotesk',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBannersSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.asset(
                'assets/images/homescreen/dashboard banner.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildAdminButton(BuildContext context) {
    return GestureDetector(
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminScreen()),
          ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        height: 46,
        decoration: BoxDecoration(
          color: const Color(0xFFB91C1C),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Text(
            'Admin Panel',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ),
      ),
    );
  }

  // ── Level-up modal ─────────────────────────────────────────────────────────
  void _showLevelUpModal(BuildContext context, int level, AuraTier tier) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LevelUpSheet(level: level, tier: tier),
    );
  }

}

// ── Video Thumbnail Widget ─────────────────────────────────────────────────
// ── Endless challenges grid card ─────────────────────────────────────────────
class _EndlessChallengeCard extends StatelessWidget {
  final Map<String, dynamic> data;

  const _EndlessChallengeCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final title = data['title'] as String? ?? '';
    final videoUrl = data['videoUrl'] as String? ?? '';
    final thumbnailUrl = data['thumbnailUrl'] as String? ?? '';
    final challengeId = data['id'] as String? ?? '';
    final instructions = data['instructions'] as String? ?? '';
    final participants = data['submissionsCount'] as int? ?? 0;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChallengeDetail(
            source: 'home',
            title: title,
            instructions: instructions,
            videoUrl: videoUrl,
            challengeId: challengeId,
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoThumbnailWidget(
              videoUrl: videoUrl,
              thumbnailUrl: thumbnailUrl,
              impressionChallengeId: challengeId,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ThumbnailStatsBadge(participants: participants),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Pending upload recovery banner ────────────────────────────────────────────

class _PendingUploadBanner extends StatefulWidget {
  const _PendingUploadBanner();

  @override
  State<_PendingUploadBanner> createState() => _PendingUploadBannerState();
}

class _PendingUploadBannerState extends State<_PendingUploadBanner> {
  PendingUpload? _pending;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    UploadQueueService.changes.addListener(_check);
    _check();
  }

  @override
  void dispose() {
    UploadQueueService.changes.removeListener(_check);
    super.dispose();
  }

  Future<void> _check() async {
    final p = await UploadQueueService.getPending();
    if (mounted) {
      setState(() {
        _pending = p;
        _checked = true;
      });
    }
  }

  Future<void> _retry() async {
    final p = _pending;
    if (p == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => PreviewScreen(
              videoPath: p.videoPath,
              challengeId: p.challengeId,
              challengeTitle: p.challengeTitle,
              mirrored: p.mirrored,
            ),
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF15122A),
            title: const Text(
              'Discard this video?',
              style: TextStyle(color: Colors.white),
            ),
            content: const Text(
              'This video hasn\'t been uploaded yet. Discarding it means it '
              'won\'t be submitted and you won\'t earn any Aura points for it.',
              style: TextStyle(color: AppColors.textMuted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  'Keep it',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Discard',
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    await UploadQueueService.clear();
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || _pending == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.40)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          const Icon(Icons.upload_outlined, color: Colors.amber, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Upload pending',
                    style: TextStyle(
                      color: Colors.amber,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _pending!.challengeTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: _retry,
            child: const Text(
              'Retry',
              style: TextStyle(
                color: Colors.amber,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white38, size: 18),
            onPressed: _confirmDiscard,
          ),
        ],
      ),
    );
  }
}

// ── Featured carousel ────────────────────────────────────────────────────────
// The admin-curated Featured strip on the home screen (backend ADR 092).
// Shows ONLY challenges an admin has flagged `isFeatured`, in the original
// full-bleed 320px hero-card style. Swipe left/right through them, and it also
// auto-advances every [_interval]. Renders nothing at all when the list is
// empty, so the home feed just closes the gap.
class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({super.key});

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  static const _interval = Duration(seconds: 4);
  static const _accent = Color(0xFF7B2CBF);

  final PageController _pageController = PageController();
  List<Map<String, dynamic>> _items = const [];
  bool _loaded = false;
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await HomeService().fetchFeatured();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loaded = true;
      _index = 0;
    });
    _prewarm(0);
    _startAutoAdvance();
  }

  void _startAutoAdvance() {
    _timer?.cancel();
    if (_items.length > 1) {
      _timer = Timer.periodic(_interval, (_) {
        if (!mounted || !_pageController.hasClients || _items.length < 2) return;
        final next = (_index + 1) % _items.length;
        _pageController.animateToPage(
          next,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  void _onPageChanged(int i) {
    setState(() => _index = i);
    _prewarm(i);
    // A manual swipe resets the auto-advance clock so it doesn't yank the
    // card away right after the user lands on one.
    _startAutoAdvance();
  }

  void _prewarm(int i) {
    if (i < 0 || i >= _items.length) return;
    final url = normaliseHomeSummary(_items[i])['videoUrl'] as String? ?? '';
    if (url.isNotEmpty) {
      VideoPrewarmCache.prewarm(url, mixWithOthers: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _items.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        SizedBox(
          height: 344, // 320 card + 24 bottom padding (matches the old hero)
          child: PageView.builder(
            controller: _pageController,
            itemCount: _items.length,
            onPageChanged: _onPageChanged,
            physics: _items.length > 1
                ? const BouncingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            itemBuilder: (context, i) => _heroCard(_items[i]),
          ),
        ),
        if (_items.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_items.length, (i) {
                final on = i == _index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: on ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: on ? _accent : Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  // The original full-bleed 320px hero card, now one page of the carousel.
  Widget _heroCard(Map<String, dynamic> raw) {
    final c = normaliseHomeSummary(raw);
    final title = c['title'] as String;
    final videoUrl = c['videoUrl'] as String;
    final thumbnailUrl = c['thumbnailUrl'] as String;
    final instructions = c['instructions'] as String;
    final challengeId = c['id'] as String;
    final participants = c['submissionsCount'] as int? ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      child: GestureDetector(
        onTap: challengeId.isEmpty
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChallengeDetail(
                      title: title,
                      instructions: instructions,
                      videoUrl: videoUrl,
                      challengeId: challengeId,
                    ),
                  ),
                ),
        child: Container(
          height: 320,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF4B3EAA), width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Stack(
              fit: StackFit.expand,
              children: [
                VideoThumbnailWidget(
                  videoUrl: videoUrl,
                  thumbnailUrl: thumbnailUrl,
                  impressionChallengeId: challengeId,
                ),
                // Bottom-to-top dark gradient for text readability
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.2, 1.0],
                      colors: [Colors.transparent, Colors.black],
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 4,
                  child: ThumbnailStatsBadge(participants: participants),
                ),
                // Featured tag
                Positioned(
                  left: 16,
                  top: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          color: Color(0xFFD4A8FF),
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Featured',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'SpaceGrotesk',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A brand's logo on its Brand Videos tile, or its first letter when it has none.
class _BrandBadge extends StatelessWidget {
  final String logoUrl;
  final String name;
  final double size;
  const _BrandBadge({required this.logoUrl, required this.name, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: Color(0xFF7B2CBF), shape: BoxShape.circle),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(color: Colors.white, fontSize: size / 2, fontWeight: FontWeight.w700),
      ),
    );
    if (logoUrl.isEmpty) return initial;
    return ClipOval(
      child: AppNetworkImage(
        logoUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        error: initial,
      ),
    );
  }
}

/// 1234 → "1.2K", 1500000 → "1.5M" (follower counts on Home's Top Creators).
String _compactCount(int n) {
  String one(double v) => v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.0', '');
  if (n >= 1000000) return '${one(n / 1000000)}M';
  if (n >= 1000) return '${one(n / 1000)}K';
  return '$n';
}

/// Home's Brand Videos: up to [count], one brand at a time (each brand's newest first, then
/// round the brands again), so five videos don't all come from the one brand that posted
/// last. The list comes in newest first.
@visibleForTesting
List<Map<String, dynamic>> brandVideosMix(List<Map<String, dynamic>> newestFirst, {int count = 5}) {
  final byBrand = <String, List<Map<String, dynamic>>>{};
  for (final c in newestFirst) {
    byBrand.putIfAbsent(c['creatorId'] as String? ?? '', () => []).add(c);
  }
  final queues = byBrand.values.toList();
  final out = <Map<String, dynamic>>[];
  for (var round = 0; out.length < count; round++) {
    var added = false;
    for (final q in queues) {
      if (round < q.length && out.length < count) {
        out.add(q[round]);
        added = true;
      }
    }
    if (!added) break;
  }
  return out;
}
