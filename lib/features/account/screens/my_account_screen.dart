import '../../../core/services/analytics_service.dart';
import '../../arcade/widgets/game_card.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../core/services/badges_service.dart';
import '../widgets/profile_badges.dart';
import '../widgets/profile_galaxy.dart';
import '../widgets/profile_invite_card.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/auth_api_service.dart';
import '../../../core/services/leaderboard_consent_service.dart';
import '../../../core/services/challenges_service.dart';
import '../../challenges/screens/challenge_detail.dart';
import '../../../core/services/creator_page_service.dart';
import '../../../core/services/ranks_service.dart';
import '../../../core/services/rewards_service.dart';
import '../../../core/services/screen_cache.dart';
import '../../../core/services/videos_service.dart';
import '../../../core/utils/error_message.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/models/aura_tier.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/video_thumbnail_widget.dart';
import '../../../shared/widgets/avatar_widget.dart';
import '../../../shared/widgets/app_bottom_nav.dart';
import '../../../shared/widgets/screen_skeleton.dart';
import '../../challenges/widgets/achievement_card.dart';
import '../../creator/screens/creator_activity_screen.dart';
import '../../creator/screens/create_creator_profile_screen.dart';
import '../../leaderboard/leaderboard_screen.dart';
import '../../leaderboard/screens/challenge_leaderboard_screen.dart';
import 'user_video_detail_screen.dart';
import 'all_videos_screen.dart';
import 'settings_screen.dart';
import 'rewards_screen.dart';
import 'saved_challenges_screen.dart';
import 'edit_profile_screen.dart';
import '../../../core/services/app_config_service.dart';
import '../../../core/utils/share_origin.dart';
import 'package:aura_app/shared/widgets/see_all_link.dart';
import '../../../shared/widgets/framed_avatar.dart';
import '../../arcade/pop/pop_palette.dart';
import '../../season/flex_card.dart';
import '../../season/frames_picker.dart';
import '../../season/frames_service.dart';
import '../../season/season_config.dart';
import '../../season/season_service.dart';

// ── Achievement Cards Section ──────────────────────────────────────────────────

class _AchievementCardsSection extends StatelessWidget {
  final List<Map<String, dynamic>> cards;
  final String username;
  const _AchievementCardsSection({required this.cards, required this.username});

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('MY ACHIEVEMENT CARDS', style: AppTextStyles.sectionHeader),
        const SizedBox(height: 14),
        SizedBox(
          // AchievementCardView is a fixed 268-wide card internally;
          // _AchievementMiniCard scales it down to _miniCardWidth via
          // FittedBox, so the row height follows the same aspect ratio
          // (810/1231) at that smaller width instead of the native 268.
          height: _AchievementMiniCard.width * 1231 / 810,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder:
                (context, i) => _AchievementMiniCard(
                  cardData: cards[i],
                  username: username,
                ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// The actual shareable "Flex Card" (AchievementCardView), shown directly
/// in the profile's horizontal achievement-card row. Tapping it opens the
/// same card full-size in a preview dialog with the share action.
class _AchievementMiniCard extends StatelessWidget {
  final Map<String, dynamic> cardData;
  final String username;

  const _AchievementMiniCard({required this.cardData, required this.username});

  // AchievementCardView lays itself out at a fixed 268 width, so it's
  // scaled down to this width via FittedBox rather than resized directly.
  static const width = 150.0;

  @override
  Widget build(BuildContext context) {
    final challengeTitle = cardData['challengeTitle'] as String? ?? '';
    final challengeId = cardData['challengeId'] as String? ?? '';
    final auraPoints = (cardData['auraPoints'] as num?)?.toInt() ?? 0;

    return GestureDetector(
      onTap:
          () => _showAchievementPreview(
            context,
            challengeTitle: challengeTitle,
            challengeId: challengeId,
            auraPoints: auraPoints,
          ),
      child: SizedBox(
        width: width,
        child: FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.topCenter,
          child: AchievementCardView(
            challengeTitle: challengeTitle,
            challengeId: challengeId,
            auraPoints: auraPoints,
            username: username,
          ),
        ),
      ),
    );
  }

  void _showAchievementPreview(
    BuildContext context, {
    required String challengeTitle,
    required String challengeId,
    required int auraPoints,
  }) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder:
          (_) => _AchievementCardPreviewDialog(
            challengeTitle: challengeTitle,
            challengeId: challengeId,
            auraPoints: auraPoints,
            username: username,
          ),
    );
  }
}

class _AchievementCardPreviewDialog extends StatefulWidget {
  final String challengeTitle;
  final String challengeId;
  final int auraPoints;
  final String username;

  const _AchievementCardPreviewDialog({
    required this.challengeTitle,
    required this.challengeId,
    required this.auraPoints,
    required this.username,
  });

  @override
  State<_AchievementCardPreviewDialog> createState() =>
      _AchievementCardPreviewDialogState();
}

class _AchievementCardPreviewDialogState
    extends State<_AchievementCardPreviewDialog> {
  final _cardKey = GlobalKey();
  bool _sharing = false;

  Future<void> _shareCard() async {
    final origin = shareOrigin(context);
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      Uint8List? bytes;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        bytes = byteData?.buffer.asUint8List();
      }

      final link = '$kChallengeBaseUrl/${widget.challengeId}';
      final message =
          'I completed "${widget.challengeTitle}" on Aura and earned ${widget.auraPoints} Aura Points! 🏆\n\n'
          'Think you can beat me? Now it\'s your turn! 💪\n\n'
          '👉 $link';

      AnalyticsService().logShare(
        contentType: 'challenge_result',
        itemId: widget.challengeId,
      );
      if (bytes != null) {
        await Share.shareXFiles(
          [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: 'aura_achievement.png',
            ),
          ],
          text: message,
          sharePositionOrigin: origin,
        );
      } else {
        await Share.share(message, sharePositionOrigin: origin);
      }
    } catch (_) {
      // share cancelled or failed
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: GestureDetector(
          onTap: () {},
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                key: _cardKey,
                child: AchievementCardView(
                  challengeTitle: widget.challengeTitle,
                  challengeId: widget.challengeId,
                  auraPoints: widget.auraPoints,
                  username: widget.username,
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _sharing ? null : _shareCard,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7B2CBF), Color(0xFF4B6EF6)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7B2CBF).withValues(alpha: 0.45),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child:
                      _sharing
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                          : const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.share_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Share Card',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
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
    );
  }
}

// ── MyAccountScreen ────────────────────────────────────────────────────────────

class MyAccountScreen extends StatefulWidget {
  /// True when hosted inside [MainShell]'s IndexedStack: the shell draws the
  /// one shared bottom nav and there is no route to pop back to, so the
  /// AppBar back button is dropped.
  final bool embeddedInShell;

  const MyAccountScreen({super.key, this.embeddedInShell = false});

  @override
  State<MyAccountScreen> createState() => _MyAccountScreenState();
}

class _MyAccountScreenState extends State<MyAccountScreen> {
  static const _accent = Color(0xFF7B2CBF);
  static const _bg = Color(0xFF080810);
  static const _card = Color(0xFF0E0C1E);
  static const _gold = Color(0xFFF5C451);

  bool _loading = true;
  // Videos | Saved | Cards.
  int _tab = 0;
  MyRanks? _ranks;
  bool _ranksLoading = true;
  // Null until loaded, or when the server has no /aura/badges (section hidden).
  List<ProfileBadge>? _badges;
  String? _error;
  String? _uid;
  Map<String, dynamic> _profile = {};
  List<Map<String, dynamic>> _videos = [];
  List<Map<String, dynamic>> _savedChallenges = [];
  Map<String, dynamic>? _referral;
  Map<String, dynamic>? _referralStatsDetail;
  Map<String, dynamic>? _streak;
  List<Map<String, dynamic>> _rewards = [];
  bool _isCreator = false;
  // GET /creator/setup-status `currentStep` — ELIGIBLE, PENDING_REVIEW, CHANGES_REQUESTED,
  // REJECTED… (null until loaded). Any player can apply; an admin reviews it (backend ADR 140).
  String? _creatorStep;

  // Stale-while-revalidate: the Profile tab is pushed fresh on every tap and
  // its 7-call fan-out took the whole screen over with a spinner each time.
  // The assembled bundle is cached here so a revisit paints instantly and
  // then refreshes underneath.
  static const _kBundleCache = 'profile.bundle';

  @override
  void initState() {
    super.initState();
    final cached = ScreenCache.read<Map<String, dynamic>>(_kBundleCache);
    if (cached != null) {
      _uid = cached['uid'] as String?;
      _profile = (cached['profile'] as Map<String, dynamic>?) ?? {};
      _videos = (cached['videos'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      _savedChallenges =
          (cached['saved'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      _referral = cached['referral'] as Map<String, dynamic>?;
      _streak = cached['streak'] as Map<String, dynamic>?;
      _referralStatsDetail = cached['referralDetail'] as Map<String, dynamic>?;
      _rewards =
          (cached['rewards'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      _loading = false;
    }
    _loadAll();
    _refreshCreatorStatus();
    // The rewards list follows the coupons switch (ADR 119): coupons are left out while
    // it's off, so re-fetch when it flips — otherwise the "N to claim" badge stays stale.
    AppConfigService.instance.couponsEnabled.addListener(_reloadRewards);
    AuthApiService.savedChallengesVersion.addListener(_reloadSaved);
  }

  void _refreshCreatorStatus() {
    CreatorPageService().isCreatorCached().then((v) {
      if (mounted && v != _isCreator) setState(() => _isCreator = v);
      if (v) return;
      // Not a creator yet: where is their application? (Drives the banner's subtitle.)
      CreatorPageService()
          .fetchSetupStatus()
          .then((s) {
            final step = s['currentStep'] as String?;
            if (mounted && step != null && step != _creatorStep) {
              setState(() => _creatorStep = step);
            }
          })
          .catchError((_) {});
    });
  }

  @override
  void dispose() {
    AppConfigService.instance.couponsEnabled.removeListener(_reloadRewards);
    AuthApiService.savedChallengesVersion.removeListener(_reloadSaved);
    super.dispose();
  }

  /// A challenge was saved or unsaved elsewhere: refresh just the Saved tab.
  Future<void> _reloadSaved() async {
    final saved = await AuthApiService().fetchSavedChallenges(limit: 4);
    if (!mounted) return;
    setState(() {
      _savedChallenges = saved.map(normaliseChallenge).toList();
    });
    _cacheBundle();
  }

  void _cacheBundle() {
    ScreenCache.write(_kBundleCache, {
      'uid': _uid,
      'profile': _profile,
      'videos': _videos,
      'saved': _savedChallenges,
      'referral': _referral,
      'streak': _streak,
      'referralDetail': _referralStatsDetail,
      'rewards': _rewards,
    });
  }

  Future<void> _loadAll() async {
    // Only the first load (before we have a uid/profile) takes over the
    // whole screen with a spinner/error state; later refreshes (e.g. after
    // returning from EditProfileScreen) keep showing existing content.
    final isInitialLoad = _uid == null;
    if (isInitialLoad) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    _loadRanks();
    _loadBadges();
    try {
      final uid = await ApiClient().userId;
      final results = await Future.wait<dynamic>([
        AuthApiService().getProfile(),
        AuthApiService().fetchMyVideos(limit: 10),
        AuthApiService().fetchSavedChallenges(limit: 4),
        AuthApiService().fetchReferralStats(),
        AuthApiService().fetchStreak(),
        AuthApiService().fetchReferralStatsDetail(),
        RewardsService().fetchRewards(),
      ]);
      if (!mounted) return;
      // Keeps Settings' leaderboard toggle in sync without another /profile call.
      LeaderboardConsentService.instance.updateFromProfile(
        results[0] as Map<String, dynamic>?,
      );
      setState(() {
        _uid = uid;
        _profile = results[0] as Map<String, dynamic>? ?? {};
        FramesService.instance.rememberFromProfile(_profile);
        // /profile/videos excludes soft-deleted videos at the source now
        // (backend fix — see docs/backend-issues/002-*, resolved).
        _videos = (results[1] as List).cast<Map<String, dynamic>>();
        _savedChallenges =
            (results[2] as List)
                .cast<Map<String, dynamic>>()
                .map(normaliseChallenge)
                .toList();
        _referral = results[3] as Map<String, dynamic>?;
        _streak = results[4] as Map<String, dynamic>?;
        _referralStatsDetail = results[5] as Map<String, dynamic>?;
        _rewards = (results[6] as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
      _cacheBundle();
    } catch (e) {
      if (!mounted) return;
      if (isInitialLoad) {
        setState(() {
          _error = humanizeError(e);
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(humanizeError(e))));
      }
    }
  }

  // Separate from the bundle: an older backend without GET /leaderboard/me/ranks
  // must not take the whole profile down.
  Future<void> _loadRanks() async {
    final ranks = await RanksService().fetchMyRanks();
    if (!mounted) return;
    setState(() {
      if (ranks != null) _ranks = ranks;
      _ranksLoading = false;
    });
  }

  Future<void> _loadBadges() async {
    final badges = await BadgesService().fetchBadges();
    if (!mounted || badges == null) return;
    setState(() => _badges = badges);
  }

  Future<void> _reloadRewards() async {
    final rewards = await RewardsService().fetchRewards();
    if (mounted) {
      setState(() => _rewards = rewards);
      _cacheBundle();
    }
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  static Map<String, dynamic> _normaliseSubmission(Map<String, dynamic> s) {
    final submissionId = s['_id'] as String? ?? s['id'] as String? ?? '';
    // `challenge` may come back as a populated sub-document (like `creatorId`
    // does on /challenges — see normaliseChallenge in challenges_service.dart)
    // or as a flat id/title pair; guessed defensively, same pattern as
    // elsewhere in this file, since /profile/videos has no per-item schema
    // in Swagger beyond SuccessEnvelope.
    final challenge = s['challengeId'];
    final challengeMap = challenge is Map<String, dynamic> ? challenge : null;
    // /profile/videos returns the Video document itself — its top-level
    // `status` (active/inactive) is the video's own lifecycle, unrelated to
    // AI scoring. The scoring result is nested under `submission` (confirmed
    // live 2026-08-05: video status "active" + processingStatus "completed"
    // while submission.status was "scored"/verdict "INVALID"). Fall back to
    // `s` itself for a video with no submission yet (still pending).
    final submission = s['submission'] as Map<String, dynamic>? ?? s;
    return {
      // The Submission and Video are distinct backend documents — DELETE
      // /videos/{id} needs the Video's own id. Fall back to the submission
      // id if the API ever omits videoId (delete would then 404 loudly
      // rather than silently corrupt the wrong document).
      'videoId': s['videoId'] as String? ?? submissionId,
      'videoUrl': s['videoUrl'] as String? ?? '',
      'thumbnailUrl': s['thumbnailUrl'] as String? ?? '',
      // See VideosService.isMirroredVideo / ADR 026.
      'mirrored': VideosService.isMirroredVideo(s),
      // The Video document's own async-processing state (ADR 099) — a
      // "failed" video has nothing servable and the thumbnail widget uses
      // this to skip straight to an unavailable placeholder.
      'processingStatus': s['processingStatus'] as String?,
      'status': submissionStatusFromApi(submission),
      // `/profile/videos`'s nested `submission` object omits `auraPoints`
      // outright (confirmed live 2026-08-05) — per openapi.yaml, auraPoints
      // is defined as "Raw aiScore stored on the submission record", so
      // aiScore is the correct fallback, not an approximation.
      'auraPoints':
          (submission['auraPoints'] as num?)?.toInt() ??
          (submission['aiScore'] as num?)?.toInt() ??
          0,
      'aiScore': submission['aiScore'],
      'aiReason':
          submission['feedback'] as String? ??
          submission['improvementTip'] as String? ??
          submission['aiReason'] as String? ??
          '',
      'reviewedByAI': submission['reviewedByAI'] as bool? ?? true,
      'challengeId':
          challengeMap?['_id'] as String? ??
          (challenge is String ? challenge : null) ??
          '',
      'challengeTitle':
          challengeMap?['title'] as String? ??
          s['challengeTitle'] as String? ??
          '',
    };
  }

  // ── Header (option B "social style", client's pick 26 Nov 2026) ─────────────
  String get _displayName {
    final raw =
        (_profile['displayName'] as String? ?? '').isNotEmpty
            ? _profile['displayName'] as String
            : _profile['name'] as String? ?? '';
    return raw.isNotEmpty ? raw : 'User';
  }

  String get _handle =>
      _profile['profileName'] as String? ??
      _profile['username'] as String? ??
      '';

  String get _referralCode =>
      // GET /referrals's live response names this field `code`, not the
      // `referralCode` the OpenAPI spec documents — read both.
      _referral?['code'] as String? ??
      _referral?['referralCode'] as String? ??
      '';

  Future<void> _openEditProfile() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    if (!mounted) return;
    if (result is Map<String, dynamic>) {
      setState(() => _profile = {..._profile, ...result});
    }
    _loadAll();
  }

  void _shareProfile() {
    final code = _referralCode;
    AnalyticsService().logShare(
      contentType: code.isEmpty ? 'profile' : 'referral',
    );
    final link =
        code.isEmpty
            ? 'https://aura-app-efae1.web.app'
            : 'https://aura-app-efae1.web.app/ref/$code';
    final handle = _handle.isEmpty ? '' : ' (@$_handle)';
    Share.share(
      '✦ Come farm aura with me$handle on Aura Arena — play ${arcadeListedGames.length} games in the Aura Arcade, copy viral challenges, get scored by AI, win real rewards.\n\n'
      '${code.isEmpty ? '' : 'Use my code: $code\n\n'}'
      '👉 $link',
      sharePositionOrigin: shareOrigin(context),
    );
  }

  Future<void> _showSheet(Widget Function(BuildContext) builder) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF100A20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  builder(ctx),
                ],
              ),
            ),
          ),
    );
  }

  // ── Tabs: Videos | Saved | Cards ────────────────────────────────────────────
  Widget _buildTabBar() {
    Widget tab(int i, IconData icon, String label) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          key: Key('profile-tab-${label.toLowerCase()}'),
          onTap: () => setState(() => _tab = i),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color:
                      on
                          ? const Color(0xFFB77CF0)
                          : Colors.white.withValues(alpha: 0.08),
                  width: on ? 2 : 1,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: on ? Colors.white : AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: on ? Colors.white : AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab(0, Icons.grid_view_rounded, 'Videos'),
        tab(1, Icons.bookmark_rounded, 'Saved'),
        tab(2, Icons.style_rounded, 'Cards'),
      ],
    );
  }

  Widget _emptyNote(String title, String subtitle) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ── Ranks tab (B3) ───────────────────────────────────────────────────────────
  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.textMuted,
        fontSize: 11,
        letterSpacing: 1.6,
      ),
    ),
  );

  Widget _rankRow({
    required Key key,
    required int? rank,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final color = switch (rank) {
      1 => const Color(0xFF4ADE80),
      2 || 3 => _gold,
      _ => Colors.white,
    };
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: Text(
                rank == null ? '–' : '#$rank',
                style: TextStyle(
                  fontFamily: 'ClashDisplay',
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                  wordSpacing: 4.4,
                  color: color,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Colors.white24,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  static String _regionLine(RankEntry r) {
    final rank = r.rank;
    final total = r.total;
    final of =
        total == null
            ? ''
            : ' · of ${_fmtStatic(total)} farmer${total == 1 ? '' : 's'}';
    if (rank == null) return 'not ranked yet — go farm some aura ✦';
    if (rank == 1) return "you're the GOAT here 🐐$of";
    if (rank <= 3) return 'on the podium, no cap 🔥$of';
    return 'lock in — climb the board$of';
  }

  static String _fmtStatic(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  /// Opens Aura Farmers on the board for that row (global / country / city).
  void _openAuraFarmers([String scope = 'global']) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => LeaderboardScreen(initialScope: scope)),
  );

  /// "88 · #2": the video's score and your rank on that challenge, when known.
  String _videoBadge(Map<String, dynamic> data, int auraPoints) {
    final id = data['challengeId'] as String?;
    final rank =
        _ranks?.challenges
            .where((c) => c.challengeId == id)
            .map((c) => c.rank)
            .firstOrNull;
    final score = (data['aiScore'] as num?)?.toInt() ?? auraPoints;
    return rank == null ? '+$auraPoints' : '$score · #$rank';
  }

  /// "See All": every rank on its own page.
  void _openAllRanks(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => Scaffold(
              backgroundColor: _bg,
              appBar: AppBar(
                backgroundColor: _bg,
                foregroundColor: Colors.white,
                elevation: 0,
                title: const Text(
                  'Your ranks 🏆',
                  style: TextStyle(
                    fontFamily: 'ClashDisplay',
                    fontWeight: FontWeight.w600,
                    fontSize: 20,
                    wordSpacing: 4.4,
                  ),
                ),
              ),
              body: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [_buildRanksTab(context)],
              ),
            ),
      ),
    );
  }

  Widget _buildRanksTab(BuildContext context) {
    final ranks = _ranks;
    if (ranks == null && _ranksLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(color: _accent, strokeWidth: 2),
          ),
        ),
      );
    }
    if (ranks == null || ranks.isEmpty) {
      return _emptyNote(
        'No ranks yet',
        'Take a challenge and start farming aura ✦ — your Global, country, city and challenge ranks show up here.',
      );
    }
    final regions = [
      if (ranks.global != null) ('global', ranks.global!),
      if (ranks.country != null) ('country', ranks.country!),
      if (ranks.city != null) ('city', ranks.city!),
    ].._sortRegionsBestFirst();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (regions.isNotEmpty) ...[
          _sectionLabel('REGION'),
          for (final (key, r) in regions)
            _rankRow(
              key: Key('rank-region-$key'),
              rank: r.rank,
              title: r.name,
              subtitle: _regionLine(r),
              onTap: () => _openAuraFarmers(key),
            ),
        ],
        const SizedBox(height: 6),
        _sectionLabel('CHALLENGES'),
        if (ranks.challenges.isEmpty)
          _emptyNote(
            'No challenge ranks yet',
            'Post your first take and see where you land 👀',
          )
        else
          for (final c in ranks.challenges)
            _rankRow(
              key: Key('rank-challenge-${c.challengeId}'),
              rank: c.rank,
              title: c.title,
              subtitle: [
                if (c.bestScore != null) 'best ${c.bestScore}',
                if (c.total != null) 'of ${_fmtStatic(c.total!)}',
                if (c.rank == 1) 'GOAT 🐐',
              ].join(' · '),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => ChallengeLeaderboardScreen(
                            challengeId: c.challengeId,
                            challengeTitle: c.title,
                          ),
                    ),
                  ),
            ),
      ],
    );
  }

  // ── Aura points card ─────────────────────────────────────────────────────────
  Widget _buildAuraPointsCard(
    int points,
    int level,
    String? tierName,
    Map<String, dynamic>? levelProgressData,
  ) {
    final tier = auraTierForName(tierName, level: level);
    // Server-computed (GET /profile#levelProgress) — never derive this from a
    // hardcoded step locally, the level.aura_step App Setting is admin-tunable.
    // Falls back to an empty ring (not a guess) if an older cached profile
    // response predates this field.
    final pct = ((levelProgressData?['pct'] as num?) ?? 0).toDouble().clamp(
      0.0,
      1.0,
    );
    final auraToNextLevel =
        (levelProgressData?['auraToNextLevel'] as num?)?.toInt();

    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _accent.withValues(alpha: 0.35), width: 1),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/level analysis banner.png',
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'YOUR AURA POINTS',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.diamond,
                                color: Color(0xFFD4A8FF),
                                size: 28,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _fmt(points),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 44,
                                  fontWeight: FontWeight.bold,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      height: 80,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // The circle's own edge IS the progress bar — how much of
                          // the current level's Aura the user has earned so far.
                          // Always the app's own accent purple, not tier.color: the
                          // Rookie tier's color (a flat mid-grey) made the ring nearly
                          // invisible against this card's dark background even when
                          // pct was computed correctly — the ring read as "broken"
                          // when it was really just a contrast problem. The inner
                          // badge below still uses tier.color for its glow/gradient
                          // and tier-name text, so tiers stay visually distinct there.
                          SizedBox(
                            width: 80,
                            height: 80,
                            child: CircularProgressIndicator(
                              key: const Key('levelProgressRing'),
                              value: pct,
                              strokeWidth: 4.5,
                              backgroundColor: _accent.withValues(alpha: 0.20),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                _accent,
                              ),
                            ),
                          ),
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  tier.color.withValues(alpha: 0.35),
                                  tier.color.withValues(alpha: 0.08),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: tier.color.withValues(alpha: 0.35),
                                  blurRadius: 14,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'LEVEL',
                                  style: AppTextStyles.eyebrow.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                Text(
                                  '$level',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    height: 1.0,
                                  ),
                                ),
                                Text(
                                  tier.name,
                                  style: TextStyle(
                                    color: tier.color,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (auraToNextLevel != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    auraToNextLevel > 0
                        ? '$auraToNextLevel Aura to Level ${level + 1}'
                        : 'Ready to level up!',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Streak card ───────────────────────────────────────────────────────────────
  // Feature disabled for now (product decision) — the call site above is
  // skipped rather than this method deleted, since fetchStreak() and the
  // underlying data are still wanted for a later re-enable.
  // ignore: unused_element
  Widget _buildStreakCard() {
    if (_streak == null) return const SizedBox.shrink();
    final current = (_streak!['currentStreak'] as num?)?.toInt() ?? 0;
    final longest = (_streak!['longestStreak'] as num?)?.toInt() ?? 0;
    final completed = (_streak!['completedStreaks'] as num?)?.toInt() ?? 0;

    // Streaks run in 7-day cycles (completing one grants the bonus), so show
    // progress toward 7 — "0/7" when the streak has lapsed.
    final dayOfCycle = current > 7 ? 7 : current;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFF6B35).withValues(alpha: 0.40),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Text('🔥', style: TextStyle(fontSize: 24)),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DAILY STREAK',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$dayOfCycle/7 days',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Best: $longest',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Completed: $completed',
                style: const TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showReferralsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF100A20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _ReferralsSheet(),
    );
  }

  // ── My Videos grid ────────────────────────────────────────────────────────────
  Widget _buildMyVideosSection(BuildContext context) {
    final normalised = _videos.map(_normaliseSubmission).toList();
    final preview = normalised.take(9).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_videos.length > 9)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SeeAllLink(
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AllVideosScreen(),
                      ),
                    ),
              ),
            ),
          ),
        if (preview.isEmpty)
          _emptyNote(
            'No videos yet',
            'Take a challenge and post your first W ✦',
          )
        else
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
            childAspectRatio: 0.72,
            children: List.generate(preview.length, (i) {
              final data = preview[i];
              final videoUrl = data['videoUrl'] as String;
              final thumbnailUrl = data['thumbnailUrl'] as String;
              final processingStatus = data['processingStatus'] as String?;
              final status = data['status'] as String;
              final auraPoints = data['auraPoints'] as int;
              final aiScore = data['aiScore'];
              final aiReason = data['aiReason'] as String;
              final reviewedByAI = data['reviewedByAI'] as bool;
              final videoId = data['videoId'] as String;
              final mirrored = data['mirrored'] as bool? ?? false;

              final statusColor = _statusColor(status);
              final statusLabel = _statusLabel(status);

              return GestureDetector(
                onTap: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => UserVideoDetailScreen(
                            videoNumber: i + 1,
                            challengeTitle:
                                (data['challengeTitle'] as String?) ?? '',
                            auraPoints: auraPoints,
                            videoUrl: videoUrl,
                            status: status,
                            aiScore: aiScore,
                            aiReason: aiReason,
                            reviewedByAI: reviewedByAI,
                            videoId: videoId,
                            mirrored: mirrored,
                          ),
                    ),
                  );
                  if (result == 'deleted') _loadAll();
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoThumbnailWidget(
                        videoUrl: videoUrl,
                        thumbnailUrl: thumbnailUrl,
                        processingStatus: processingStatus,
                        fit: BoxFit.cover,
                        mirrored: mirrored,
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (status == 'approved')
                        Positioned(
                          bottom: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.diamond,
                                  color: Color(0xFFD4A8FF),
                                  size: 10,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  _videoBadge(data, auraPoints),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'ai_error':
        return Colors.orange;
      default:
        return _accent;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      case 'ai_error':
        return 'Review';
      default:
        return 'Scoring...';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        backgroundColor: _bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  color: Colors.white38,
                  size: 40,
                ),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _loadAll,
                  style: ElevatedButton.styleFrom(backgroundColor: _accent),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_loading || _uid == null) {
      return const Scaffold(backgroundColor: _bg, body: ScreenSkeleton());
    }

    final serverRewards =
        (_profile['auraPoints'] as num?)?.toInt() ??
        (_profile['totalRewards'] as num?)?.toInt() ??
        0;
    // Server-authoritative — the backend now debits Aura on video delete
    // itself, so the raw balance is already correct (no client offset).
    final totalRewards = serverRewards;
    // Server-computed and authoritative — do not recompute locally.
    final level = (_profile['level'] as num?)?.toInt() ?? 1;
    final tierName = _profile['tier'] as String?;
    final levelProgressData =
        _profile['levelProgress'] as Map<String, dynamic>?;
    final tier = auraTierForName(tierName, level: level);

    return Scaffold(
      backgroundColor: _bg,
      // Inside MainShell the shell owns the one shared bottom nav, and there
      // is no route underneath this screen to pop back to.
      bottomNavigationBar:
          widget.embeddedInShell
              ? null
              : const AppBottomNav(activeTab: AppNavTab.profile),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: _accent,
          // Pull to refresh also re-checks the creator application (an admin may have decided).
          onRefresh: () {
            _refreshCreatorStatus();
            return _loadAll();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (!widget.embeddedInShell)
                      IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                    Expanded(
                      child: Text(
                        _handle.isEmpty ? _displayName : '@$_handle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'ClashDisplay',
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          wordSpacing: 4.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    _headerPill(
                      key: const Key('profile-share'),
                      icon: Icons.ios_share_rounded,
                      label: 'Share',
                      onTap: _shareProfile,
                    ),
                    const SizedBox(width: 6),
                    _headerPill(
                      key: const Key('profile-edit'),
                      icon: Icons.edit_rounded,
                      label: 'Edit',
                      onTap: _openEditProfile,
                    ),
                    IconButton(
                      key: const Key('profile-settings'),
                      tooltip: 'Settings',
                      icon: const Icon(
                        Icons.settings_outlined,
                        color: Colors.white,
                        size: 22,
                      ),
                      onPressed:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          ),
                    ),
                  ],
                ),
                _buildGalaxy(context),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    _displayName,
                    style: const TextStyle(
                      fontFamily: 'ClashDisplay',
                      fontWeight: FontWeight.w600,
                      fontSize: 22,
                      wordSpacing: 4.8,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (_cityName.isNotEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      // A location icon, not the 📍 pin (client, 30 Nov 2026).
                      child: Row(
                        key: const Key('profile-city'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            _cityName,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                _buildLevelCard(
                  totalRewards,
                  level,
                  tier,
                  levelProgressData,
                  onTap:
                      () => _showSheet(
                        (_) => _buildAuraPointsCard(
                          totalRewards,
                          level,
                          tierName,
                          levelProgressData,
                        ),
                      ),
                ),
                ..._buildBadgesSection(context),
                ..._buildChristmasSection(level, totalRewards),
                if (_referralCode.isNotEmpty) ...[
                  _sectionTitle(
                    'Invite your squad 🤝',
                    trailing: '+$_perFriendAura Aura each',
                  ),
                  InviteSquadCard(
                    code: _referralCode,
                    perFriend: _perFriendAura,
                    joined: _friendsJoined,
                    earned: _referralAuraEarned,
                    onInvite: _shareProfile,
                    onViewFriends: () => _showReferralsSheet(context),
                  ),
                ],
                ..._buildCreatorSection(context),
                ..._buildRewardsSection(context),
                const SizedBox(height: 10),
                _buildTabBar(),
                const SizedBox(height: 12),
                if (_tab == 0)
                  _buildMyVideosSection(context)
                else if (_tab == 1)
                  _buildSavedTab()
                else
                  _buildCardsTab(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── G1 "Your galaxy" profile (client, 30 Nov 2026) ─────────────────────────

  String get _cityName =>
      (_profile['city'] as Map<String, dynamic>?)?['name'] as String? ?? '';

  int get _perFriendAura =>
      (_referralStatsDetail?['auraPerReferral'] as num?)?.toInt() ?? 50;
  int get _friendsJoined =>
      (_referralStatsDetail?['usedCount'] as num?)?.toInt() ??
      (_referral?['usedCount'] as num?)?.toInt() ??
      0;
  int get _referralAuraEarned =>
      (_referralStatsDetail?['totalAuraEarned'] as num?)?.toInt() ??
      _friendsJoined * _perFriendAura;

  Widget _headerPill({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: galaxyLilac.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Your ranks as planets: Global, country, city, then your two most recent
  /// challenge ranks. Better rank = closer orbit.
  List<GalaxyPlanet> get _planets {
    final ranks = _ranks;
    if (ranks == null) return const [];
    final regions = [
      if (ranks.global != null) ('global', ranks.global!),
      if (ranks.country != null) ('country', ranks.country!),
      if (ranks.city != null) ('city', ranks.city!),
    ];
    return [
      for (final (scope, r) in regions)
        if (r.rank != null)
          GalaxyPlanet(
            key: 'region-$scope',
            label: r.name,
            rank: r.rank,
            onTap: () => _openAuraFarmers(scope),
          ),
      for (final c in ranks.challenges.where((c) => c.rank != null).take(2))
        GalaxyPlanet(
          key: 'challenge-${c.challengeId}',
          label: c.title,
          rank: c.rank,
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => ChallengeLeaderboardScreen(
                        challengeId: c.challengeId,
                        challengeTitle: c.title,
                      ),
                ),
              ),
        ),
    ];
  }

  Widget _buildGalaxy(BuildContext context) {
    final photoUrl =
        (_profile['avatar'] as String? ?? '').isNotEmpty
            ? _profile['avatar'] as String
            : _profile['profileImageUrl'] as String? ?? '';
    final planets = _planets;
    return Column(
      children: [
        ProfileGalaxy(
          key: const Key('profile-galaxy'),
          planets: planets,
          avatar: GestureDetector(
            key: const Key('profile-avatar'),
            onTap: _openEditProfile,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              // The Christmas frame they wear (ADR 049), drawn around the photo.
              child: ValueListenableBuilder<String?>(
                valueListenable: FramesService.instance.myFrame,
                builder: (context, frame, avatar) => FramedAvatar(size: 64, frame: frame, child: avatar!),
                child: AvatarWidget(
                  photoUrl: photoUrl,
                  fallbackText: _displayName[0].toUpperCase(),
                  radius: 32,
                  backgroundColor: _accent.withValues(alpha: 0.3),
                  textStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
        // Client, 30 Nov 2026: no "each planet is one of your ranks" line;
        // tapping a planet explains itself. "See all" is the shared link.
        if (planets.isEmpty)
          Padding(
            key: const Key('profile-galaxy-legend'),
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              _ranksLoading
                  ? ' '
                  : 'Take a challenge to put your first planet in orbit ✦',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          )
        else
          Center(
            child: SeeAllLink(
              key: const Key('profile-ranks-see-all'),
              onTap: () => _openAllRanks(context),
              count: planets.length,
            ),
          ),
      ],
    );
  }

  Widget _buildLevelCard(
    int totalRewards,
    int level,
    AuraTier tier,
    Map<String, dynamic>? levelProgressData, {
    required VoidCallback onTap,
  }) {
    final pct = ((levelProgressData?['pct'] as num?) ?? 0).toDouble().clamp(
      0.0,
      1.0,
    );
    final toNext = (levelProgressData?['auraToNextLevel'] as num?)?.toInt();
    return GestureDetector(
      key: const Key('profile-level-card'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: galaxyLilac.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Level $level',
                  style: const TextStyle(
                    fontFamily: 'ClashDisplay',
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                    wordSpacing: 3.7,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: const Key('profile-tier-chip'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: galaxyLilac.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    tier.name,
                    style: const TextStyle(
                      color: galaxyLilac,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  _fmt(totalRewards),
                  key: const Key('profile-aura'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  ' Aura',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    Container(color: Colors.white.withValues(alpha: 0.08)),
                    FractionallySizedBox(
                      widthFactor: pct,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [galaxyMagenta, galaxyBlue],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  toNext == null
                      ? 'Tap to see every level'
                      : 'Level ${level + 1} at ${_fmt(totalRewards + toNext)}',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                if (toNext != null)
                  Text(
                    toNext > 0 ? '$toNext Aura to go 🔥' : 'Level up ready! ✦',
                    key: const Key('profile-aura-to-next'),
                    style: const TextStyle(
                      color: galaxyLilac,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(
    String title, {
    String? trailing,
    VoidCallback? onTrailingTap,
    Key? trailingKey,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'ClashDisplay',
                fontWeight: FontWeight.w600,
                fontSize: 17,
                wordSpacing: 3.7,
                color: Colors.white,
              ),
            ),
          ),
          if (trailing != null)
            GestureDetector(
              key: trailingKey,
              onTap: onTrailingTap,
              child: Text(
                trailing,
                style: const TextStyle(
                  color: galaxyLilac,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
    child: Text(
      text,
      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
    ),
  );

  /// Christmas edition (ADR 049): the frames picker while the season is on, and a flex card
  /// of the profile any time.
  List<Widget> _buildChristmasSection(int level, int totalRewards) => [
    ValueListenableBuilder<SeasonConfig>(
      valueListenable: SeasonService.instance.config,
      builder: (context, season, _) {
        if (!season.active) return const SizedBox.shrink();
        return Column(
          key: const Key('profile-christmas-frames'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle('Christmas frames 🎄', trailing: 'Unlocked by the 12 Days'),
            const FramesPicker(palette: PopPalette.dark),
          ],
        );
      },
    ),
    Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        key: const Key('profile-flex'),
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          side: BorderSide(color: galaxyLilac.withValues(alpha: .4)),
          minimumSize: const Size.fromHeight(46),
        ),
        onPressed: () => showMyFlexCard(
          context,
          kind: FlexKind.profile,
          headline: 'Level $level',
          detail: '$totalRewards Aura farmed',
        ),
        icon: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
        label: const Text('Flex your profile', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
    ),
  ];

  List<Widget> _buildBadgesSection(BuildContext context) {
    final badges = _badges;
    if (badges == null || badges.isEmpty) return const [];
    final earned = badges.where((b) => b.unlocked).length;
    final preview = previewBadges(badges);
    return [
      _sectionTitle(
        'Badges 🏅',
        trailing: '$earned of ${badges.length} · See all ›',
        trailingKey: const Key('profile-badges-see-all'),
        onTrailingTap: () => showAllBadgesSheet(context, badges, auraPerFriend: _perFriendAura),
      ),
      _hint('Hit a goal to earn a badge — each one gives you bonus Aura.'),
      GestureDetector(
        onTap: () => showAllBadgesSheet(context, badges, auraPerFriend: _perFriendAura),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final b in preview) Expanded(child: BadgeHex(badge: b)),
            for (var i = preview.length; i < 4; i++)
              const Expanded(child: SizedBox()),
          ],
        ),
      ),
    ];
  }

  /// Creator Tools for creators; for players the application, with its status.
  (String, VoidCallback) _creatorAction(BuildContext context) {
    if (_isCreator) {
      return (
        'Open Creator Tools ›',
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreatorActivityScreen()),
        ),
      );
    }
    return (
      switch (_creatorStep) {
        'PENDING_REVIEW' => 'In review ⏳',
        'CHANGES_REQUESTED' => 'Fix & resend ›',
        'REJECTED' => 'Re-apply ›',
        _ => 'Go creator ›',
      },
      () async {
        AnalyticsService().logAuraCreatorJoinClick('profile_banner');
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateCreatorProfileScreen()),
        );
        // This tab stays mounted in the shell, so it won't re-init on return.
        _refreshCreatorStatus();
      },
    );
  }

  List<Widget> _buildCreatorSection(BuildContext context) {
    final (label, onTap) = _creatorAction(context);
    return [
      _sectionTitle(
        'Creator 🎬',
        trailing: label,
        trailingKey: const Key('profile-creator'),
        onTrailingTap: onTap,
      ),
      GestureDetector(
        onTap: onTap,
        child: _hint(
          _isCreator
              ? 'Your challenges, entries and insights live here.'
              : 'Make your own challenges for others to farm aura on.',
        ),
      ),
    ];
  }

  List<Widget> _buildRewardsSection(BuildContext context) {
    final claimable =
        _rewards
            .where(
              (r) =>
                  r['rewardType'] == 'coupon_code' && r['status'] == 'active',
            )
            .length;
    return [
      // Coupons switched off by an admin (ADR 119): the coupon wallet is hidden.
      ValueListenableBuilder<bool>(
        valueListenable: AppConfigService.instance.couponsEnabled,
        builder: (context, on, _) {
          if (!on) return const SizedBox.shrink();
          Future<void> open() async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RewardsScreen()),
            );
            await _reloadRewards();
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                'Rewards 🎁',
                trailing: claimable > 0 ? '$claimable to claim ›' : 'Open ›',
                trailingKey: const Key('profile-rewards'),
                onTrailingTap: open,
              ),
              GestureDetector(
                onTap: open,
                child: _hint('Coupons, bonuses and prizes you have won.'),
              ),
            ],
          );
        },
      ),
    ];
  }

  Widget _buildSavedTab() {
    if (_savedChallenges.isEmpty) {
      return _emptyNote(
        'Nothing saved yet',
        'Tap 🔖 on any challenge to keep it for later.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SavedChallengesGrid(challenges: _savedChallenges),
        Center(
          child: SeeAllLink(
            key: const Key('profile-saved-see-all'),
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SavedChallengesScreen(),
                  ),
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildCardsTab() {
    // One flex card per approved challenge completion, not the account-wide
    // unlock badges from /profile/achievements (that endpoint's shape doesn't
    // even carry a challenge to share).
    final cards =
        _videos
            .map(_normaliseSubmission)
            .where((v) => v['status'] == 'approved')
            .toList();
    if (cards.isEmpty) {
      return _emptyNote(
        'No cards yet',
        'Score on a challenge to unlock your first flex card — then flex it everywhere 💅',
      );
    }
    return _AchievementCardsSection(cards: cards, username: _handle);
  }
}

// ── Saved Challenges grid ─────────────────────────────────────────────────────

class _SavedChallengesGrid extends StatelessWidget {
  final List<Map<String, dynamic>> challenges;
  const _SavedChallengesGrid({required this.challenges});

  @override
  Widget build(BuildContext context) {
    if (challenges.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Saved Challenges',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            SeeAllLink(
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SavedChallengesScreen(),
                    ),
                  ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.85,
          children:
              challenges.map((c) {
                final videoUrl = c['videoUrl'] as String? ?? '';
                final thumbnailUrl = c['thumbnailUrl'] as String?;
                final processingStatus = c['processingStatus'] as String?;
                final title = c['title'] as String? ?? '';
                final id = c['id'] as String? ?? c['_id'] as String? ?? '';
                return GestureDetector(
                  key: Key('saved-tile-$id'),
                  onTap: id.isEmpty
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChallengeDetail(
                                source: 'saved',
                                title: title,
                                instructions:
                                    c['instructions'] as String? ?? '',
                                videoUrl: videoUrl,
                                challengeId: id,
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
                        processingStatus: processingStatus,
                        fit: BoxFit.cover,
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.78),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                );
              }).toList(),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

// ── Referrals sheet ───────────────────────────────────────────────────────────

class _ReferralsSheet extends StatefulWidget {
  const _ReferralsSheet();

  @override
  State<_ReferralsSheet> createState() => _ReferralsSheetState();
}

class _ReferralsSheetState extends State<_ReferralsSheet> {
  List<Map<String, dynamic>> _referrals = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await AuthApiService().fetchReferralsList();
    if (!mounted) return;
    setState(() {
      _referrals = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.90,
      builder:
          (_, ctrl) => Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Referred Users',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child:
                    _loading
                        ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF7B2CBF),
                          ),
                        )
                        : _referrals.isEmpty
                        ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.people_outline_rounded,
                                color: Colors.white24,
                                size: 44,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'No referrals yet',
                                style: TextStyle(
                                  color: AppColors.textFaint,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Share your code to invite friends',
                                style: TextStyle(
                                  color: Colors.white24,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        )
                        : ListView.builder(
                          controller: ctrl,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                          itemCount: _referrals.length,
                          itemBuilder: (context, i) {
                            final r = _referrals[i];
                            final name =
                                r['displayName'] as String? ??
                                r['name'] as String? ??
                                'User';
                            final username = r['username'] as String? ?? '';
                            final avatar = r['avatar'] as String? ?? '';
                            final aura =
                                (r['auraAwarded'] as num? ??
                                        r['auraPoints'] as num?)
                                    ?.toInt();
                            final joinedRaw =
                                r['joinDate'] as String? ??
                                r['createdAt'] as String?;
                            String joined = '';
                            if (joinedRaw != null) {
                              try {
                                final dt = DateTime.parse(joinedRaw).toLocal();
                                joined = '${dt.day}/${dt.month}/${dt.year}';
                              } catch (_) {}
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D0D1A),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: Row(
                                children: [
                                  AvatarWidget(
                                    photoUrl: avatar,
                                    fallbackText:
                                        name.isNotEmpty
                                            ? name[0].toUpperCase()
                                            : 'U',
                                    radius: 20,
                                    backgroundColor: const Color(
                                      0xFF7B2CBF,
                                    ).withValues(alpha: 0.20),
                                    textStyle: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (username.isNotEmpty)
                                          Text(
                                            '@$username',
                                            style: const TextStyle(
                                              color: AppColors.textFaint,
                                              fontSize: 11,
                                            ),
                                          ),
                                        if (joined.isNotEmpty)
                                          Text(
                                            'Joined $joined',
                                            style: const TextStyle(
                                              color: Colors.white24,
                                              fontSize: 10,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (aura != null)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.diamond,
                                          color: Color(0xFFD4A8FF),
                                          size: 12,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '+$aura',
                                          style: const TextStyle(
                                            color: Color(0xFFD4A8FF),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
              ),
            ],
          ),
    );
  }
}

extension on List<(String, RankEntry)> {
  /// Best rank first, unranked last; ties keep Global → country → city.
  void _sortRegionsBestFirst() {
    const order = {'global': 0, 'country': 1, 'city': 2};
    sort((a, b) {
      final byRank = (a.$2.rank ?? 1 << 30).compareTo(b.$2.rank ?? 1 << 30);
      return byRank != 0 ? byRank : order[a.$1]!.compareTo(order[b.$1]!);
    });
  }
}
