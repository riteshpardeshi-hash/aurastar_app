import 'package:flutter/material.dart';
import '../../../core/services/ai_ads_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../widgets/ai_campaign_bits.dart';
import '../widgets/ai_dialogs.dart';
import '../widgets/ai_join_request_sheet.dart';
import '../widgets/ai_job_status_badge.dart';
import '../widgets/ai_ui.dart';
import 'ai_brand_assets_row.dart';
import 'ai_rewards_screen.dart';
import 'ai_video_detail_screen.dart';
import 'create_ai_videos_screen.dart';
import '../../../core/services/app_config_service.dart';

/// One campaign: the brief, the brand's assets, and the creator's standing —
/// join (with the ownership terms), answer an invite, wait for approval, or
/// open the workspace once in.
class AiCampaignScreen extends StatefulWidget {
  final String campaignId;

  const AiCampaignScreen({super.key, required this.campaignId});

  @override
  State<AiCampaignScreen> createState() => _AiCampaignScreenState();
}

class _AiCampaignScreenState extends State<AiCampaignScreen> {
  final _service = AiAdsService();
  AiCampaign? _campaign;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await _service.fetchCampaign(widget.campaignId);
      if (!mounted) return;
      setState(() {
        _campaign = c;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AiAdsException ? e.message : "Couldn't load this contest.";
      });
    }
  }

  /// Leave the campaign (only while it's running; a winner or a finished campaign has none).
  Widget _leaveButton(AiCampaign c, {required bool submitted}) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: TextButton(
          key: const Key('ai-leave-campaign'),
          onPressed: _busy
              ? null
              : () async {
                  if (!await showLeaveCampaignDialog(context, submitted: submitted)) return;
                  await _run(() => _service.withdraw(c.id), 'You left the contest.');
                },
          child: const Text('Leave contest', style: TextStyle(color: AiUi.danger)),
        ),
      );

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) AiUi.toast(context, done);
      await _load();
    } on AiAdsException catch (e) {
      if (mounted) AiUi.toast(context, e.message);
    } catch (_) {
      if (mounted) AiUi.toast(context, 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Asking to join opens the application form (pitch, links, demo video, terms — backend ADR 131);
  // the sheet sends the request itself.
  Future<void> _join(AiCampaign c) async {
    if (!await showJoinRequestSheet(context, campaign: c)) return;
    if (!mounted) return;
    AiUi.toast(context, 'Request sent — the brand will review it.');
    await _load();
  }

  Future<void> _acceptInvite(AiCampaign c) async {
    if (!await showAiTermsDialog(context, campaignTitle: c.title)) return;
    await _run(() => _service.respondToInvite(c.myParticipation!.id, accept: true), "You're in!");
  }

  Future<void> _openFinal(AiCampaign c, String generationId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AiVideoDetailScreen(campaignId: c.id, generationId: generationId)),
    );
    if (mounted) _load();
  }

  Future<void> _openWorkspace(AiCampaign c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => CreateAiVideosScreen(campaignId: c.id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _campaign;
    return Scaffold(
      backgroundColor: AiUi.bg,
      appBar: AiUi.appBar(c?.title ?? 'Ai Contest'),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AiUi.accent))
          : c == null
          ? Center(child: Text(_error ?? 'Contest not found', style: const TextStyle(color: AppColors.textMuted)))
          : RefreshIndicator(
              onRefresh: _load,
              color: AiUi.accent,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _hero(c),
                  const SizedBox(height: 12),
                  _stats(c),
                  if (c.myParticipation != null) ...[
                    const SizedBox(height: 12),
                    AiStatusBadge.participation(c.myParticipation!.status),
                  ],
                  const AiSectionTitle('Brand brief'),
                  _briefCard(c),
                  const AiSectionTitle('Brand assets'),
                  AiBrandAssetsRow(assets: c.assets),
                  const SizedBox(height: 24),
                  _action(c),
                ],
              ),
            ),
    );
  }

  // The cover with the brand and title on it (approved design, backend ADR 141).
  Widget _hero(AiCampaign c) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 200,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AiCoverBackground(url: c.coverImage),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    AiStandingChip(status: c.myParticipation?.status),
                    AiTimeChip(deadline: c.deadline),
                  ]),
                  const Spacer(),
                  Row(children: [
                    AiBrandAvatar(brand: c.brand, size: 34),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(c.brand.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text(c.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'ClashDisplay',
                          wordSpacing: 4.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stats(AiCampaign c) {
    Widget tile(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: AiUi.cardDecoration(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
            ]),
          ),
        );
    final prize = AiCampaignBits.showPrizes ? c.prize : null;
    final seats = c.seatsLeft == null || c.creatorCap == null ? 'Open' : '${c.seatsLeft} / ${c.creatorCap}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          if (prize != null) ...[tile(prize.short, 'Prize'), const SizedBox(width: 8)],
          tile(seats, 'Seats left'),
          const SizedBox(width: 8),
          tile(c.creditsPerCreator == null ? '—' : '${c.creditsPerCreator}', 'AI credits'),
        ]),
        if (prize != null && prize.amountLabel != null && prize.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(prize.description, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ],
    );
  }

  Widget _briefCard(AiCampaign c) {
    final b = c.brief;
    Widget list(String title, List<String> items) => items.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('$title\n${items.map((i) => '• $i').join('\n')}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.45)),
          );
    final deadline = c.deadline;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AiUi.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.summary, style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.45)),
          list('Do', b.dos),
          list("Don't", b.donts),
          list('Never claim', b.forbiddenClaims),
          const SizedBox(height: 10),
          Text(
            [
              '${c.format.aspectRatio} · ${c.format.minDurationSeconds}–${c.format.maxDurationSeconds}s · ${c.format.language}',
              if (deadline != null) 'Deadline ${deadline.day}/${deadline.month}/${deadline.year}',
            ].join('\n'),
            style: const TextStyle(color: AppColors.textFaint, fontSize: 11, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _action(AiCampaign c) {
    final p = c.myParticipation;
    final status = p?.status;
    if (status == null || status == 'DECLINED' || status == 'REVOKED' || status == 'WITHDRAWN') {
      if (c.participationMode == 'INVITE_ONLY') {
        return const Text('This contest is invite-only.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted));
      }
      if (!c.isLive || (c.seatsLeft != null && c.seatsLeft! <= 0)) {
        return const Text("This contest isn't taking creators right now.",
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted));
      }
      final leftAfterSubmitting = status == 'WITHDRAWN' && p?.finalGenerationId != null;
      return Column(children: [
        if (leftAfterSubmitting) ...[
          const Text(
            "You left this contest. Your submitted ad still counts, but you can't win unless "
            'the brand lets you back in before the winners are picked.',
            key: Key('ai-left-after-submitting'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 12),
        ],
        if (AiCampaignBits.foundersOnlyLabel(c.foundersOnlyUntil) != null) ...[
          Text(
            '${AiCampaignBits.foundersOnlyLabel(c.foundersOnlyUntil)!}. Founding Creators get first pick of new contests; '
            "everyone else can ask to join once the head start ends.",
            key: const Key('ai-founders-only'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFF5C451), fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 12),
        ],
        AiPrimaryButton(label: leftAfterSubmitting ? 'Ask to rejoin' : 'Ask to join', onPressed: () => _join(c), busy: _busy),
      ]);
    }
    return switch (status) {
      'INVITED' => Column(children: [
          AiPrimaryButton(label: 'Accept invite', onPressed: () => _acceptInvite(c), busy: _busy),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _busy ? null : () => _run(() => _service.respondToInvite(p!.id, accept: false), 'Invite declined.'),
            child: const Text('Decline', style: TextStyle(color: AppColors.textMuted)),
          ),
        ]),
      'REQUESTED' => Column(children: [
          const Text('Waiting for the brand to approve you.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)),
          TextButton(
            onPressed: _busy ? null : () => _run(() => _service.withdraw(c.id), 'Request withdrawn.'),
            child: const Text('Withdraw request', style: TextStyle(color: AppColors.textMuted)),
          ),
        ]),
      // Submitted: once only, nothing more to make (backend ADR 147). They can watch their ad.
      'SUBMITTED' => Column(children: [
          const Text('Your final ad is submitted 🎉', style: TextStyle(color: AiUi.success, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
            'The brand will review it and pick the winners. Your remaining credits went back to the brand.',
            key: Key('ai-submitted-note'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4),
          ),
          if (p!.finalGenerationId != null) ...[
            const SizedBox(height: 12),
            AiPrimaryButton(label: 'Watch my ad', onPressed: () => _openFinal(c, p.finalGenerationId!)),
          ],
          if (!c.hasEnded) _leaveButton(c, submitted: true),
        ]),
      'ACTIVE' => Column(children: [
          if (c.hasEnded)
            Text(
              c.status == 'CANCELLED'
                  ? 'This contest was cancelled.'
                  : 'This contest has ended — the brand is picking the winners.',
              key: const Key('ai-campaign-ended'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            )
          else ...[
            Text('${p!.creditsLeft} credits to make your ad',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            if (c.isPaused) ...[
              const SizedBox(height: 6),
              const Text('The brand has paused this contest for now — you can look, but not create.',
                  key: Key('ai-campaign-paused'),
                  textAlign: TextAlign.center, style: TextStyle(color: AiUi.warning, fontSize: 12)),
            ],
            const SizedBox(height: 12),
            AiPrimaryButton(label: 'Open my workspace', onPressed: () => _openWorkspace(c)),
            _leaveButton(c, submitted: false),
          ],
        ]),
      'WINNER' => Column(children: [
          const Text('Your ad won! 🏆', style: TextStyle(color: AiUi.warning, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          // Prizes follow the coupons switch (ADR 119): no rewards entry while it's off.
          if (AppConfigService.instance.couponsEnabled.value)
            AiSecondaryButton(
              label: 'See my rewards',
              icon: Icons.card_giftcard_rounded,
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiRewardsScreen())),
            ),
        ]),
      _ => Text(
          switch (status) {
            'NOT_SELECTED' => "The contest has finished — your ad wasn't picked this time.",
            'REJECTED' => "The brand didn't accept your request.",
            'REMOVED' => 'You were removed from this contest.',
            _ => status,
          },
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
    };
  }
}
