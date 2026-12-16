import 'package:flutter/material.dart';

import '../../../core/services/ai_votes_service.dart';
import '../../ai_ads/screens/ai_vote_gallery_screen.dart';

const _card = Color(0xFF12101E);
const _pink = Color(0xFFFF62B7);
const _muted = Color(0xFF9A94B8);

/// "Vote for Most Liked" on Home (backend ADR 183): AI contests whose public vote is open now.
/// Shows nothing while there are none.
class AiVoteRow extends StatefulWidget {
  const AiVoteRow({super.key, this.load});
  final Future<List<VotingContest>> Function()? load;

  @override
  State<AiVoteRow> createState() => _AiVoteRowState();
}

class _AiVoteRowState extends State<AiVoteRow> {
  List<VotingContest> _items = const [];

  @override
  void initState() {
    super.initState();
    (widget.load ?? AiVotesService().votingContests)().then((l) {
      if (mounted) setState(() => _items = l);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('ai-vote-row'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Vote for Most Liked 💜',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay')),
        const SizedBox(height: 2),
        const Text('AI ads made by creators. Your vote picks the crowd favourite.', style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 10),
        for (final c in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: Key('ai-vote-${c.id}'),
              borderRadius: BorderRadius.circular(18),
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AiVoteGalleryScreen(contestId: c.id, title: c.title)));
                final fresh = await (widget.load ?? AiVotesService().votingContests)();
                if (mounted) setState(() => _items = fresh);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(18), border: Border.all(color: _pink.withValues(alpha: 0.35))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700)),
                      Text('${c.brandName.isEmpty ? '' : '${c.brandName} · '}${c.entries} ads',
                          style: const TextStyle(color: _muted, fontSize: 12)),
                    ]),
                  ),
                  Text(c.voted ? 'Voted ✓' : 'Vote ›', style: const TextStyle(color: _pink, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
