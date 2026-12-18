import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services/analytics_service.dart';
import '../../core/services/auth_api_service.dart';
import '../../core/utils/share_origin.dart';
import '../../shared/widgets/avatar_widget.dart';
import '../../shared/widgets/framed_avatar.dart';
import '../arcade/pop/pop_palette.dart';
import 'festive_overlay.dart' show SantaHatPainter;
import 'festive_ui.dart';
import 'season_service.dart';

/// What a flex card shows off: a run's score, a squad rank, or the profile.
enum FlexKind { run, squadRank, profile }

@immutable
class FlexCardData {
  final FlexKind kind;

  /// The big line ("82 in Gift Catch", "#2 in Hostel 4B Elves", "Level 7 · 9,420 Aura").
  final String headline;
  final String detail;
  final String name;
  final String avatar;
  final String? frame;
  const FlexCardData({
    required this.kind,
    required this.headline,
    this.detail = '',
    required this.name,
    this.avatar = '',
    this.frame,
  });
}

/// The referral link for [code] (`/ref/CODE`; a friend who installs from it counts as the
/// player's referral), or the site when the player has no code.
String flexLink(String code) => code.isEmpty ? 'https://aura-app-efae1.web.app' : 'https://aura-app-efae1.web.app/ref/$code';

/// The share text that goes with the card's picture.
String flexShareText(FlexCardData d, String code) {
  final what = switch (d.kind) {
    FlexKind.run => 'Just scored ${d.headline} on Aura Arena 🔥 Beat that.',
    FlexKind.squadRank => '${d.headline} on Aura Arena 🎄 Come farm with us.',
    FlexKind.profile => 'My Aura Arena era: ${d.headline} ✦',
  };
  return '$what${code.isEmpty ? '' : ' Use my code $code.'}\n\n👉 ${flexLink(code)}';
}

/// Opens the flex card sheet: the card (with the Christmas badge while the season is on and
/// the player's invite link) and a Share button that sends it as a picture.
Future<void> showFlexCard(BuildContext context, FlexCardData data) {
  return showXmasSheet<void>(context, builder: (_) => _FlexSheet(data: data));
}

class _FlexSheet extends StatefulWidget {
  final FlexCardData data;
  const _FlexSheet({required this.data});

  @override
  State<_FlexSheet> createState() => _FlexSheetState();
}

class _FlexSheetState extends State<_FlexSheet> {
  final _cardKey = GlobalKey();
  String _code = '';
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    AuthApiService().fetchReferralStats().then((r) {
      final code = r?['code'] as String? ?? r?['referralCode'] as String? ?? '';
      if (mounted) setState(() => _code = code);
    });
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final origin = shareOrigin(context);
    final text = flexShareText(widget.data, _code);
    AnalyticsService().logShare(contentType: 'flex_${widget.data.kind.name}');
    try {
      final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final image = await boundary?.toImage(pixelRatio: 3);
      final bytes = await image?.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('no picture');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/aura-flex-${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')], text: text, sharePositionOrigin: origin);
    } catch (_) {
      // No picture (an old phone, a test): the text and link still go.
      await Share.share(text, sharePositionOrigin: origin);
    }
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Flex it ✦', style: xmasTitle(pal)),
        const SizedBox(height: 4),
        Text('Your invite link rides along: friends who join count as your referrals.', style: xmasBody(pal, size: 13)),
        const SizedBox(height: 14),
        Center(
          child: RepaintBoundary(
            key: _cardKey,
            child: FlexCard(data: widget.data, link: flexLink(_code), christmas: SeasonService.instance.config.value.active),
          ),
        ),
        const SizedBox(height: 16),
        XmasButton(key: const Key('flex-share'), label: 'Share', icon: Icons.ios_share_rounded, busy: _sharing, onTap: _share),
      ],
    );
  }
}

/// The card itself, always dark (it's a picture people post), 300 × 375 (4:5, a story-friendly
/// shape): the Aura gradient, the avatar with its frame, the headline, the badge, the link.
class FlexCard extends StatelessWidget {
  final FlexCardData data;
  final String link;
  final bool christmas;
  const FlexCard({super.key, required this.data, required this.link, this.christmas = false});

  @override
  Widget build(BuildContext context) {
    final initial = data.name.trim().isEmpty ? 'A' : data.name.trim()[0].toUpperCase();
    return Container(
      key: const Key('flex-card'),
      width: 300,
      height: 375,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: christmas
              ? const [Color(0xFF0F4A33), Color(0xFF3A1866), Color(0xFF12101C)]
              : const [Color(0xFF7B2CBF), Color(0xFF2F3FBF), Color(0xFF12101C)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: christmas ? Xmas.berry : PopPalette.purple,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  christmas ? '🎄 CHRISTMAS 2026' : '✦ AURA ARENA',
                  key: const Key('flex-badge'),
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2),
                ),
              ),
              const Spacer(),
              if (christmas) const SizedBox(width: 30, height: 22, child: CustomPaint(painter: SantaHatPainter())),
            ],
          ),
          const Spacer(),
          Center(
            child: FramedAvatar(
              size: 84,
              frame: data.frame,
              child: AvatarWidget(
                photoUrl: data.avatar,
                fallbackText: initial,
                radius: 42,
                backgroundColor: Colors.white.withValues(alpha: .18),
                textStyle: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              data.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              data.headline,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(color: Colors.white, fontSize: 26, height: 1.1, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 5),
            ),
          ),
          if (data.detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Center(child: Text(data.detail, style: const TextStyle(color: Xmas.gold, fontSize: 14, fontWeight: FontWeight.w700))),
          ],
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .32), borderRadius: BorderRadius.circular(14)),
            child: Text(
              link.replaceFirst('https://', ''),
              key: const Key('flex-link'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// The flex card for the signed-in player: [headline] and [detail] with their own name,
/// photo and frame (loaded here, so any screen can offer "Flex").
Future<void> showMyFlexCard(BuildContext context, {required FlexKind kind, required String headline, String detail = ''}) async {
  final profile = await AuthApiService().getProfile();
  if (!context.mounted) return;
  final name = (profile?['displayName'] as String?)?.trim().isNotEmpty == true
      ? profile!['displayName'] as String
      : (profile?['profileName'] as String? ?? 'Aura Farmer');
  final avatar = (profile?['avatar'] as String?)?.isNotEmpty == true ? profile!['avatar'] as String : (profile?['profileImageUrl'] as String? ?? '');
  await showFlexCard(
    context,
    FlexCardData(kind: kind, headline: headline, detail: detail, name: name, avatar: avatar, frame: profile?['frame'] as String?),
  );
}
