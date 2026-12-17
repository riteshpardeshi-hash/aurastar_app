import '../../../core/services/analytics_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/rewards_service.dart';
import '../../challenges/widgets/coupons_sheet.dart'
    show couponIsCatalog, couponIsFromBrand;
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/app_bottom_nav.dart';

/// The player's reward home. Two backend-distinct tracks (see
/// [RewardsService]): the `/profile/rewards` UserReward ledger — coupons and
/// aura bonuses awarded for streaks, admin grants, brand challenges and
/// milestones — and `/profile/offer-vouchers`, the brand Leaderboard Offer
/// and admin Level-Up Offer vouchers (split into their own sections below by
/// [_VoucherCard]'s origin, not lumped together — a level-up voucher isn't a
/// leaderboard finish, even though both ride the same `/offer-vouchers` list).
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  static const _bg = Color(0xFF080810);
  static const _accent = AppColors.accent;

  final _service = RewardsService();

  bool _loading = true;
  List<Map<String, dynamic>> _rewards = [];
  List<Map<String, dynamic>> _vouchers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      _service.fetchRewards(),
      _service.fetchOfferVouchers(),
    ]);
    if (!mounted) return;
    setState(() {
      _rewards = results[0];
      _vouchers = results[1];
      _loading = false;
    });
  }

  // A voucher is "level" if it carries levelAtGrant/level; everything else on
  // this list (rankAtGrant/rank, or neither) is a leaderboard-finish voucher
  // — see _VoucherCard's own _level/_rank getters for the same field names.
  List<Map<String, dynamic>> get _levelVouchers =>
      _vouchers
          .where((v) => v['levelAtGrant'] != null || v['level'] != null)
          .toList();

  List<Map<String, dynamic>> get _leaderboardVouchers =>
      _vouchers
          .where((v) => v['levelAtGrant'] == null && v['level'] == null)
          .toList();

  // offerGrant.service.js mirrors every level-up/leaderboard OfferGrant into a
  // UserReward row too (reason: level_up_offer / leaderboard_offer) — that
  // mirror exists for other consumers of GET /profile/rewards, not for this
  // screen. Without this filter the exact same coupon renders twice: once
  // here (bare, no merchant/redeem context — reason isn't even in
  // _reasonLabels, so it just says "Reward") and once, correctly, in its own
  // voucher section below. Everything actually specific to this section
  // (streaks, admin grants, brand challenge rewards, milestones) is unaffected.
  static const _offerGrantMirrorReasons = {
    'level_up_offer',
    'leaderboard_offer',
  };
  List<Map<String, dynamic>> get _bonusRewards =>
      _rewards
          .where(
            (r) => !_offerGrantMirrorReasons.contains(r['reason'] as String?),
          )
          .toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      bottomNavigationBar: const AppBottomNav(activeTab: AppNavTab.profile),
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        title: const Text('Rewards'),
      ),
      body: RefreshIndicator(
        color: _accent,
        onRefresh: _load,
        child:
            _loading && _rewards.isEmpty && _vouchers.isEmpty
                ? const _CenteredScroll(
                  child: CircularProgressIndicator(color: _accent),
                )
                : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    _SectionHeader(
                      title: 'COUPONS & BONUSES',
                      subtitle:
                          'Earned from streaks, challenges and special rewards',
                      count: _bonusRewards.length,
                    ),
                    const SizedBox(height: 12),
                    if (_bonusRewards.isEmpty)
                      const _EmptyLine('No coupons or bonuses yet')
                    else
                      _RewardGrid(
                        children: [
                          for (final r in _bonusRewards)
                            _CouponRewardCard(reward: r, onClaimed: _load),
                        ],
                      ),
                    const SizedBox(height: 28),
                    _SectionHeader(
                      title: 'LEVEL-UP VOUCHERS',
                      subtitle: 'Won by reaching a new level',
                      count: _levelVouchers.length,
                    ),
                    const SizedBox(height: 12),
                    if (_levelVouchers.isEmpty)
                      const _EmptyLine('Level up to win brand vouchers')
                    else
                      _VoucherList(
                        children: [
                          for (final v in _levelVouchers)
                            _VoucherCard(voucher: v),
                        ],
                      ),
                    const SizedBox(height: 28),
                    _SectionHeader(
                      title: 'LEADERBOARD VOUCHERS',
                      subtitle:
                          "Won by finishing near the top of a challenge's Aura Farmers",
                      count: _leaderboardVouchers.length,
                    ),
                    const SizedBox(height: 12),
                    if (_leaderboardVouchers.isEmpty)
                      const _EmptyLine(
                        'Finish in a challenge’s top ranks to win brand vouchers',
                      )
                    else
                      _VoucherList(
                        children: [
                          for (final v in _leaderboardVouchers)
                            _VoucherCard(voucher: v),
                        ],
                      ),
                  ],
                ),
      ),
    );
  }
}

/// Two-column grid: a [Wrap] rather than [GridView.count] because reward/
/// voucher cards have genuinely variable height (a claimed coupon's revealed
/// code + a redeem button vs. a bare aura-points line) — GridView.count would
/// either clip taller cards or waste space padding shorter ones to match a
/// fixed aspect ratio.
class _RewardGrid extends StatelessWidget {
  final List<Widget> children;
  const _RewardGrid({required this.children});

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - _gap) / 2;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final child in children)
              SizedBox(width: cardWidth, child: child),
          ],
        );
      },
    );
  }
}

/// Full-width, one per row — unlike [_RewardGrid]'s 2-column layout, a
/// voucher card carries real content that gets cramped at half-width
/// (merchant name, offer name, a code chip, and a redeem button all in one
/// card), so it gets the whole row to itself.
class _VoucherList extends StatelessWidget {
  final List<Widget> children;
  const _VoucherList({required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          children[i],
        ],
      ],
    );
  }
}

class _CenteredScroll extends StatelessWidget {
  final Widget child;
  const _CenteredScroll({required this.child});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(child: child),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final int count;
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: AppTextStyles.sectionHeader),
            if (count > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: AppColors.accentLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
        ),
      ],
    );
  }
}

class _EmptyLine extends StatelessWidget {
  final String text;
  const _EmptyLine(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0C1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textFaint, fontSize: 12.5),
      ),
    );
  }
}

// Shared by both card types — no `intl` dependency in this app (see the
// same pattern in creator_gate_history_screen.dart).
String? _formatDate(String? iso) {
  if (iso == null) return null;
  final dt = DateTime.tryParse(iso);
  if (dt == null) return null;
  const months = [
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
  return '${months[dt.month - 1]} ${dt.day}';
}

// ── Coupon / bonus card (GET /profile/rewards) ────────────────────────────

class _CouponRewardCard extends StatefulWidget {
  final Map<String, dynamic> reward;
  final Future<void> Function() onClaimed;
  const _CouponRewardCard({required this.reward, required this.onClaimed});

  @override
  State<_CouponRewardCard> createState() => _CouponRewardCardState();
}

class _CouponRewardCardState extends State<_CouponRewardCard> {
  static const _accent = AppColors.accent;
  bool _claiming = false;

  static const _reasonLabels = {
    'streak_completion': 'Streak Bonus',
    'leaderboard_top': 'Leaderboard Reward',
    'admin_manual': 'Bonus Reward',
    'brand_challenge': 'Brand Challenge Reward',
    'challenge_participant_target': 'Challenge Milestone Reward',
  };

  Future<void> _claim(String id) async {
    setState(() => _claiming = true);
    final claimed = await RewardsService().claimReward(id);
    if (claimed != null) AnalyticsService().logCouponClaimed(id);
    await widget.onClaimed();
    if (mounted) setState(() => _claiming = false);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.reward['_id'] as String? ?? '';
    final rewardType = widget.reward['rewardType'] as String? ?? '';
    final reason = widget.reward['reason'] as String?;
    final status = widget.reward['status'] as String? ?? 'active';
    final auraAmount = (widget.reward['auraAmount'] as num?)?.toInt();
    final couponCode = widget.reward['couponCode'] as String?;
    final couponValue = widget.reward['couponValue'] as String?;
    // Server-resolved (reward.service.js#_attachRefTitles) — the Challenge
    // title or Offer name behind this reward, when refId/refModel point to
    // one. This is *why* the reward was earned, beyond the coarse `reason`
    // enum — two leaderboard_top rewards from two different days otherwise
    // render identically.
    final refTitle = widget.reward['refTitle'] as String?;
    final awardedAt = _formatDate(
      widget.reward['awardedAt'] as String? ??
          widget.reward['createdAt'] as String?,
    );

    final label = _reasonLabels[reason] ?? 'Reward';
    final isCoupon = rewardType == 'coupon_code';
    final icon = isCoupon ? Icons.card_giftcard_rounded : Icons.diamond_rounded;
    final amountLine =
        isCoupon
            ? (couponValue ?? 'Coupon reward')
            : (auraAmount != null ? '+$auraAmount Aura' : 'Aura reward');
    // The resolved reference (a real challenge/offer name) — when present,
    // it's what makes two same-reason rewards from two different days
    // distinguishable from each other. "Won on {date}" is shown separately,
    // always, matching _VoucherCard's own wording below — a context-free
    // reward (e.g. leaderboard_top, which has no single challenge behind it)
    // still gets a date even with no refTitle.
    final whyLine = refTitle;

    // Only coupons have a trailing action/state: the revealed code, a Claim
    // button, or an Expired/Claimed pill. An aura_points reward is credited
    // automatically — nothing to act on, so no trailing widget.
    Widget? trailing;
    if (isCoupon && couponCode != null && couponCode.isNotEmpty) {
      trailing = _CodeChip(code: couponCode, expand: true);
    } else if (isCoupon && status == 'active') {
      trailing = SizedBox(
        width: double.infinity,
        height: 32,
        child: ElevatedButton(
          onPressed: (_claiming || id.isEmpty) ? null : () => _claim(id),
          style: ElevatedButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child:
              _claiming
                  ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                  : const Text('Claim', style: TextStyle(fontSize: 12)),
        ),
      );
    } else if (isCoupon) {
      trailing = Align(
        alignment: Alignment.centerLeft,
        child: _StatusPill(text: status == 'expired' ? 'Expired' : 'Claimed'),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0C1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _accent, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            amountLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          if (whyLine != null) ...[
            const SizedBox(height: 2),
            Text(
              whyLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textFaint,
                fontSize: 10.5,
              ),
            ),
          ],
          if (awardedAt != null) ...[
            const SizedBox(height: 2),
            Text(
              'Won on $awardedAt',
              style: const TextStyle(
                color: AppColors.textFaint,
                fontSize: 10.5,
              ),
            ),
          ],
          if (trailing != null) ...[const SizedBox(height: 10), trailing],
        ],
      ),
    );
  }
}

// ── Leaderboard / level-up voucher card (GET /profile/offer-vouchers) ─────

class _VoucherCard extends StatelessWidget {
  final Map<String, dynamic> voucher;
  const _VoucherCard({required this.voucher});

  static const _accent = AppColors.accent;

  // A level-up voucher is titled by the level it was actually earned at
  // ("Level 529 Reward") — its parent Offer is almost always a *recurring*
  // one (ADR 104: one admin-configured offer grants on every level-up,
  // forever), so `offerName`/`voucherLabel` is the exact same generic string
  // on every single grant it will ever produce, not a useful per-card
  // heading (it once literally read "Every Level Up Reward" on every card,
  // regardless of which level it was for). A leaderboard voucher keeps its
  // offer's own name/label as the heading — that genuinely is meaningful
  // per-instance branding (a specific campaign, e.g. "Summer Top 10").
  String get _title {
    // A brand coupon (backend ADR 184) is named by the brand ("30% off summer
    // drinks"), even when a level-up handed it out.
    final named = (voucher['offerName'] as String?)?.trim();
    if (couponIsFromBrand(voucher) && named != null && named.isNotEmpty) {
      return named;
    }
    if (_level != null) return 'Level $_level Reward';
    if ((voucher['offerName'] as String?)?.trim().isNotEmpty == true) {
      return voucher['offerName'] as String;
    }
    if ((voucher['voucherLabel'] as String?)?.trim().isNotEmpty == true) {
      return voucher['voucherLabel'] as String;
    }
    return _rank != null ? 'Rank #$_rank Reward' : 'Reward';
  }

  String? get _value {
    final v = (voucher['voucherValue'] as String?)?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  int? get _rank =>
      (voucher['rankAtGrant'] as num?)?.toInt() ??
      (voucher['rank'] as num?)?.toInt();

  int? get _level =>
      (voucher['levelAtGrant'] as num?)?.toInt() ??
      (voucher['level'] as num?)?.toInt();

  /// What earned this coupon, when that isn't already said by the title
  /// above. A level voucher's title already says "Level N Reward", so
  /// repeating it here would be pure duplication; a leaderboard voucher's
  /// title is the offer's own branding, so the rank it was won at still
  /// needs to be said somewhere.
  String? get _originLabel =>
      _level != null ? null : (_rank != null ? 'Rank #$_rank' : null);

  bool get _isCatalog => couponIsCatalog(voucher);

  String get _status =>
      (voucher['status'] as String?)?.toUpperCase() ?? 'GRANTED';

  String? get _merchantName {
    final v = (voucher['merchantName'] as String?)?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  String? get _redeemUrl {
    final u = (voucher['redeemUrl'] as String?)?.trim();
    return (u == null || u.isEmpty) ? null : u;
  }

  String? get _expiryLabel {
    final raw = voucher['claimExpiresAt'] as String?;
    if (raw == null) return null;
    final when = DateTime.tryParse(raw);
    if (when == null) return null;
    final days = when.difference(DateTime.now()).inDays;
    if (days < 0) return 'Expired';
    if (days == 0) return 'Expires today';
    if (days == 1) return 'Expires tomorrow';
    return 'Expires in $days days';
  }

  String? get _grantedOn => _formatDate(
    voucher['grantedAt'] as String? ?? voucher['createdAt'] as String?,
  );

  // Both kinds open in an in-app browser so the user stays in the app: a
  // CATALOG `/r/:grantId` link 302s through the partner network to the
  // merchant; a POOL link is the brand's own coupon page.
  Future<void> _redeem() async {
    final url = _redeemUrl;
    if (url == null) return;
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    }
  }

  // A level-up voucher gets a level-up icon, a leaderboard finish gets a
  // trophy — a quick visual tell apart from the section header alone, since
  // both card types are otherwise visually identical.
  IconData get _icon =>
      _level != null ? Icons.trending_up_rounded : Icons.emoji_events_rounded;

  Widget _redeemButton({required bool expand}) {
    final button = ElevatedButton(
      onPressed: _redeem,
      style: ElevatedButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: const Text('Redeem now', style: TextStyle(fontSize: 12)),
    );
    return SizedBox(
      width: expand ? double.infinity : null,
      height: 32,
      child: button,
    );
  }

  @override
  Widget build(BuildContext context) {
    final code = (voucher['code'] as String?)?.trim() ?? '';
    final isGranted = _status == 'GRANTED';
    final expiry = _expiryLabel;
    final grantedOn = _grantedOn;
    final canRedeem = isGranted && _redeemUrl != null;
    // A code-less CATALOG deal has nothing to show but the redeem button
    // itself — the link IS the whole redemption.
    final hasCode = code.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0C1E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isGranted
                  ? _accent.withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_icon, color: _accent, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    // Merchant is the single most useful piece of context for
                    // a CATALOG deal ("what store is this for") — shown right
                    // under the title, not buried near the bottom of the card.
                    // A brand's own coupon names the brand the same way.
                    if ((_isCatalog || couponIsFromBrand(voucher)) &&
                        _merchantName != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.storefront_rounded,
                            size: 12,
                            color: AppColors.textFaint,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _merchantName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textFaint,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(
                text:
                    isGranted
                        ? 'Ready'
                        : _status == 'REDEEMED'
                        ? 'Redeemed'
                        : 'Expired',
                highlight: isGranted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // The reason line: exactly what earned this voucher (rank/level),
          // plus the coupon's own value, plus when it was granted — three
          // independent instances of the same origin (e.g. three separate
          // "Rank #1" days) now read as three distinct cards instead of
          // identical-looking duplicates.
          Text(
            [
              if (_originLabel != null) _originLabel,
              if (_value != null) _value,
              if (grantedOn != null) 'Won on $grantedOn',
            ].join('  ·  '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
          ),
          if (hasCode || canRedeem) ...[
            const SizedBox(height: 12),
            if (hasCode)
              Row(
                children: [
                  Expanded(child: _CodeChip(code: code, expand: true)),
                  if (canRedeem) ...[
                    const SizedBox(width: 8),
                    _redeemButton(expand: false),
                  ],
                ],
              )
            else if (canRedeem)
              _redeemButton(expand: true),
          ],
          if (expiry != null) ...[
            const SizedBox(height: 8),
            Text(
              expiry,
              style: const TextStyle(color: AppColors.textFaint, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Shared bits ──────────────────────────────────────────────────────────

class _CodeChip extends StatelessWidget {
  final String code;
  final bool expand;
  const _CodeChip({required this.code, this.expand = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: code));
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Code copied')));
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Expanded(
              flex: expand ? 1 : 0,
              child: Text(
                code,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.accentLight,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.copy_rounded,
              size: 13,
              color: AppColors.accentLight,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String text;
  final bool highlight;
  const _StatusPill({required this.text, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color:
            highlight
                ? AppColors.accent.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border:
            highlight
                ? Border.all(color: AppColors.accent.withValues(alpha: 0.4))
                : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: highlight ? AppColors.accentLight : AppColors.textFaint,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
