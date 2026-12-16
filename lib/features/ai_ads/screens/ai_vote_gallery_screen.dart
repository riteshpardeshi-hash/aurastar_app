import 'package:flutter/material.dart';

import '../../../core/services/ai_votes_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../widgets/ai_video_player.dart';

const _bg = Color(0xFF000000);
const _card = Color(0xFF12101A);
const _gold = Color(0xFFF2C14E);
const _pink = Color(0xFFFF62B7);

/// The public gallery of an AI contest's ads and the "Most Liked" vote (backend ADR 183).
/// One vote per contest, changeable while voting is open; your own ad can't get your vote.
/// Search (creator name) runs on the loaded list; sort (most votes / newest) on the server.
class AiVoteGalleryScreen extends StatefulWidget {
  const AiVoteGalleryScreen({super.key, required this.contestId, this.title = ''});
  final String contestId;
  final String title;

  @override
  State<AiVoteGalleryScreen> createState() => _AiVoteGalleryScreenState();
}

class _AiVoteGalleryScreenState extends State<AiVoteGalleryScreen> {
  final _service = AiVotesService();
  final _searchCtrl = TextEditingController();
  Gallery? _gallery;
  String? _error;
  String _sort = 'votes';
  String _search = '';
  String? _busy;
  String? _playing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final g = await _service.gallery(widget.contestId, sort: _sort);
      if (mounted) setState(() => _gallery = g);
    } catch (e) {
      if (mounted) setState(() => _error = e is AiVotesException ? e.message : "Couldn't load the ads. Pull to retry.");
    }
  }

  Future<void> _vote(GalleryEntry e) async {
    final g = _gallery;
    if (g == null || !g.open || e.isMine) return;
    setState(() => _busy = e.participationId);
    try {
      if (g.myVote == e.participationId) {
        await _service.unvote(widget.contestId);
      } else {
        await _service.vote(widget.contestId, e.participationId);
      }
      await _load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err is AiVotesException ? err.message : "Couldn't save your vote.")));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  List<GalleryEntry> get _shown {
    final words = _search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final all = _gallery?.entries ?? const <GalleryEntry>[];
    if (words.isEmpty) return all;
    return all.where((e) => words.every(e.creatorName.toLowerCase().contains)).toList();
  }

  String _left(DateTime? at) {
    if (at == null) return '';
    final d = at.difference(DateTime.now());
    if (d.isNegative) return 'Voting closed';
    if (d.inHours >= 24) return '${d.inDays}d ${d.inHours % 24}h left to vote';
    return '${d.inHours}h ${d.inMinutes % 60}m left to vote';
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {Key? key}) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          key: key,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: selected ? AppColors.accent : Colors.white12),
            ),
            child: Text(label,
                style: TextStyle(color: selected ? Colors.white : AppColors.textMuted, fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final g = _gallery;
    final shown = _shown;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        title: Text(g?.title.isNotEmpty == true ? g!.title : (widget.title.isEmpty ? 'Most Liked' : widget.title),
            style: const TextStyle(fontFamily: 'ClashDisplay', fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.accentLight,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Color(0xFF3B1470), Color(0xFF1B2A6B)]),
              ),
              child: Text(
                g == null
                    ? 'Pick your favourite ad 💜'
                    : g.open
                        ? 'Pick the ad you love most. One vote, change it any time. ${_left(g.closesAt)} 💜'
                        : g.closed
                            ? 'Voting is over. The crowd has spoken 👑'
                            : 'Voting opens soon 👀',
                key: const Key('vote-banner'),
                style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('vote-search'),
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _search = v.trim()),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search by creator',
                hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 13.5),
                prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        key: const Key('vote-search-clear'),
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _search = '');
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: _card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              _chip('Most votes', _sort == 'votes', () {
                _sort = 'votes';
                _load();
              }, key: const Key('vote-sort-votes')),
              _chip('Newest', _sort == 'newest', () {
                _sort = 'newest';
                _load();
              }, key: const Key('vote-sort-newest')),
            ]),
            const SizedBox(height: 14),
            if (_error != null)
              _note(_error!, const Key('vote-error'))
            else if (g == null)
              const Padding(padding: EdgeInsets.only(top: 50), child: Center(child: CircularProgressIndicator(color: AppColors.accentLight)))
            else if (shown.isEmpty)
              _note(_search.isNotEmpty ? 'No ads match "$_search".' : 'No ads in this contest yet.', const Key('vote-empty'))
            else
              for (final e in shown) ...[_entry(g, e), const SizedBox(height: 12)],
          ],
        ),
      ),
    );
  }

  Widget _note(String t, Key key) => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Text(t, key: key, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5)),
      );

  Widget _entry(Gallery g, GalleryEntry e) {
    final mine = g.myVote == e.participationId;
    final crown = g.mostLikedId == e.participationId
        ? 'Most Liked 👑'
        : g.leadingId == e.participationId
            ? 'Leading 🔥'
            : null;
    return Container(
      key: Key('vote-entry-${e.participationId}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: mine ? _pink.withValues(alpha: 0.6) : Colors.white10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(e.creatorName.isEmpty ? 'Creator' : e.creatorName,
                style: const TextStyle(fontFamily: 'ClashDisplay', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          if (crown != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: _gold.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
              child: Text(crown, style: const TextStyle(color: _gold, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
        ]),
        const SizedBox(height: 10),
        if (e.videoUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: _playing == e.participationId
                ? AiVideoPlayer(url: e.videoUrl!)
                : GestureDetector(
                    key: Key('vote-play-${e.participationId}'),
                    onTap: () => setState(() => _playing = e.participationId),
                    child: Container(
                      height: 180,
                      color: const Color(0xFF1E1A2B),
                      child: const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 56)),
                    ),
                  ),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Text('${e.votes} vote${e.votes == 1 ? '' : 's'}',
              key: Key('vote-count-${e.participationId}'), style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const Spacer(),
          if (e.isMine)
            const Text('Your ad ✦', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5))
          else if (g.open)
            _busy == e.participationId
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: _pink))
                : TextButton(
                    key: Key('vote-button-${e.participationId}'),
                    onPressed: _busy == null ? () => _vote(e) : null,
                    style: TextButton.styleFrom(
                      backgroundColor: mine ? _pink : Colors.transparent,
                      foregroundColor: mine ? Colors.black : _pink,
                      shape: StadiumBorder(side: BorderSide(color: _pink.withValues(alpha: 0.7))),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Text(mine ? 'Your vote 💜' : 'Vote', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
        ]),
      ]),
    );
  }
}
