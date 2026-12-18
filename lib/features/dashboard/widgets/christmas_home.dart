import 'package:flutter/material.dart';

import '../../../core/services/category_store.dart';
import '../../../core/services/challenges_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../arcade/services/arcade_progress_service.dart';
import '../../arcade/widgets/game_card.dart';
import '../../challenges/screens/challenge_detail.dart';
import '../../season/festive_ui.dart';
import '../../season/season_config.dart';
import '../../season/season_service.dart';
import '../../squads/squad_screen.dart';
import '../../squads/squad_sheets.dart';
import '../../squads/squads_service.dart';

/// Home's Christmas pieces (ADR 049). Home is always dark, so these use the dark palette.

/// Shows [builder]'s widget only while the season is active.
class WhileSeason extends StatelessWidget {
  final WidgetBuilder builder;
  final bool squads;
  const WhileSeason({super.key, required this.builder}) : squads = false;

  /// Shows it while Squads are enabled (year-round, unless the admin turns them off).
  const WhileSeason.squads({super.key, required this.builder}) : squads = true;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<SeasonConfig>(
    valueListenable: SeasonService.instance.config,
    builder: (context, s, _) => (squads ? s.squadsEnabled : s.active) ? builder(context) : const SizedBox.shrink(),
  );
}

/// The three festive tiles under the 12 Days card: Xmas Arcade, Squads, Xmas frame.
class ChristmasTiles extends StatelessWidget {
  final VoidCallback onArcade;
  final VoidCallback onSquads;
  final VoidCallback onFrames;
  const ChristmasTiles({super.key, required this.onArcade, required this.onSquads, required this.onFrames});

  @override
  Widget build(BuildContext context) {
    Widget tile(Key key, String label, IconData icon, Color tint, VoidCallback onTap) => Expanded(
      child: Material(
        color: const Color(0xFF0F0D19),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: .08))),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: tint.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: tint, size: 22),
                ),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Row(
        children: [
          tile(const Key('xmas-tile-arcade'), 'Xmas Arcade', Icons.sports_esports_rounded, const Color(0xFF36DCA2), onArcade),
          const SizedBox(width: 8),
          tile(const Key('xmas-tile-squads'), 'Squads', Icons.groups_rounded, Xmas.lilac, onSquads),
          const SizedBox(width: 8),
          tile(const Key('xmas-tile-frames'), 'Xmas frame', Icons.account_circle_rounded, const Color(0xFFFF6B80), onFrames),
        ],
      ),
    );
  }
}

/// "Your squad": your first squad's standing (rank, gap to #1, #1's prize), or a nudge to
/// start or join one. Reloads when your squads change.
class HomeSquadCard extends StatefulWidget {
  const HomeSquadCard({super.key});

  @override
  State<HomeSquadCard> createState() => _HomeSquadCardState();
}

class _HomeSquadCardState extends State<HomeSquadCard> {
  List<SquadSummary>? _mine;
  SquadBoard? _board;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    SquadsService.instance.changed.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SquadsService.instance.changed.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final mine = await SquadsService.instance.mySquads();
    SquadBoard? board;
    if (mine != null && mine.isNotEmpty) board = await SquadsService.instance.board(mine.first.id);
    if (!mounted) return;
    setState(() {
      _mine = mine;
      _board = board;
      _loaded = true;
    });
  }

  Future<void> _openSquad(String id) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SquadScreen(squadId: id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    // Nothing until we know (no flash of "start a squad" for someone in one), and nothing
    // when the server can't be reached.
    if (!_loaded || mine == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Your squad', style: AppTextStyles.sectionHeader),
              if (mine.isNotEmpty)
                GestureDetector(
                  onTap: () => _openSquad(mine.first.id),
                  child: const Text('Open', style: TextStyle(color: AppColors.accentLight, fontSize: 13, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (mine.isEmpty) _empty(context) else _standing(mine.first),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) => Container(
    key: const Key('home-squad-empty'),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF0F0D19),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: .08)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Your own leaderboard with 2–8 friends. You compete only with each other, and the prizes stay in the squad.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: XmasButton(
                key: const Key('home-squad-new'),
                label: 'New squad',
                onTap: () async {
                  final s = await showCreateSquadSheet(context);
                  if (s != null) _openSquad(s.id);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: XmasButton(
                key: const Key('home-squad-join'),
                label: 'Join',
                color: const Color(0xFF1C1830),
                onTap: () async {
                  final s = await showJoinSquadSheet(context);
                  if (s != null) _openSquad(s.id);
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _standing(SquadSummary s) {
    final board = _board;
    final me = board?.me;
    final top = board == null || board.rows.isEmpty ? null : board.rows.first;
    final prize = s.season.prizes.where((p) => p.rank == 1).firstOrNull;
    final String line;
    if (me == null || me.rank == 0) {
      line = 'Farm some Aura to get on the board 🔥';
    } else if (me.rank == 1) {
      line = "You're #1. Hold it, GOAT 🐐";
    } else {
      line = "You're #${me.rank}, ${top == null ? 0 : top.score - me.score} Aura behind ${top?.displayName ?? '#1'}";
    }
    return Material(
      color: const Color(0xFF0F0D19),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        key: const Key('home-squad-card'),
        borderRadius: BorderRadius.circular(24),
        onTap: () => _openSquad(s.id),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .08))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, fontFamily: 'ClashDisplay', wordSpacing: 4)),
              Text(
                [
                  '${s.members} friends',
                  if (s.season.name.isNotEmpty) s.season.name,
                  if (s.season.endsAt != null) squadSeasonLeft(s.season.endsAt),
                ].join(' · '),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              Text(line, key: const Key('home-squad-line'), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
              if (prize != null)
                Text(
                  '#1 → ${prize.aura} Aura${prize.frame == 'gold' ? ' + Gold frame' : ''}',
                  style: const TextStyle(color: Xmas.gold, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Christmas games in a row, like Home's Arcade row, while the season lists them.
class ChristmasArcadeRow extends StatelessWidget {
  final Future<ArcadeProgress> progress;
  final void Function(String gameId) onPlay;
  final VoidCallback onAll;
  const ChristmasArcadeRow({super.key, required this.progress, required this.onPlay, required this.onAll});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: arcadeSeasonGames,
    builder: (context, listed, _) {
      final games = kArcadeGames.where((g) => g.category == kChristmasCategory && listed.contains(g.id)).toList();
      if (games.isEmpty) return const SizedBox.shrink();
      return Column(
        key: const Key('home-xmas-arcade'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Christmas Arcade 🎄', style: AppTextStyles.sectionHeader),
                GestureDetector(
                  key: const Key('home-xmas-arcade-all'),
                  onTap: onAll,
                  child: const Text('All games', style: TextStyle(color: AppColors.accentLight, fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Text(
              '${games.length} limited games for the season. Only your best counts, up to 100 Aura a game.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ),
          FutureBuilder<ArcadeProgress>(
            future: progress,
            builder: (context, snap) {
              final p = snap.data?.normalized() ?? const ArcadeProgress();
              return SizedBox(
                height: 196,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  itemCount: games.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) {
                    final g = games[i];
                    return SizedBox(
                      width: 150,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: GameCard(
                          key: Key('home-xmas-game-${g.id}'),
                          game: g,
                          bestScore: p.bestScores[g.id] ?? 0,
                          completed: p.completedToday.contains(g.id),
                          tried: p.bestScores.containsKey(g.id),
                          onTap: () => onPlay(g.id),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      );
    },
  );
}

/// The id of the "Christmas" challenge category, if the admin made one (case-insensitive).
String? christmasCategoryId(List<Map<String, dynamic>> categories) {
  for (final c in categories) {
    if ((c['name'] as String? ?? '').trim().toLowerCase() == 'christmas') {
      return (c['_id'] ?? c['id']) as String?;
    }
  }
  return null;
}

/// Christmas challenges in a row (category "Christmas"), while the season is on and there
/// are some. Nothing shows when there is no such category or no challenge in it.
class ChristmasChallengesRow extends StatefulWidget {
  /// Bumped by pull-to-refresh to fetch again.
  final int refreshTick;
  const ChristmasChallengesRow({super.key, this.refreshTick = 0});

  @override
  State<ChristmasChallengesRow> createState() => _ChristmasChallengesRowState();
}

class _ChristmasChallengesRowState extends State<ChristmasChallengesRow> {
  late Future<List<Map<String, dynamic>>> _future = _fetch();

  @override
  void didUpdateWidget(ChristmasChallengesRow old) {
    super.didUpdateWidget(old);
    if (old.refreshTick != widget.refreshTick) _future = _fetch();
  }

  static Future<List<Map<String, dynamic>>> _fetch() async {
    try {
      final id = christmasCategoryId(await CategoryStore.instance.load());
      if (id == null) return const [];
      final raw = await ChallengesService().fetchChallenges(category: id, limit: 10);
      return raw.map(normaliseChallenge).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snap) {
      final list = snap.data ?? const [];
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        key: const Key('home-xmas-challenges'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text('Christmas challenges 🎅', style: AppTextStyles.sectionHeader),
          ),
          SizedBox(
            height: 200,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final c = list[i];
                return GestureDetector(
                  key: Key('home-xmas-challenge-${c['id']}'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ChallengeDetail(
                        source: 'home_christmas',
                        challengeId: c['id'] as String,
                        title: c['title'] as String,
                        instructions: c['instructions'] as String? ?? '',
                        videoUrl: c['videoUrl'] as String? ?? '',
                      ),
                    ),
                  ),
                  child: SizedBox(
                    width: 130,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if ((c['thumbnailUrl'] as String? ?? '').isNotEmpty)
                            AppNetworkImage(c['thumbnailUrl'] as String, fit: BoxFit.cover)
                          else
                            const ColoredBox(color: Xmas.pineDeep),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0xCC000000)],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            right: 10,
                            bottom: 10,
                            child: Text(
                              c['title'] as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
        ],
      );
    },
  );
}
