import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/services/challenge_analytics_service.dart';
import '../../../core/services/creator_economy_service.dart';
import '../../../core/utils/share_origin.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../challenges/widgets/achievement_card.dart' show kChallengeBaseUrl;
import '../open_create_challenge.dart';
import '../widgets/create_challenge_fab.dart';

// Founding 1,000 (client brief, 2 Dec 2026; backend ADR 158 + 162; design K1):
// the first 1,000 creators to get 5 approved challenges to 100 valid players
// each become numbered Founding Creators. This screen shows how far along the
// creator is — what's done, which challenges still need players (with a Share
// button), what's left to add — and the rewards, so they stay motivated.

const _bg = Color(0xFF080810);
const _card = Color(0xFF12101E);
const _muted = Color(0xFF9A94B8);
const _lilac = Color(0xFFC4A6FF);
const _gold = Color(0xFFF5C451);
const _orange = Color(0xFFFF9F43);
const _green = Color(0xFF4ADE80);
const _magenta = Color(0xFFB62FD6);
const _blue = Color(0xFF2F7BFF);

class FounderCreatorScreen extends StatefulWidget {
  const FounderCreatorScreen({super.key});

  @override
  State<FounderCreatorScreen> createState() => _FounderCreatorScreenState();
}

class _FounderCreatorScreenState extends State<FounderCreatorScreen> {
  FounderStatus? _status;
  bool _failed = false;

  /// A founder's Spotlights (backend ADR 181); loaded only for founders.
  MySpotlights? _spotlights;
  String? _spotlighting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final s = await CreatorEconomyService().fetchFounder();
      if (mounted) setState(() => _status = s);
      if (s.isFounder) {
        try {
          final sp = await CreatorEconomyService().fetchMySpotlights();
          if (mounted) setState(() => _spotlights = sp);
        } catch (_) {
          // The Spotlight buttons stay hidden; the rest of the screen still works.
        }
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  static String _x(num m) => m % 1 == 0 ? '${m.toInt()}' : m.toStringAsFixed(1);

  bool _canQualify(FounderStatus s) =>
      s.enabled && !s.isFounder && s.joinedInTime;

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      backgroundColor: _bg,
      // The shared create button (client, 2 Dec 2026), bottom right, while
      // there's a milestone to finish.
      floatingActionButton:
          s != null && _canQualify(s)
              ? CreateChallengeFab(onCreated: _load)
              : null,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const Text(
                    'Founding 1,000',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'ClashDisplay',
                      wordSpacing: 5,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child:
                  _failed
                      ? Center(
                        child: TextButton(
                          key: const Key('founder-retry'),
                          onPressed: _load,
                          child: const Text(
                            "Couldn't load — tap to try again",
                            style: TextStyle(color: _muted),
                          ),
                        ),
                      )
                      : s == null
                      ? const Center(
                        child: CircularProgressIndicator(color: _gold),
                      )
                      : RefreshIndicator(
                        color: _gold,
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                          children: _body(s),
                        ),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(FounderStatus s) {
    if (!s.enabled) {
      return [
        _plainHero(
          'Founding 1,000 is paused',
          'Check back soon — the crown is coming back 👑',
        ),
      ];
    }
    if (s.isFounder) {
      final ends = s.multiplierEndsAt;
      return [
        _plainHero(
          "You're Founding Creator${s.founderNumber == null ? '' : ' #${s.founderNumber}'} 👑",
          ends == null
              ? 'Every Aura you earn as a creator counts ×${_x(s.multiplier)}. Main character energy.'
              : ends.isAfter(DateTime.now())
              ? 'Every Aura you earn as a creator counts ×${_x(s.multiplier)} until ${_date(ends)}. Main character energy.'
              : 'Your ×${_x(s.multiplier)} year is done — the badge is yours forever 🏅',
          key: const Key('founder-earned'),
        ),
        const SizedBox(height: 18),
        _label('Your rewards'),
        _perkReel(s, unlocked: true),
        if (s.challenges.isNotEmpty) ...[
          _label(_spotlightLabel(s)),
          for (final c in s.challenges) _spotlightRow(c),
        ],
      ];
    }
    if (!s.joinedInTime) {
      return [
        _plainHero(
          'All 1,000 spots are taken',
          'The Founding 1,000 is complete — keep farming, the Top Creators board is still yours to win 🏆',
          key: const Key('founder-full'),
        ),
      ];
    }
    final focus = s.needPlayers;
    final done = s.completed;
    return [
      _progressHero(s),
      if (focus.isNotEmpty || s.challengesToAdd > 0)
        _label('Focus on these · need ${s.minPlayersPerChallenge} players'),
      for (final c in focus) _focusRow(s, c),
      if (s.challengesToAdd > 0) _addRow(s),
      if (s.inReviewChallenges > 0)
        Padding(
          padding: const EdgeInsets.only(top: 2, left: 4),
          child: Text(
            '⏳ ${s.inReviewChallenges} more in review — they count once approved',
            key: const Key('founder-in-review'),
            style: const TextStyle(color: _muted, fontSize: 11.5),
          ),
        ),
      if (done.isNotEmpty) ...[_label('Completed ✓'), _completedChips(done)],
      _label("You'll unlock"),
      _perkReel(s, unlocked: false),
      const SizedBox(height: 10),
      Text(
        'Only approved challenges and valid players count. The first ${_n(s.maxCreators)} creators to finish become Founding Creators.',
        style: const TextStyle(color: _muted, fontSize: 11),
      ),
    ];
  }

  // ─── Hero ──────────────────────────────────────────────────────────────────

  Widget _progressHero(FounderStatus s) {
    final total = s.minChallenges;
    final green = s.qualifyingChallenges.clamp(0, total);
    final yellow = (s.challenges.length - s.qualifyingChallenges).clamp(
      0,
      total - green,
    );
    return Container(
      key: const Key('founder-progress'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF3A2A5C)),
        gradient: const RadialGradient(
          center: Alignment.topLeft,
          radius: 1.6,
          colors: [Color(0xFF4A1A66), Color(0xFF152A66), Color(0xFF0E1430)],
          stops: [0, 0.6, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FOUNDING 1,000',
                      style: TextStyle(
                        color: _gold,
                        fontSize: 10,
                        letterSpacing: 2.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.qualifyingChallenges} of $total complete',
                      key: const Key('founder-complete-count'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'ClashDisplay',
                        fontWeight: FontWeight.w600,
                        fontSize: 24,
                        wordSpacing: 4,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                key: const Key('founder-spots'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: _gold.withValues(alpha: 0.16),
                ),
                child: Text(
                  '${s.spotsLeft} spots left',
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            key: const Key('founder-segments'),
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color:
                          i < green
                              ? _green
                              : (i < green + yellow
                                  ? null
                                  : Colors.white.withValues(alpha: 0.12)),
                      gradient:
                          i >= green && i < green + yellow
                              ? const LinearGradient(colors: [_gold, _orange])
                              : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legend(_green, '${s.minPlayersPerChallenge}+ players'),
              _legend(_gold, 'needs players'),
              _legend(Colors.white.withValues(alpha: 0.25), 'not added'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${s.challenges.length} uploaded · ${s.totalPlayers} participants',
            key: const Key('founder-totals'),
            style: const TextStyle(color: Color(0xFFD9D3F2), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color c, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c),
      ),
      const SizedBox(width: 5),
      Text(text, style: const TextStyle(color: _muted, fontSize: 10.5)),
    ],
  );

  Widget _plainHero(String title, String line, {Key? key}) => Container(
    key: key,
    padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _gold.withValues(alpha: 0.55)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          _gold.withValues(alpha: 0.22),
          const Color(0xFF7B2CBF).withValues(alpha: 0.18),
          _card,
        ],
      ),
    ),
    child: Column(
      children: [
        const Text('👑', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _gold,
            fontFamily: 'ClashDisplay',
            fontWeight: FontWeight.w600,
            fontSize: 20,
            wordSpacing: 4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          line,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFF3E6C4), fontSize: 12.5),
        ),
      ],
    ),
  );

  // ─── Challenges ────────────────────────────────────────────────────────────

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 20, 2, 9),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: _muted,
        fontSize: 10.5,
        letterSpacing: 1.4,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _thumb(String? url, {double size = 44}) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5B3A8F), Color(0xFF1D1440)],
        ),
      ),
      child:
          url == null || url.isEmpty
              ? const Center(
                child: Text('✦', style: TextStyle(color: _lilac, fontSize: 18)),
              )
              : AppNetworkImage(url, width: size, height: size),
    ),
  );

  Widget _focusRow(FounderStatus s, FounderChallenge c) {
    final need = s.minPlayersPerChallenge;
    final left = (need - c.players).clamp(0, need);
    return Container(
      key: Key('founder-focus-${c.challengeId}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          _thumb(c.thumbnailUrl),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.title.isEmpty ? 'Untitled challenge' : c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                _bar(need == 0 ? 0 : c.players / need),
                const SizedBox(height: 5),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$left more',
                        style: const TextStyle(
                          color: _gold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: ' to complete · ${c.players}/$need'),
                    ],
                  ),
                  style: const TextStyle(color: _muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            key: Key('founder-share-${c.challengeId}'),
            onTap: () => _share(c),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const LinearGradient(colors: [_magenta, _blue]),
              ),
              child: const Text(
                'Share',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addRow(FounderStatus s) {
    final n = s.challengesToAdd;
    return GestureDetector(
      key: const Key('founder-add'),
      onTap: () async {
        if (await openCreateChallenge(context)) _load();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF4A3A70)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: _lilac.withValues(alpha: 0.08),
              ),
              child: const Icon(Icons.add_rounded, color: _lilac),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n == 1 ? 'Add 1 more challenge' : 'Add $n more challenges',
                    style: const TextStyle(
                      color: _lilac,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Each one needs ${s.minPlayersPerChallenge} players',
                    style: const TextStyle(color: _muted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _completedChips(List<FounderChallenge> list) => Wrap(
    spacing: 7,
    runSpacing: 7,
    children: [
      for (final c in list)
        Container(
          key: Key('founder-done-${c.challengeId}'),
          padding: const EdgeInsets.fromLTRB(5, 5, 11, 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: _green.withValues(alpha: 0.10),
            border: Border.all(color: _green.withValues(alpha: 0.30)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: _thumb(c.thumbnailUrl, size: 22),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${c.players}',
                style: const TextStyle(
                  color: _green,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _bar(double v) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: SizedBox(
      height: 6,
      child: Stack(
        children: [
          Container(color: Colors.white.withValues(alpha: 0.08)),
          FractionallySizedBox(
            widthFactor: v.clamp(0.0, 1.0),
            child: Container(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(999)),
                gradient: LinearGradient(colors: [_gold, _orange]),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // ─── Spotlights (backend ADR 181) ───────────────────────────────────────────

  String _spotlightLabel(FounderStatus s) {
    final sp = _spotlights;
    if (sp == null) return 'Your challenges';
    if (sp.left == 0) return 'Your challenges · no Spotlights left';
    return 'Your challenges · ${sp.left} Spotlight${sp.left == 1 ? '' : 's'} left ✨';
  }

  static const _spotlightable = {'APPROVED', 'LIVE'};

  Future<void> _startSpotlight(FounderChallenge c) async {
    final days = _spotlights?.days ?? 7;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Spotlight this challenge? ✨',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay')),
              const SizedBox(height: 8),
              Text(
                '"${c.title}" goes in the Founder Spotlight row on everyone\'s Home for $days days. Main character placement. This uses 1 of your Spotlights.',
                style: const TextStyle(color: _muted, fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('spotlight-confirm'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Spotlight it', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _spotlighting = c.challengeId);
    try {
      final sp = await CreatorEconomyService().startSpotlight(c.challengeId);
      if (!mounted) return;
      setState(() => _spotlights = sp);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${c.title}" is in the Spotlight for $days days 🔥')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _spotlighting = null);
    }
  }

  Widget _spotlightRow(FounderChallenge c) {
    final sp = _spotlights;
    final live = sp?.liveChallengeIds.contains(c.challengeId) ?? false;
    final canStart = sp != null && sp.left > 0 && !live && _spotlightable.contains(c.status);
    return Container(
      key: Key('founder-challenge-${c.challengeId}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: (live ? _gold : Colors.white).withValues(alpha: live ? 0.45 : 0.06)),
      ),
      child: Row(
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: _thumb(c.thumbnailUrl, size: 40)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('${c.players} players', style: const TextStyle(color: _muted, fontSize: 11.5)),
              ],
            ),
          ),
          if (live)
            Container(
              key: Key('spotlight-live-${c.challengeId}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: _gold.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
              child: const Text('In the Spotlight ✨', style: TextStyle(color: _gold, fontSize: 11.5, fontWeight: FontWeight.w700)),
            )
          else if (canStart)
            _spotlighting == c.challengeId
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: _gold))
                : TextButton(
                    key: Key('spotlight-start-${c.challengeId}'),
                    onPressed: _spotlighting == null ? () => _startSpotlight(c) : null,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.black,
                      backgroundColor: _gold,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('Spotlight ✨', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
        ],
      ),
    );
  }

  // ─── Rewards ───────────────────────────────────────────────────────────────

  Widget _perkReel(FounderStatus s, {required bool unlocked}) {
    final months = s.multiplierMonths;
    final perks = [
      (
        '✨',
        '${s.perks.spotlightsTotal} Spotlights',
        'on Home, ${s.perks.spotlightDays} days each',
      ),
      (
        '🎯',
        'Brand briefs',
        s.perks.briefHeadStartHours > 0
            ? 'apply ${s.perks.briefHeadStartHours}h before everyone'
            : 'priority access',
      ),
      ('🧪', 'Early access', 'new creator tools first'),
      ('🏅', 'Numbered badge', 'yours forever'),
      (
        '⚡',
        '${_x(s.multiplier)}× Auras',
        months > 0 ? 'for $months months' : 'on every player',
      ),
    ];
    // A row that grows with the text (large font settings), not a fixed height.
    return SingleChildScrollView(
      key: const Key('founder-perks'),
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (emoji, title, line)) in perks.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Container(
                width: 112,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: (unlocked ? _green : _gold).withValues(alpha: 0.28),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      (unlocked ? _green : _gold).withValues(alpha: 0.12),
                      _magenta.withValues(alpha: 0.08),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      line,
                      style: const TextStyle(color: _muted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _n(int v) => v.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  static String _date(DateTime d) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final l = d.toLocal();
    return '${l.day} ${m[l.month - 1]} ${l.year}';
  }

  Future<void> _share(FounderChallenge c) async {
    ChallengeAnalyticsService().recordShare(c.challengeId);
    final link = '$kChallengeBaseUrl/${c.challengeId}';
    try {
      await Share.share(
        'Join my challenge on Aura Arena! 🔥\n\n${c.title}\n\nCan you beat it? 💪\n$link',
        subject: c.title,
        sharePositionOrigin: shareOrigin(context),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the share sheet: $e')),
      );
    }
  }
}
