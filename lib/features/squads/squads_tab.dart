import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/theme/app_colors.dart';
import '../leaderboard/widgets/leaderboard_widgets.dart';
import '../season/season_config.dart';
import '../season/season_service.dart';
import 'squad_screen.dart';
import 'squad_sheets.dart';
import 'squads_service.dart';

/// Aura Farmers' Squads tab (ADR 049): your squads (open one for its board, match and feed),
/// New squad / Join, and the public squad board, ranked by the members' season Aura with
/// search only (no sort, like every Aura Farmers board).
class SquadsTab extends StatefulWidget {
  const SquadsTab({super.key});

  @override
  State<SquadsTab> createState() => _SquadsTabState();
}

class _SquadsTabState extends State<SquadsTab> with AutomaticKeepAliveClientMixin {
  static const _pageSize = 30;

  List<SquadSummary>? _mine;
  bool _mineFailed = false;
  final List<PublicSquadRow> _board = [];
  PublicSquadRow? _me;
  int _total = 0;
  int _page = 1;
  bool _boardLoading = true;
  bool _boardFailed = false;
  int _request = 0;
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    SquadsService.instance.changed.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    SquadsService.instance.changed.removeListener(_reload);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    _loadMine();
    _loadBoard(reset: true);
  }

  Future<void> _loadMine() async {
    final mine = await SquadsService.instance.mySquads();
    if (!mounted) return;
    setState(() {
      _mineFailed = mine == null;
      _mine = mine ?? _mine;
    });
  }

  Future<void> _loadBoard({bool reset = false}) async {
    final req = ++_request;
    final page = reset ? 1 : _page + 1;
    setState(() {
      _boardLoading = true;
      if (reset) _boardFailed = false;
    });
    final b = await SquadsService.instance.publicBoard(page: page, limit: _pageSize, search: _search.text);
    if (!mounted || req != _request) return;
    setState(() {
      _boardLoading = false;
      if (b == null) {
        _boardFailed = reset;
        return;
      }
      if (reset) _board.clear();
      _board.addAll(b.rows);
      _page = page;
      _total = b.total;
      _me = b.me;
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _loadBoard(reset: true));
    setState(() {});
  }

  Future<void> _open(String id) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SquadScreen(squadId: id)));
    if (mounted) _reload();
  }

  Future<void> _create() async {
    final s = await showCreateSquadSheet(context);
    if (s != null && mounted) _open(s.id);
  }

  Future<void> _join() async {
    final s = await showJoinSquadSheet(context);
    if (s != null && mounted) _open(s.id);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ValueListenableBuilder<SeasonConfig>(
      valueListenable: SeasonService.instance.config,
      builder: (context, season, _) {
        if (!season.squadsEnabled) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Squads are taking a break. Back soon 👀',
                key: Key('squads-off'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 15),
              ),
            ),
          );
        }
        return RefreshIndicator(
          color: lbAccent,
          onRefresh: () async => _reload(),
          child: ListView(
            key: const Key('squads-tab'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: [
              _mySquads(),
              const SizedBox(height: 22),
              const Text(
                'Squad board',
                style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay', wordSpacing: 4),
              ),
              const Text('Squads ranked by their members\' Aura this season', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              const SizedBox(height: 10),
              LbSearchField(
                key: const Key('squads-board-search'),
                controller: _search,
                hint: 'Search squads',
                onChanged: _onSearch,
                onClear: () {
                  _search.clear();
                  _loadBoard(reset: true);
                },
              ),
              const SizedBox(height: 10),
              ..._boardRows(),
            ],
          ),
        );
      },
    );
  }

  Widget _mySquads() {
    final mine = _mine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Your squads',
                style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay', wordSpacing: 4),
              ),
            ),
            _pill('Join', const Key('squads-join'), _join, filled: false),
            const SizedBox(width: 8),
            _pill('New squad', const Key('squads-new'), (mine?.length ?? 0) >= SquadLimits.maxSquads ? null : _create),
          ],
        ),
        const SizedBox(height: 10),
        if (mine == null && !_mineFailed)
          const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: lbAccent)))
        else if (mine == null)
          _note("Couldn't load your squads. Pull to try again.", const Key('squads-mine-error'))
        else if (mine.isEmpty)
          _note('No squad yet. Start one with your friends or join with a code. Your own leaderboard, your own prizes 🎄', const Key('squads-mine-empty'))
        else
          for (final s in mine) _squadTile(s),
        if (mine != null && mine.length >= SquadLimits.maxSquads)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('3 squads is the max. Leave one to start another.', style: TextStyle(color: AppColors.textFaint, fontSize: 12)),
          ),
      ],
    );
  }

  Widget _squadTile(SquadSummary s) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: lbCard,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: Key('squads-mine-${s.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(s.id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: lbLine)),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: lbAccent.withValues(alpha: .25), borderRadius: BorderRadius.circular(14)),
                child: const Text('🎄', style: TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(
                      [
                        '${s.members} in',
                        if (s.season.name.isNotEmpty) s.season.name,
                        if (s.season.endsAt != null) squadSeasonLeft(s.season.endsAt),
                      ].join(' · '),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (s.myRank != null)
                Text('#${s.myRank}', style: const TextStyle(color: lbGold, fontWeight: FontWeight.w700, fontSize: 17, fontFamily: 'ClashDisplay')),
              const Icon(Icons.chevron_right_rounded, color: Colors.white30),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _boardRows() {
    if (_boardFailed) return [_note("Couldn't load the squad board. Pull to try again.", const Key('squads-board-error'))];
    if (_board.isEmpty && _boardLoading) {
      return const [Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: lbAccent)))];
    }
    if (_board.isEmpty) {
      final q = _search.text.trim();
      return [
        _note(
          q.isEmpty ? 'No squads on the board yet. Yours could be #1 🐐' : 'No squads match "$q"',
          const Key('squads-board-empty'),
        ),
      ];
    }
    final me = _me;
    return [
      for (final r in _board) _boardRow(r, mine: me != null && r.squadId == me.squadId),
      if (_board.length < _total)
        TextButton(
          key: const Key('squads-board-more'),
          onPressed: _boardLoading ? null : () => _loadBoard(),
          child: const Text('Load more', style: TextStyle(color: AppColors.accentLight)),
        ),
      if (me != null && !_board.any((r) => r.squadId == me.squadId)) ...[
        const SizedBox(height: 6),
        _boardRow(me, mine: true),
      ],
    ];
  }

  Widget _boardRow(PublicSquadRow r, {bool mine = false}) => Container(
    key: Key('squads-board-${r.squadId}'),
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: mine ? const Color(0xFF241A3D) : lbCard,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: mine ? const Color(0xFFC4A6FF).withValues(alpha: .5) : lbLine),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(
            '${r.rank}',
            style: TextStyle(
              color: switch (r.rank) {
                1 => lbGold,
                2 => lbSilver,
                3 => lbBronze,
                _ => AppColors.textMuted,
              },
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: Text(
            mine ? '${r.name} · yours' : r.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
        Text('${r.members} 👥  ', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        Text(lbThousands(r.score), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
        const Text(' Aura', style: TextStyle(color: AppColors.textFaint, fontSize: 11)),
      ],
    ),
  );

  Widget _note(String text, Key key) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(text, key: key, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.4)),
  );

  Widget _pill(String label, Key key, VoidCallback? onTap, {bool filled = true}) => Opacity(
    opacity: onTap == null ? .45 : 1,
    child: Material(
      color: filled ? const Color(0xFFF4F1FF) : lbCard,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: filled ? null : Border.all(color: lbLine)),
          child: Text(
            label,
            style: TextStyle(color: filled ? const Color(0xFF120C22) : Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
      ),
    ),
  );
}
