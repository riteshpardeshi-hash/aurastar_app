import 'package:flutter/material.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../services/arcade_progress_service.dart';
import '../services/arcade_score_api.dart';
import '../widgets/game_card.dart';
import '../games/aura_flash_tap_game.dart';
import '../games/catch_the_aura_game.dart';
import '../games/swipe_direction_rush_game.dart';
import '../games/pattern_rush_game.dart';
import '../games/blink_memory_game.dart';
import '../games/rule_breaker_game.dart';
import '../games/glow_hunt_game.dart';
import '../games/perfect_stop_game.dart';
import '../games/odd_shade_game.dart';
import '../games/number_hunt_game.dart';
import '../games/color_clash_game.dart';
import '../games/true_or_false_game.dart';
import '../games/echo_sequence_game.dart';
import '../games/unscramble_game.dart';
import '../games/dot_count_game.dart';
import '../games/target_sum_game.dart';

typedef ArcadeGameBuilder = Widget Function(int best, VoidCallback onBack, void Function(int) onFinish);

/// Each game's screen, by its id in [kArcadeGames].
final Map<String, ArcadeGameBuilder> kArcadeGameScreens = {
  'aura-flash-tap': (b, back, fin) => AuraFlashTapGame(bestScore: b, onBack: back, onFinish: fin),
  'catch-the-aura': (b, back, fin) => CatchTheAuraGame(bestScore: b, onBack: back, onFinish: fin),
  'swipe-direction-rush': (b, back, fin) => SwipeDirectionRushGame(bestScore: b, onBack: back, onFinish: fin),
  'glow-hunt': (b, back, fin) => GlowHuntGame(bestScore: b, onBack: back, onFinish: fin),
  'perfect-stop': (b, back, fin) => PerfectStopGame(bestScore: b, onBack: back, onFinish: fin),
  'odd-shade': (b, back, fin) => OddShadeGame(bestScore: b, onBack: back, onFinish: fin),
  'number-hunt': (b, back, fin) => NumberHuntGame(bestScore: b, onBack: back, onFinish: fin),
  'color-clash': (b, back, fin) => ColorClashGame(bestScore: b, onBack: back, onFinish: fin),
  'pattern-rush': (b, back, fin) => PatternRushGame(bestScore: b, onBack: back, onFinish: fin),
  'blink-memory': (b, back, fin) => BlinkMemoryGame(bestScore: b, onBack: back, onFinish: fin),
  'rule-breaker': (b, back, fin) => RuleBreakerGame(bestScore: b, onBack: back, onFinish: fin),
  'true-or-false': (b, back, fin) => TrueOrFalseGame(bestScore: b, onBack: back, onFinish: fin),
  'echo-sequence': (b, back, fin) => EchoSequenceGame(bestScore: b, onBack: back, onFinish: fin),
  'unscramble': (b, back, fin) => UnscrambleGame(bestScore: b, onBack: back, onFinish: fin),
  'dot-count': (b, back, fin) => DotCountGame(bestScore: b, onBack: back, onFinish: fin),
  'target-sum': (b, back, fin) => TargetSumGame(bestScore: b, onBack: back, onFinish: fin),
};

/// The line shown after a run: what it earned, or why it earned nothing.
String arcadeRunMessage(int score, ArcadeRunResult? result) {
  if (result == null) return 'Score $score saved on this phone. It will be sent when you are online.';
  if (result.held) return 'New best $score saved. Aura from games is on hold for your account.';
  if (result.auraGained > 0) {
    return '+${result.auraGained} Aura · new best ${result.bestScore} / 100';
  }
  return 'Best stays ${result.bestScore} / 100. Beat it to earn more Aura.';
}

/// How the game list can be ordered (the list-page rule: search + sort).
enum ArcadeSort {
  featured('Featured'),
  nameAz('Name A–Z'),
  nameZa('Name Z–A'),
  bestScore('Best score'),
  notPlayed('Not played today');

  final String label;
  const ArcadeSort(this.label);
}

/// The games to show: in [category] (null = all), matching every word of [query] (any order,
/// any case) in the title, kind, description or category, in [sort] order. Ties keep the
/// catalogue order.
List<GameCardData> arcadeGamesFor({
  String? category,
  String query = '',
  ArcadeSort sort = ArcadeSort.featured,
  ArcadeProgress progress = const ArcadeProgress(),
}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final order = {for (var i = 0; i < kArcadeGames.length; i++) kArcadeGames[i].id: i};
  final games =
      kArcadeGames.where((g) {
        if (category != null && g.category != category) return false;
        final text = '${g.title} ${g.eyebrow} ${g.description} ${g.category}'.toLowerCase();
        return words.every(text.contains);
      }).toList();
  int byOrder(GameCardData a, GameCardData b) => order[a.id]!.compareTo(order[b.id]!);
  int Function(GameCardData, GameCardData) primary = switch (sort) {
    ArcadeSort.featured => (a, b) => 0,
    ArcadeSort.nameAz => (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    ArcadeSort.nameZa => (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
    ArcadeSort.bestScore => (a, b) => (progress.bestScores[b.id] ?? 0).compareTo(progress.bestScores[a.id] ?? 0),
    ArcadeSort.notPlayed =>
      (a, b) =>
          (progress.completedToday.contains(a.id) ? 1 : 0).compareTo(progress.completedToday.contains(b.id) ? 1 : 0),
  };
  games.sort((a, b) {
    final c = primary(a, b);
    return c != 0 ? c : byOrder(a, b);
  });
  return games;
}

class ArcadeScreen extends StatefulWidget {
  final String? initialCategory;
  const ArcadeScreen({super.key, this.initialCategory});

  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> {
  ArcadeProgress _progress = const ArcadeProgress();
  bool _loaded = false;
  late String? _category = widget.initialCategory;
  final _search = TextEditingController();
  ArcadeSort _sort = ArcadeSort.featured;

  static const _bg = Color(0xFF070B18);
  static const _surfaceElevated = Color(0xFF18203A);
  static const _border = Color(0xFF293455);
  static const _text = Color(0xFFF7F8FF);
  static const _textMuted = Color(0xFF9CA8C7);
  static const _violet = Color(0xFF8C6CFF);
  static const _cyan = Color(0xFF48D7FF);
  static const _warning = Color(0xFFFFCE67);
  static const _accent = Color(0xFF7B2CBF);

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    final p = await ArcadeProgressService.load();
    if (!mounted) return;
    setState(() {
      _progress = p;
      _loaded = true;
    });
    // Runs that couldn't be sent earlier go first, then the server's bests (the source of
    // truth: they follow the player to any phone).
    await ArcadeScoreApi.flushPending();
    final server = await ArcadeScoreApi.fetchBests();
    if (server == null || !mounted) return;
    final merged = _progress.withServerBests(server);
    setState(() => _progress = merged);
    await ArcadeProgressService.save(merged);
  }

  /// A run finished with [score] out of 100: kept on the phone (today's progress, streak), then
  /// sent to the server, which credits a new best's gain as Aura. The answer shows as a bar
  /// over the game's result.
  Future<void> _recordScore(String gameId, int score, [ValueNotifier<int>? bestShown]) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final updated = _progress.withScore(gameId, score);
    if (mounted) setState(() => _progress = updated);
    _showBest(bestShown, updated.bestScores[gameId]);
    await ArcadeProgressService.save(updated);
    final result = await ArcadeScoreApi.submit(gameId, score);
    if (result != null && result.bestScore > (_progress.bestScores[gameId] ?? 0) && mounted) {
      final synced = _progress.withServerBests({gameId: result.bestScore});
      setState(() => _progress = synced);
      await ArcadeProgressService.save(synced);
    }
    if (result != null) _showBest(bestShown, result.bestScore);
    messenger?.showSnackBar(
      SnackBar(
        key: const Key('arcade-aura-result'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text(arcadeRunMessage(score, result)),
      ),
    );
  }

  void _openGame(String gameId) {
    final screen = kArcadeGameScreens[gameId];
    if (screen == null) return;
    // The game's "BEST" follows a new best while it stays open (PLAY AGAIN), not just the best
    // it opened with: the game is rebuilt with the new value and keeps its own state.
    final best = ValueNotifier<int>(_progress.bestScores[gameId] ?? 0);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder:
            (_) => ValueListenableBuilder<int>(
              valueListenable: best,
              builder:
                  (_, value, _) =>
                      screen(value, () => Navigator.pop(context), (score) => _recordScore(gameId, score, best)),
            ),
      ),
    );
  }

  /// Raises the open game's "BEST" to [value] (never lowers it). The notifier holds no
  /// resources, so it is simply dropped with the game's route.
  void _showBest(ValueNotifier<int>? shown, int? value) {
    if (shown == null || value == null || value <= shown.value) return;
    shown.value = value;
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(backgroundColor: _bg, body: Center(child: CircularProgressIndicator(color: _accent)));
    }

    final category = _category;
    final visibleGames = arcadeGamesFor(category: category);
    final shownGames = arcadeGamesFor(category: category, query: _search.text, sort: _sort, progress: _progress);
    // Only the best score in each game counts, so the Aura the arcade has paid is their sum.
    final arcadeAura = visibleGames.fold<int>(0, (sum, g) => sum + (_progress.bestScores[g.id] ?? 0));
    final reflexCount = kArcadeGames.where((g) => g.category == 'Aura Arcade').length;
    final iqCount = kArcadeGames.where((g) => g.category == 'Aura IQ').length;

    final completedVisible = visibleGames.where((g) => _progress.completedToday.contains(g.id)).length;

    final headerAccent = category == 'Aura IQ' ? _cyan : _violet;
    final eyebrow = category ?? 'AURA ARENA';
    final title = category ?? 'Daily Arcade';
    final subtitle =
        category == 'Aura Arcade'
            ? '$reflexCount reflex games. One sharper you.'
            : category == 'Aura IQ'
            ? '$iqCount brain games. Train your mind daily.'
            : '${kArcadeGames.length} quick challenges. One sharper you.';

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Back button ─────────────────────────────────────────────────
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Icon(Icons.arrow_back_ios_new_rounded, color: headerAccent, size: 22),
              ),
              const SizedBox(height: 18),
              // ── Header ──────────────────────────────────────────────────────
              Text(eyebrow.toUpperCase(), style: AppTextStyles.eyebrow.copyWith(color: headerAccent)),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.heroTitle.copyWith(color: _text),
              ),
              const SizedBox(height: 8),
              Text(subtitle, style: const TextStyle(color: _textMuted, fontSize: 16, fontFamily: 'SpaceGrotesk')),

              // ── Daily Pulse card ────────────────────────────────────────────
              const SizedBox(height: 26),
              Container(
                constraints: const BoxConstraints(minHeight: 92),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _surfaceElevated,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('DAILY PULSE', style: AppTextStyles.eyebrow.copyWith(color: headerAccent)),
                        const SizedBox(height: 7),
                        Text(
                          '$completedVisible / ${visibleGames.length} complete',
                          style: const TextStyle(
                            color: _text,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'SpaceGrotesk',
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$arcadeAura / ${visibleGames.length * 100} Aura earned',
                          key: const Key('arcade-aura-total'),
                          style: const TextStyle(color: _warning, fontSize: 13, fontFamily: 'SpaceGrotesk'),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                      decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(16)),
                      child: Column(
                        children: [
                          Text(
                            '${_progress.streak}',
                            style: const TextStyle(
                              color: _warning,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'ClashDisplay',
                              wordSpacing: 5,
                            ),
                          ),
                          const Text(
                            'DAY STREAK',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                              fontFamily: 'SpaceGrotesk',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Filter, search, sort ────────────────────────────────────────
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (label, value) in const [('All', null), ('Reflex', 'Aura Arcade'), ('Brain', 'Aura IQ')])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _Chip(
                          key: Key('arcade-filter-${value ?? 'all'}'),
                          label: label,
                          selected: _category == value,
                          onTap: () => setState(() => _category = value),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('arcade-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(color: _text, fontFamily: 'SpaceGrotesk'),
                      decoration: InputDecoration(
                        hintText: 'Search games',
                        hintStyle: const TextStyle(color: _textMuted),
                        prefixIcon: const Icon(Icons.search_rounded, color: _textMuted),
                        suffixIcon:
                            _search.text.isEmpty
                                ? null
                                : IconButton(
                                  key: const Key('arcade-search-clear'),
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded, color: _textMuted),
                                  onPressed: () => setState(_search.clear),
                                ),
                        filled: true,
                        fillColor: _surfaceElevated,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: _border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: _border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<ArcadeSort>(
                    key: const Key('arcade-sort'),
                    tooltip: 'Sort games',
                    initialValue: _sort,
                    color: _surfaceElevated,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onSelected: (s) => setState(() => _sort = s),
                    itemBuilder:
                        (_) => [
                          for (final s in ArcadeSort.values)
                            PopupMenuItem(
                              key: Key('arcade-sort-${s.name}'),
                              value: s,
                              child: Text(s.label, style: const TextStyle(color: _text, fontFamily: 'SpaceGrotesk')),
                            ),
                        ],
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: _surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.sort_rounded, color: _textMuted, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            _sort.label,
                            style: const TextStyle(color: _text, fontSize: 12, fontFamily: 'SpaceGrotesk'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // ── Game list ───────────────────────────────────────────────────
              const SizedBox(height: 16),
              if (shownGames.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No games match "${_search.text.trim()}"',
                      key: const Key('arcade-empty'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _textMuted, fontSize: 15, fontFamily: 'SpaceGrotesk'),
                    ),
                  ),
                ),
              ...shownGames.map(
                (game) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GameCard(
                    key: Key('arcade-game-${game.id}'),
                    game: game,
                    bestScore: _progress.bestScores[game.id] ?? 0,
                    completed: _progress.completedToday.contains(game.id),
                    onTap: () => _openGame(game.id),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF4F1FF) : const Color(0xFF18203A),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? Colors.transparent : const Color(0xFF293455)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFF120C22) : const Color(0xFF9CA8C7),
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ),
      ),
    );
  }
}
