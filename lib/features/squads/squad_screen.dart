import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/api_client.dart';
import '../../shared/widgets/avatar_widget.dart';
import '../../shared/widgets/framed_avatar.dart';
import '../arcade/pop/pop_palette.dart';
import '../arcade/screens/arcade_screen.dart';
import '../arcade/widgets/game_card.dart';
import '../season/festive_ui.dart';
import '../season/flex_card.dart';
import 'squad_sheets.dart';
import 'squads_service.dart';

/// "ends 25 Dec, 11:59 pm" (the phone's time zone).
String squadEndsLabel(DateTime? at) {
  if (at == null) return '';
  final t = at.toLocal();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return 'ends ${t.day} ${months[t.month - 1]}, $h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'am' : 'pm'}';
}

GameCardData? arcadeGameById(String id) => kArcadeGames.where((g) => g.id == id).firstOrNull;

/// One squad: its season and prizes, the live match, its board (season / week / today, with
/// search; ranked by Aura, no sort, like every Aura Farmers board), the feed and the members.
class SquadScreen extends StatefulWidget {
  final String squadId;
  const SquadScreen({super.key, required this.squadId});

  @override
  State<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends State<SquadScreen> {
  Squad? _squad;
  String? _error;
  SquadBoard? _board;
  SquadMatch? _match;
  List<SquadFeedEvent> _feed = const [];
  String _window = 'season';
  String _myId = '';
  final _search = TextEditingController();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    ApiClient().userId.then((id) {
      if (mounted) setState(() => _myId = id ?? '');
    });
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (_match?.live ?? false)) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = SquadsService.instance;
    final r = await s.get(widget.squadId);
    if (!mounted) return;
    if (!r.ok) return setState(() => _error = r.error);
    setState(() {
      _squad = r.value;
      _error = null;
    });
    final results = await Future.wait([
      s.board(widget.squadId, window: _window),
      s.activeMatch(widget.squadId),
      s.feed(widget.squadId),
    ]);
    if (!mounted) return;
    setState(() {
      _board = results[0] as SquadBoard?;
      _match = results[1] as SquadMatch?;
      _feed = results[2] as List<SquadFeedEvent>;
    });
  }

  Future<void> _setWindow(String w) async {
    if (w == _window) return;
    setState(() {
      _window = w;
      _board = null;
    });
    final b = await SquadsService.instance.board(widget.squadId, window: w);
    if (mounted && _window == w) setState(() => _board = b ?? const SquadBoard());
  }

  Future<void> _startMatch() async {
    final pal = PopPalette.of(context);
    final games = arcadeNewestFirstListed();
    final picked = await showXmasSheet<GameCardData>(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Start a squad match', style: xmasTitle(pal)),
          const SizedBox(height: 6),
          Text('Pick a game. Everyone gets one run in the next 2 hours; the best run wins 50 Aura when 2 or more of you play. Up to 3 matches a day.', style: xmasBody(pal)),
          const SizedBox(height: 12),
          for (final g in games)
            ListTile(
              key: Key('squad-match-game-${g.id}'),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              leading: CircleAvatar(backgroundColor: GameCard.accentOf(g), child: Icon(g.icon, color: Colors.white, size: 20)),
              title: Text(g.title, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700)),
              subtitle: Text(g.eyebrow, style: TextStyle(color: pal.mute, fontSize: 12)),
              onTap: () => Navigator.pop(ctx, g),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final r = await SquadsService.instance.startMatch(widget.squadId, picked.id);
    if (!mounted) return;
    if (r.ok) {
      setState(() => _match = r.value);
      xmasSnack(messenger, 'Match on: ${picked.title}. Lock in 😤');
    } else {
      xmasSnack(messenger, r.error!);
      if (r.status == 409) _load();
    }
  }

  void _playRun(SquadMatch m) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ArcadeScreen(initialGameId: m.gameId))).then((_) {
      if (mounted) _load();
    });
  }

  Future<void> _leave() async {
    final squad = _squad!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Leave ${squad.name}?'),
        content: Text(
          squad.isOwner && squad.members.length > 1
              ? 'The longest member becomes the owner. Your Aura stays yours.'
              : squad.members.length <= 1
              ? "You're the last one in, so the squad will be deleted."
              : 'You can join again with the code while there is room.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          TextButton(
            key: const Key('squad-leave-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave', style: TextStyle(color: Xmas.berry)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final r = await SquadsService.instance.leave(squad.id);
    if (!mounted) return;
    if (r.ok) {
      Navigator.pop(context);
      xmasSnack(messenger, 'You left ${squad.name}.');
    } else {
      xmasSnack(messenger, r.error!);
    }
  }

  Future<void> _kick(SquadMember m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Remove ${m.displayName}?'),
        content: const Text('They leave the squad and its board. They can join again with the code.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            key: const Key('squad-kick-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove', style: TextStyle(color: Xmas.berry)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final r = await SquadsService.instance.kick(widget.squadId, m.userId);
    if (!mounted) return;
    xmasSnack(messenger, r.ok ? '${m.displayName} was removed.' : r.error!);
    if (r.ok) _load();
  }

  Future<void> _rename() async {
    final squad = _squad!;
    final ctrl = TextEditingController(text: squad.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Rename squad'),
        content: TextField(key: const Key('squad-rename-field'), controller: ctrl, maxLength: SquadLimits.maxName, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final err = SquadLimits.nameError(name);
    if (err != null) return xmasSnack(messenger, err);
    final r = await SquadsService.instance.rename(squad.id, name);
    if (!mounted) return;
    if (r.ok) {
      setState(() => _squad = r.value);
    } else {
      xmasSnack(messenger, r.error!);
    }
  }

  void _flexRank(SquadRow me) {
    final squad = _squad!;
    showFlexCard(
      context,
      FlexCardData(
        kind: FlexKind.squadRank,
        headline: '#${me.rank} in ${squad.name}',
        detail: '${me.score} Aura this ${_window == 'season' ? 'season' : _window == 'week' ? 'week' : 'day'}',
        name: me.displayName,
        avatar: me.avatar,
        frame: me.frame,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final squad = _squad;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pal.overlay,
      child: Scaffold(
        backgroundColor: pal.page,
        body: SafeArea(
          child: squad == null
              ? _error != null
                    ? _ErrorView(message: _error!, onRetry: _load)
                    : const Center(child: CircularProgressIndicator(color: PopPalette.purple))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: PopPalette.purple,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                    children: [
                      _header(pal, squad),
                      const SizedBox(height: 14),
                      _prizes(pal, squad.season),
                      const SizedBox(height: 12),
                      _matchCard(pal, squad),
                      const SizedBox(height: 18),
                      _boardSection(pal),
                      const SizedBox(height: 18),
                      _feedSection(pal),
                      const SizedBox(height: 18),
                      _membersSection(pal, squad),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _header(PopPalette pal, Squad squad) {
    final season = squad.season;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
              icon: Icon(Icons.arrow_back_ios_new_rounded, color: pal.ink, size: 20),
            ),
            const Spacer(),
            if (squad.isOwner)
              IconButton(
                key: const Key('squad-rename'),
                tooltip: 'Rename squad',
                onPressed: _rename,
                icon: Icon(Icons.edit_rounded, color: pal.mute, size: 20),
              ),
            TextButton.icon(
              key: const Key('squad-invite'),
              onPressed: squad.full ? null : () => shareSquadInvite(context, name: squad.name, code: squad.code, url: squad.inviteUrl),
              style: TextButton.styleFrom(backgroundColor: pal.raised, shape: const StadiumBorder()),
              icon: const Icon(Icons.person_add_alt_1_rounded, color: PopPalette.purple, size: 18),
              label: Text(squad.full ? 'Full' : 'Invite', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        Text(squad.name, key: const Key('squad-name'), style: xmasTitle(pal, size: 28)),
        const SizedBox(height: 4),
        Text(
          [
            if (season.name.isNotEmpty) season.name,
            if (season.endsAt != null) squadEndsLabel(season.endsAt),
            if (season.endsAt != null) squadSeasonLeft(season.endsAt),
          ].join(' · '),
          style: xmasBody(pal, size: 13),
        ),
        Text('Code ${squad.code} · ${squad.members.length}/${squad.maxMembers} in', style: xmasBody(pal, size: 13)),
      ],
    );
  }

  Widget _prizes(PopPalette pal, SquadSeasonInfo season) {
    final prizes = season.prizes.isEmpty
        ? const [SquadPrize(rank: 1, aura: 500, frame: 'gold'), SquadPrize(rank: 2, aura: 250), SquadPrize(rank: 3, aura: 100)]
        : season.prizes;
    return XmasCard(
      key: const Key('squad-prizes'),
      border: Xmas.gold.withValues(alpha: .45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Squad prizes 🏆', style: xmasTitle(pal, size: 17))),
              const SizedBox(width: 8),
              Flexible(
                child: Text('Paid by Aura Arena', maxLines: 1, overflow: TextOverflow.ellipsis, style: xmasBody(pal, size: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final p in prizes)
                Text(
                  '#${p.rank}  ${p.aura} Aura${p.frame == 'gold' ? ' + Gold frame' : ''}',
                  style: xmasBody(pal, size: 14, color: p.rank == 1 ? Xmas.goldText(pal) : pal.ink, weight: FontWeight.w700),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Pays out when ${season.minActiveMembers}+ members farmed Aura this season.', style: xmasBody(pal, size: 12)),
        ],
      ),
    );
  }

  Widget _matchCard(PopPalette pal, Squad squad) {
    final m = _match;
    if (m == null || !m.live) {
      return XmasCard(
        key: const Key('squad-match-none'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Squad match', style: xmasTitle(pal, size: 17)),
                  const SizedBox(height: 4),
                  Text(
                    m?.winnerName != null ? 'Last match: ${m!.winnerName} took the W.' : 'One game, one run each. Best run wins 50 Aura (2+ players).',
                    style: xmasBody(pal, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            TextButton(
              key: const Key('squad-match-start'),
              onPressed: _startMatch,
              style: TextButton.styleFrom(backgroundColor: PopPalette.purple, shape: const StadiumBorder()),
              child: const Text('Start', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    }
    final game = arcadeGameById(m.gameId);
    final countdown = squadCountdown(m.endsAt);
    return XmasCard(
      key: const Key('squad-match-live'),
      border: PopPalette.purple.withValues(alpha: .6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Squad match: ${game?.title ?? m.gameId}', style: xmasTitle(pal, size: 17)),
          const SizedBox(height: 4),
          Text(
            'Everyone gets one run. ${m.played} of ${m.members == 0 ? squad.members.length : m.members} played · ends in $countdown',
            key: const Key('squad-match-status'),
            style: xmasBody(pal, size: 13),
          ),
          const SizedBox(height: 12),
          if (m.myScore != null)
            Text(
              'Your run: ${m.myScore} ✓',
              key: const Key('squad-match-my-run'),
              style: xmasBody(pal, color: Xmas.pineText(pal), weight: FontWeight.w700),
            )
          else
            XmasButton(key: const Key('squad-match-play'), label: 'Play your run', icon: Icons.play_arrow_rounded, onTap: () => _playRun(m)),
        ],
      ),
    );
  }

  Widget _boardSection(PopPalette pal) {
    final board = _board;
    final rows = board == null ? const <SquadRow>[] : searchSquadRows(board.rows, _search.text);
    final me = board?.me;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: pal.panel, borderRadius: BorderRadius.circular(999)),
          child: Row(
            children: [
              for (final (w, label) in const [('season', 'This season'), ('week', 'This week'), ('today', 'Today')])
                Expanded(
                  child: GestureDetector(
                    key: Key('squad-window-$w'),
                    onTap: () => _setWindow(w),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _window == w ? pal.ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _window == w ? pal.page : pal.mute,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('squad-board-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          style: TextStyle(color: pal.ink),
          cursorColor: PopPalette.purple,
          decoration: InputDecoration(
            hintText: 'Search the squad',
            hintStyle: TextStyle(color: pal.mute),
            prefixIcon: Icon(Icons.search_rounded, color: pal.mute),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('squad-board-search-clear'),
                    tooltip: 'Clear search',
                    icon: Icon(Icons.close_rounded, color: pal.mute),
                    onPressed: () => setState(_search.clear),
                  ),
            filled: true,
            fillColor: pal.panel,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 10),
        if (board == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: PopPalette.purple)))
        else if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              _search.text.trim().isNotEmpty ? 'No one in the squad matches "${_search.text.trim()}"' : 'No Aura farmed yet. Be the first 🔥',
              key: const Key('squad-board-empty'),
              textAlign: TextAlign.center,
              style: xmasBody(pal),
            ),
          )
        else
          for (final r in rows) _row(pal, r, isMe: r.userId == _myId || r.userId == me?.userId),
        if (me != null && board != null && board.rows.isNotEmpty && board.rows.first.userId != me.userId && me.rank > 1) ...[
          const SizedBox(height: 4),
          Text(
            "You're #${me.rank}, ${board.rows.first.score - me.score} Aura behind ${board.rows.first.displayName}",
            key: const Key('squad-gap'),
            textAlign: TextAlign.center,
            style: xmasBody(pal, size: 13, color: pal.ink, weight: FontWeight.w600),
          ),
        ],
        if (me != null && me.rank > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: XmasTextButton(key: const Key('squad-flex-rank'), label: 'Flex your rank ✦', onTap: () => _flexRank(me)),
          ),
      ],
    );
  }

  Widget _row(PopPalette pal, SquadRow r, {required bool isMe}) {
    final medal = switch (r.rank) {
      1 => Xmas.goldText(pal),
      _ => isMe ? pal.ink : pal.mute,
    };
    return Container(
      key: Key('squad-row-${r.userId}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? pal.raised : pal.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isMe ? Xmas.lilac.withValues(alpha: .7) : pal.ink.withValues(alpha: .06)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text('${r.rank}', style: TextStyle(color: medal, fontWeight: FontWeight.w700, fontSize: 16, fontFamily: 'ClashDisplay')),
          ),
          FramedAvatar(
            size: 34,
            frame: r.frame,
            child: AvatarWidget(photoUrl: r.avatar, fallbackText: r.displayName.isEmpty ? 'P' : r.displayName[0].toUpperCase(), radius: 17),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isMe ? '${r.displayName} · You' : r.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
          ),
          Text('${r.score}', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700, fontSize: 16, fontFamily: 'ClashDisplay')),
          Text(' Aura', style: TextStyle(color: pal.mute, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _feedSection(PopPalette pal) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Squad feed', style: xmasTitle(pal, size: 18)),
      const SizedBox(height: 8),
      XmasCard(
        key: const Key('squad-feed'),
        child: _feed.isEmpty
            ? Text("Quiet in here. Play a game and you're the headline 👀", style: xmasBody(pal, size: 13.5))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in _feed.take(15))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(e.text.isEmpty ? '${e.userName} ${e.type}' : e.text, style: xmasBody(pal, size: 13.5, color: pal.ink)),
                    ),
                ],
              ),
      ),
    ],
  );

  Widget _membersSection(PopPalette pal, Squad squad) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Members · ${squad.members.length}/${squad.maxMembers}', style: xmasTitle(pal, size: 18)),
      const SizedBox(height: 8),
      for (final m in squad.members)
        Container(
          key: Key('squad-member-${m.userId}'),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: pal.panel, borderRadius: BorderRadius.circular(18)),
          child: Row(
            children: [
              FramedAvatar(
                size: 34,
                frame: m.frame,
                child: AvatarWidget(photoUrl: m.avatar, fallbackText: m.displayName.isEmpty ? 'P' : m.displayName[0].toUpperCase(), radius: 17),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${m.displayName}${m.userId == squad.ownerId ? ' · owner' : ''}',
                  style: TextStyle(color: pal.ink, fontWeight: FontWeight.w600),
                ),
              ),
              if (squad.isOwner && m.userId != squad.ownerId && m.userId != _myId)
                IconButton(
                  key: Key('squad-kick-${m.userId}'),
                  tooltip: 'Remove ${m.displayName}',
                  icon: Icon(Icons.person_remove_rounded, color: Xmas.berryText(pal), size: 20),
                  onPressed: () => _kick(m),
                ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      XmasTextButton(key: const Key('squad-leave'), label: 'Leave squad', onTap: _leave),
    ],
  );
}

/// The games a squad match can be on: every listed game, newest first.
List<GameCardData> arcadeNewestFirstListed() {
  final games = arcadeListedGames;
  final indexed = [for (var i = 0; i < games.length; i++) (i, games[i])];
  indexed.sort((a, b) {
    final c = (kArcadeAddedOn[b.$2.id] ?? '').compareTo(kArcadeAddedOn[a.$2.id] ?? '');
    return c != 0 ? c : b.$1.compareTo(a.$1);
  });
  return [for (final e in indexed) e.$2];
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, key: const Key('squad-error'), textAlign: TextAlign.center, style: xmasBody(pal, color: pal.ink)),
            const SizedBox(height: 16),
            XmasTextButton(label: 'Try again', onTap: onRetry),
            XmasTextButton(label: 'Back', onTap: () => Navigator.maybePop(context)),
          ],
        ),
      ),
    );
  }
}
