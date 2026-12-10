import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../retro/arcade_clock.dart';
import '../retro/mini_screens.dart';
import '../retro/pixel_font.dart';
import '../retro/retro_palette.dart';
import '../retro/retro_widgets.dart';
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
import '../games/sports/archery_game.dart';
import '../games/sports/badminton_game.dart';
import '../games/sports/basketball_game.dart';
import '../games/sports/bowling_game.dart';
import '../games/sports/boxing_game.dart';
import '../games/sports/car_racing_game.dart';
import '../games/sports/carrom_game.dart';
import '../games/sports/cricket_super_over_game.dart';
import '../games/sports/darts_game.dart';
import '../games/sports/free_kick_game.dart';
import '../games/sports/goalkeeper_game.dart';
import '../games/sports/golf_putt_game.dart';
import '../games/sports/gully_catch_game.dart';
import '../games/sports/javelin_game.dart';
import '../games/sports/kabaddi_raid_game.dart';
import '../games/sports/kite_fight_game.dart';
import '../games/sports/long_jump_game.dart';
import '../games/sports/penalty_shootout_game.dart';
import '../games/sports/rooftop_runner_game.dart';
import '../games/sports/table_tennis_game.dart';
import '../games/weme/flavour_catch_game.dart';
import '../games/weme/half_half_game.dart';
import '../games/weme/pack_the_crunch_game.dart';
import '../games/weme/pass_the_packet_game.dart';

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
  'rooftop-runner': (b, back, fin) => RooftopRunnerGame(bestScore: b, onBack: back, onFinish: fin),
  'cricket-super-over': (b, back, fin) => CricketSuperOverGame(bestScore: b, onBack: back, onFinish: fin),
  'archery': (b, back, fin) => ArcheryGame(bestScore: b, onBack: back, onFinish: fin),
  'penalty-shootout': (b, back, fin) => PenaltyShootoutGame(bestScore: b, onBack: back, onFinish: fin),
  'basketball': (b, back, fin) => BasketballGame(bestScore: b, onBack: back, onFinish: fin),
  'goalkeeper': (b, back, fin) => GoalkeeperGame(bestScore: b, onBack: back, onFinish: fin),
  'carrom': (b, back, fin) => CarromGame(bestScore: b, onBack: back, onFinish: fin),
  'kite-fight': (b, back, fin) => KiteFightGame(bestScore: b, onBack: back, onFinish: fin),
  'bowling': (b, back, fin) => BowlingGame(bestScore: b, onBack: back, onFinish: fin),
  'darts': (b, back, fin) => DartsGame(bestScore: b, onBack: back, onFinish: fin),
  'table-tennis': (b, back, fin) => TableTennisGame(bestScore: b, onBack: back, onFinish: fin),
  'free-kick': (b, back, fin) => FreeKickGame(bestScore: b, onBack: back, onFinish: fin),
  'car-racing': (b, back, fin) => CarRacingGame(bestScore: b, onBack: back, onFinish: fin),
  'badminton': (b, back, fin) => BadmintonGame(bestScore: b, onBack: back, onFinish: fin),
  'javelin': (b, back, fin) => JavelinGame(bestScore: b, onBack: back, onFinish: fin),
  'long-jump': (b, back, fin) => LongJumpGame(bestScore: b, onBack: back, onFinish: fin),
  'golf-putt': (b, back, fin) => GolfPuttGame(bestScore: b, onBack: back, onFinish: fin),
  'boxing': (b, back, fin) => BoxingGame(bestScore: b, onBack: back, onFinish: fin),
  'kabaddi-raid': (b, back, fin) => KabaddiRaidGame(bestScore: b, onBack: back, onFinish: fin),
  'gully-catch': (b, back, fin) => GullyCatchGame(bestScore: b, onBack: back, onFinish: fin),
  'weme-flavour-catch': (b, back, fin) => FlavourCatchGame(bestScore: b, onBack: back, onFinish: fin),
  'weme-pass-the-packet': (b, back, fin) => PassThePacketGame(bestScore: b, onBack: back, onFinish: fin),
  'weme-pack-the-crunch': (b, back, fin) => PackTheCrunchGame(bestScore: b, onBack: back, onFinish: fin),
  'weme-half-half': (b, back, fin) => HalfHalfGame(bestScore: b, onBack: back, onFinish: fin),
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

/// The daily pick: one game per calendar day, the same for everyone (a hash of the date).
class ArcadeScreenPick {
  ArcadeScreenPick._();

  static GameCardData? of(List<GameCardData> games, DateTime day) {
    if (games.isEmpty) return null;
    final key = '${day.year}-${day.month}-${day.day}';
    var h = 7;
    for (final c in key.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return games[h % games.length];
  }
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

  /// Today's daily pick among [games]: the same game for everyone on a given day.
  static GameCardData? dailyPickOf(List<GameCardData> games, {DateTime? now}) => ArcadeScreenPick.of(games, now ?? DateTime.now());

  /// The pre-game sheet: the game's screen, the player's high score and what's left to win,
  /// then INSERT COIN to start.
  void _openSheet(GameCardData game) {
    final best = _progress.bestScores[game.id] ?? 0;
    final ac = GameCard.accentOf(game);
    final time = ArcadeClock.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SynthPalette.panel,
      barrierColor: Colors.black.withValues(alpha: .7),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder:
          (sheetContext) => SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(color: SynthPalette.line, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.black, width: 3),
                      boxShadow: [BoxShadow(color: ac, spreadRadius: 2), BoxShadow(color: ac.withValues(alpha: .4), blurRadius: 24)],
                    ),
                    child: AspectRatio(
                      aspectRatio: 64 / 40,
                      child: GameScreen(gameId: game.id, accent: ac, time: time, radius: BorderRadius.circular(11)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    switch (game.category) {
                      'WeMe' => game.eyebrow,
                      'Aura IQ' => '${game.eyebrow} · BRAIN',
                      'Sports' => '${game.eyebrow} · SPORTS',
                      _ => '${game.eyebrow} · REFLEX',
                    },
                    style: TextStyle(color: ac, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.6, fontFamily: 'SpaceGrotesk'),
                  ),
                  Text(
                    game.title,
                    style: const TextStyle(color: SynthPalette.ink, fontSize: 25, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 5.5),
                  ),
                  const SizedBox(height: 4),
                  Text(game.description, style: const TextStyle(color: SynthPalette.mute, fontSize: 13.5, fontFamily: 'SpaceGrotesk')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _SheetStat(best > 0 ? best.toString().padLeft(3, '0') : '---', 'high score', SynthPalette.amber),
                      const SizedBox(width: 8),
                      _SheetStat((100 - best).toString().padLeft(3, '0'), 'Aura left', SynthPalette.green),
                      const SizedBox(width: 8),
                      _SheetStat(
                        _progress.completedToday.contains(game.id) ? 'YES' : 'NO',
                        'played today',
                        SynthPalette.ice,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                    decoration: BoxDecoration(
                      color: SynthPalette.purple.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SynthPalette.purple.withValues(alpha: .5), width: 2),
                    ),
                    child: Row(
                      children: [
                        Text(best > 0 ? '🎯' : '✨', style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: best > 0 ? 'Beat $best → up to +${100 - best} Aura\n' : 'First run = free Aura\n',
                                  style: const TextStyle(color: SynthPalette.ink, fontWeight: FontWeight.w700),
                                ),
                                TextSpan(
                                  text:
                                      best > 0
                                          ? 'Every point over your best is Aura in the bag.'
                                          : 'Whatever you score is yours, up to 100.',
                                  style: const TextStyle(color: SynthPalette.mute, fontSize: 12),
                                ),
                              ],
                            ),
                            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _PressButton(
                    key: const Key('arcade-insert-coin'),
                    label: '🪙  INSERT COIN · ${best > 0 ? 'RUN IT' : 'PLAY'}',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _openGame(game.id);
                    },
                  ),
                ],
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        backgroundColor: SynthPalette.page,
        body: Center(child: CircularProgressIndicator(color: SynthPalette.magenta)),
      );
    }

    final category = _category;
    final visibleGames = arcadeGamesFor(category: category);
    final shownGames = arcadeGamesFor(category: category, query: _search.text, sort: _sort, progress: _progress);
    // Only the best score in each game counts, so the Aura the arcade has paid is their sum.
    final arcadeAura = visibleGames.fold<int>(0, (sum, g) => sum + (_progress.bestScores[g.id] ?? 0));
    final completedVisible = visibleGames.where((g) => _progress.completedToday.contains(g.id)).length;
    final pick = dailyPickOf(visibleGames);
    final quests = arcadeQuestsFor(_progress);
    final questsDone = quests.where((q) => q.done).length;
    final (title1, title2) = switch (category) {
      'Aura Arcade' => ('AURA', 'ARCADE'),
      'Aura IQ' => ('AURA', 'IQ'),
      'Sports' => ('AURA', 'SPORTS'),
      'WeMe' => ('WEME', 'ZONE'),
      _ => ('DAILY', 'ARCADE'),
    };

    return Scaffold(
      backgroundColor: SynthPalette.page,
      body: ArcadeClock(
        child: Builder(
          builder: (context) {
            final time = ArcadeClock.of(context);
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Semantics(
                          button: true,
                          label: 'Back',
                          child: GestureDetector(
                            onTap: () => Navigator.maybePop(context),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: SynthPalette.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: SynthPalette.line, width: 2),
                              ),
                              child: const Icon(Icons.arrow_back_ios_new_rounded, color: SynthPalette.ice, size: 18),
                            ),
                          ),
                        ),
                        const Spacer(),
                        const PixelText('1UP', scale: 2, color: SynthPalette.ice),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // ── Marquee: title, HUD and the daily pick ─────────────────────────
                    Container(
                      decoration: BoxDecoration(
                        gradient: SynthPalette.marqueeSky,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.black, width: 3),
                        boxShadow: [
                          const BoxShadow(color: SynthPalette.magenta, spreadRadius: 3),
                          const BoxShadow(color: Colors.black, spreadRadius: 6),
                          BoxShadow(color: SynthPalette.magenta.withValues(alpha: .45), blurRadius: 26, spreadRadius: 2),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(19),
                        child: Stack(
                          children: [
                            const Positioned(top: 18, left: 0, right: 0, child: Center(child: Opacity(opacity: .32, child: SynthSun()))),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  MarqueeBulbs(time: time),
                                  const SizedBox(height: 12),
                                  Center(
                                    child: PixelText(title1, scale: 4, gradient: SynthPalette.titleFill, shadow: const Color(0xFF5A0A52)),
                                  ),
                                  const SizedBox(height: 4),
                                  Center(
                                    child: PixelText(title2, scale: 4, gradient: SynthPalette.titleFill, shadow: const Color(0xFF5A0A52)),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${visibleGames.length} games · 60 sec each · only your best counts',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Color(0xFFFFC4EC), fontSize: 12, fontFamily: 'SpaceGrotesk'),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: _HudBox(
                                          label: 'AURA',
                                          icon: PixelSprite.coin(time: time),
                                          value: PixelText(
                                            arcadeAura.toString().padLeft(4, '0'),
                                            key: const Key('arcade-aura-total'),
                                            scale: 3,
                                            color: SynthPalette.cyan,
                                            shadow: Colors.black54,
                                          ),
                                          bar: SegmentBar(value: arcadeAura, max: visibleGames.length * 100, color: SynthPalette.cyan),
                                          semantics: '$arcadeAura of ${visibleGames.length * 100} Aura earned',
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        flex: 4,
                                        child: _HudBox(
                                          label: 'STREAK',
                                          icon: PixelSprite.flame(time: time),
                                          value: PixelText(
                                            _progress.currentStreak.toString().padLeft(2, '0'),
                                            key: const Key('arcade-streak'),
                                            scale: 3,
                                            color: SynthPalette.magenta,
                                            shadow: Colors.black54,
                                          ),
                                          bar: SegmentBar(value: _progress.currentStreak, max: 7, color: SynthPalette.magenta),
                                          semantics: '${_progress.currentStreak} day streak',
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        flex: 4,
                                        child: _HudBox(
                                          label: 'TODAY',
                                          value: PixelText(
                                            '${completedVisible.toString().padLeft(2, '0')}/${visibleGames.length}',
                                            key: const Key('arcade-today'),
                                            scale: 2,
                                            color: SynthPalette.violet,
                                            shadow: Colors.black54,
                                          ),
                                          bar: SegmentBar(value: completedVisible, max: visibleGames.length, color: SynthPalette.violet),
                                          semantics: '$completedVisible of ${visibleGames.length} played today',
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (pick != null) ...[
                                    const SizedBox(height: 12),
                                    _DailyPick(
                                      game: pick,
                                      best: _progress.bestScores[pick.id] ?? 0,
                                      done: _progress.completedToday.contains(pick.id),
                                      time: time,
                                      onPlay: () => _openSheet(pick),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Quest Road ──────────────────────────────────────────────────────
                    const SizedBox(height: 18),
                    Container(
                      key: const Key('arcade-quests'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SynthPalette.panel,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: SynthPalette.magenta.withValues(alpha: .45), width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const PixelText('QUEST ROAD', scale: 2, color: SynthPalette.magenta, shadow: Colors.black),
                              const Spacer(),
                              Text(
                                '$questsDone/4 · resets at midnight',
                                key: const Key('arcade-quests-done'),
                                style: const TextStyle(color: SynthPalette.mute, fontSize: 11.5, fontFamily: 'SpaceGrotesk'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.black, width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: AspectRatio(
                                aspectRatio: 96 / 30,
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(end: questsDone.toDouble()),
                                  duration: Duration(milliseconds: 500 * (questsDone == 0 ? 1 : questsDone)),
                                  builder:
                                      (_, hero, _) => CustomPaint(
                                        painter: QuestRoadPainter(hero: hero, done: questsDone, time: time),
                                      ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (var row = 0; row < 2; row++)
                            Padding(
                              padding: EdgeInsets.only(bottom: row == 0 ? 6 : 0),
                              child: Row(
                                children: [
                                  for (var col = 0; col < 2; col++) ...[
                                    if (col == 1) const SizedBox(width: 6),
                                    Expanded(child: _QuestTile(index: row * 2 + col, quest: quests[row * 2 + col])),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),

                    // ── Filters, search, sort ───────────────────────────────────────────
                    const SizedBox(height: 18),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (label, value) in const [('All', null), ('⚡ Reflex', 'Aura Arcade'), ('🧠 Brain', 'Aura IQ'), ('🏏 Sports', 'Sports'), ('🍟 WeMe', 'WeMe')])
                            Padding(
                              padding: const EdgeInsets.only(right: 8, bottom: 4),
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
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('arcade-search'),
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            cursorColor: SynthPalette.cyan,
                            style: const TextStyle(color: SynthPalette.ink, fontFamily: 'SpaceGrotesk'),
                            decoration: InputDecoration(
                              hintText: 'Search games',
                              hintStyle: const TextStyle(color: SynthPalette.dim),
                              prefixIcon: const Icon(Icons.search_rounded, color: SynthPalette.dim),
                              suffixIcon:
                                  _search.text.isEmpty
                                      ? null
                                      : IconButton(
                                        key: const Key('arcade-search-clear'),
                                        tooltip: 'Clear search',
                                        icon: const Icon(Icons.close_rounded, color: SynthPalette.mute),
                                        onPressed: () => setState(_search.clear),
                                      ),
                              filled: true,
                              fillColor: SynthPalette.surface,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 13),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: SynthPalette.line, width: 2),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: SynthPalette.cyan, width: 2),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        PopupMenuButton<ArcadeSort>(
                          key: const Key('arcade-sort'),
                          tooltip: 'Sort games',
                          initialValue: _sort,
                          color: SynthPalette.surface,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          onSelected: (s) => setState(() => _sort = s),
                          itemBuilder:
                              (_) => [
                                for (final s in ArcadeSort.values)
                                  PopupMenuItem(
                                    key: Key('arcade-sort-${s.name}'),
                                    value: s,
                                    child: Text(s.label, style: const TextStyle(color: SynthPalette.ink, fontFamily: 'SpaceGrotesk')),
                                  ),
                              ],
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: SynthPalette.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: SynthPalette.line, width: 2),
                              boxShadow: const [BoxShadow(color: SynthPalette.line, offset: Offset(0, 3))],
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.swap_vert_rounded, color: SynthPalette.mute, size: 18),
                                const SizedBox(width: 4),
                                Text(
                                  _sort.label,
                                  style: const TextStyle(color: SynthPalette.ink, fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    // ── SELECT GAME: the cabinet wall ──────────────────────────────────
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        _Blink(time: time, child: const PixelText('>', scale: 2, color: SynthPalette.amber)),
                        const SizedBox(width: 6),
                        const PixelText('SELECT GAME', scale: 2, color: SynthPalette.ink, shadow: Colors.black),
                        const Spacer(),
                        Text(
                          '${shownGames.length} shown · ${visibleGames.length - completedVisible} left today',
                          style: const TextStyle(color: SynthPalette.mute, fontSize: 11.5, fontFamily: 'SpaceGrotesk'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (shownGames.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            'No games match "${_search.text.trim()}"',
                            key: const Key('arcade-empty'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: SynthPalette.mute, fontSize: 15, fontFamily: 'SpaceGrotesk'),
                          ),
                        ),
                      ),
                    for (var i = 0; i < shownGames.length; i += 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var j = i; j < i + 2; j++) ...[
                              if (j > i) const SizedBox(width: 12),
                              Expanded(
                                child:
                                    j < shownGames.length
                                        ? GameCard(
                                          key: Key('arcade-game-${shownGames[j].id}'),
                                          game: shownGames[j],
                                          bestScore: _progress.bestScores[shownGames[j].id] ?? 0,
                                          completed: _progress.completedToday.contains(shownGames[j].id),
                                          dailyPick: shownGames[j].id == pick?.id,
                                          onTap: () => _openSheet(shownGames[j]),
                                        )
                                        : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One HUD counter in the marquee: a pixel label, an icon and number, and a segment bar.
class _HudBox extends StatelessWidget {
  final String label;
  final Widget? icon;
  final Widget value;
  final Widget bar;
  final String semantics;
  const _HudBox({required this.label, this.icon, required this.value, required this.bar, required this.semantics});

  @override
  Widget build(BuildContext context) => Semantics(
    label: semantics,
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF07021A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynthPalette.line, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PixelText(label, scale: 2, color: const Color(0xFFFF9EE0)),
          const SizedBox(height: 6),
          SizedBox(
            height: 21,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [if (icon != null) ...[icon!, const SizedBox(width: 6)], value]),
            ),
          ),
          const SizedBox(height: 7),
          bar,
        ],
      ),
    ),
  );
}

/// The daily pick inside the marquee: its live screen, the name, INSERT COIN, and ▶.
class _DailyPick extends StatelessWidget {
  final GameCardData game;
  final int best;
  final bool done;
  final ValueListenable<double> time;
  final VoidCallback onPlay;
  const _DailyPick({required this.game, required this.best, required this.done, required this.time, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final ac = GameCard.accentOf(game);
    return GestureDetector(
      key: const Key('arcade-daily-pick'),
      onTap: onPlay,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF07021A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SynthPalette.cyan, width: 2),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 100,
              height: 62,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [BoxShadow(color: ac, spreadRadius: 1.5)],
                ),
                child: GameScreen(gameId: game.id, accent: ac, time: time, radius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: SynthPalette.magenta, borderRadius: BorderRadius.circular(6)),
                    child: const Text(
                      '★ DAILY PICK',
                      style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: .8, fontFamily: 'SpaceGrotesk'),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    game.title,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 3.3),
                  ),
                  Text(
                    done
                        ? 'done today · best $best'
                        : best > 0
                        ? 'best $best · +${100 - best} left'
                        : '+100 Aura waiting',
                    style: const TextStyle(color: Color(0xFFFFC4EC), fontSize: 11, fontFamily: 'SpaceGrotesk'),
                  ),
                  const SizedBox(height: 4),
                  _Blink(time: time, child: const PixelText('INSERT COIN', scale: 2, color: SynthPalette.cyan)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _PressButton(key: const Key('arcade-pick-play'), label: 'Play ${game.title}', icon: Icons.play_arrow_rounded, onTap: onPlay, compact: true),
          ],
        ),
      ),
    );
  }
}

/// A quest in the Quest Road's 2×2 list.
class _QuestTile extends StatelessWidget {
  final int index;
  final ArcadeQuest quest;
  const _QuestTile({required this.index, required this.quest});

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${quest.label}${quest.done ? ', done' : ''}',
    excludeSemantics: true,
    child: Container(
      key: Key('arcade-quest-$index${quest.done ? '-done' : ''}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: SynthPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: quest.done ? SynthPalette.green.withValues(alpha: .6) : SynthPalette.line, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: quest.done ? SynthPalette.green : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: quest.done ? SynthPalette.green : SynthPalette.dim, width: 2),
            ),
            child: Text(
              quest.done ? '✓' : '${index + 1}',
              style: TextStyle(
                color: quest.done ? const Color(0xFF03170E) : SynthPalette.mute,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              quest.label,
              style: TextStyle(
                color: quest.done ? SynthPalette.mute : SynthPalette.ink,
                decoration: quest.done ? TextDecoration.lineThrough : null,
                fontSize: 11.5,
                height: 1.25,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A pre-game sheet stat: a pixel number over a label.
class _SheetStat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _SheetStat(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: SynthPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SynthPalette.line, width: 2),
      ),
      child: Column(
        children: [
          PixelText(value, scale: 3, color: color),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: SynthPalette.mute, fontSize: 10.5, fontFamily: 'SpaceGrotesk')),
        ],
      ),
    ),
  );
}

/// A chunky arcade button that sinks when pressed.
class _PressButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool compact;

  /// Shown instead of [label] (which then only names the button for screen readers).
  final IconData? icon;
  const _PressButton({super.key, required this.label, required this.onTap, this.compact = false, this.icon});

  @override
  State<_PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<_PressButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final drop = _down ? 4.0 : 0.0;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          height: widget.compact ? 44 : 54,
          width: widget.compact ? 48 : null,
          margin: EdgeInsets.only(top: drop, bottom: 4 - drop),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: SynthPalette.cyan,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF001418), width: 3),
            boxShadow: [BoxShadow(color: const Color(0xFF04707F), offset: Offset(0, 4 - drop))],
          ),
          child: widget.icon != null
              ? Icon(widget.icon, color: const Color(0xFF001418), size: 28)
              : Text(
            widget.label,
            style: const TextStyle(
              color: Color(0xFF001418),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ),
      ),
    );
  }
}

/// Blinks its child like an arcade attract screen (steady when motion is reduced).
class _Blink extends StatelessWidget {
  final ValueListenable<double> time;
  final Widget child;
  const _Blink({required this.time, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: time,
    builder: (_, t, c) => Opacity(opacity: (t * 2).floor().isEven ? 1 : .15, child: c),
    child: child,
  );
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
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? SynthPalette.magenta : SynthPalette.panel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? Colors.black : SynthPalette.line, width: 2),
            boxShadow: [BoxShadow(color: selected ? Colors.black : SynthPalette.line, offset: const Offset(0, 3))],
          ),
          child: Text(
            label.toUpperCase(),
            style: TextStyle(
              color: selected ? Colors.white : SynthPalette.mute,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: .6,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ),
      ),
    );
  }
}
