import 'package:flutter/material.dart';

import '../../../core/services/challenges_service.dart';
import '../../../core/services/creator_economy_service.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../challenges/screens/challenge_detail.dart';

const _gold = Color(0xFFF5C451);
const _card = Color(0xFF12101E);
const _muted = Color(0xFF9A94B8);

/// The Founder Spotlight row on Home (backend ADR 181): challenges Founding Creators chose to
/// put in the Spotlight. Shows nothing while there are none or the request fails.
class FounderSpotlightRow extends StatefulWidget {
  const FounderSpotlightRow({super.key, this.load});

  /// Swapped in tests.
  final Future<List<LiveSpotlight>> Function()? load;

  @override
  State<FounderSpotlightRow> createState() => _FounderSpotlightRowState();
}

class _FounderSpotlightRowState extends State<FounderSpotlightRow> {
  List<LiveSpotlight> _items = const [];
  String? _opening;

  @override
  void initState() {
    super.initState();
    (widget.load ?? CreatorEconomyService().fetchLiveSpotlights)().then((list) {
      if (mounted) setState(() => _items = list);
    });
  }

  Future<void> _open(LiveSpotlight s) async {
    setState(() => _opening = s.challengeId);
    try {
      final raw = await ChallengesService().fetchChallenge(s.challengeId);
      if (!mounted) return;
      if (raw == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("That challenge isn't available right now.")),
        );
        return;
      }
      final data = normaliseChallenge(raw);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChallengeDetail(
            source: 'founder_spotlight',
            challengeId: s.challengeId,
            title: data['title'] as String,
            instructions: data['instructions'] as String,
            videoUrl: data['videoUrl'] as String,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('founder-spotlight-row'),
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Founder Spotlight 👑',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay'),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: Text('Picked by the Founding 1,000. Copy them, farm aura 🔥',
                style: TextStyle(color: _muted, fontSize: 12)),
          ),
          SizedBox(
            height: 212,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => _card_(_items[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card_(LiveSpotlight s) => GestureDetector(
        key: Key('founder-spotlight-${s.challengeId}'),
        onTap: _opening == null ? () => _open(s) : null,
        child: Container(
          width: 140,
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _gold.withValues(alpha: 0.45)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: s.thumbnailUrl == null
                    ? const ColoredBox(color: Color(0xFF1E1A2B))
                    : AppNetworkImage(s.thumbnailUrl!, fit: BoxFit.cover),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xE6000000)],
                      stops: [0.45, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(999)),
                  child: const Text('✨ Spotlight', style: TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w800)),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                    if (s.creatorName.isNotEmpty)
                      Text('👑 ${s.creatorName}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _gold, fontSize: 11)),
                  ],
                ),
              ),
              if (_opening == s.challengeId)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Color(0x66000000),
                    child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: _gold))),
                  ),
                ),
            ],
          ),
        ),
      );
}
