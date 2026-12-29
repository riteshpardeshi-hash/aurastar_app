import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/brand_game_id.dart';
import '../brand/brand_game_screen.dart';
import '../after_hours/after_hours.dart';
import '../pop/arcade_clock.dart';
import '../pop/arcade_toast.dart';
import '../pop/pop_palette.dart';
import '../pop/pop_widgets.dart';
import '../pop/sticker_card.dart';
import '../services/arcade_progress_service.dart';
import '../services/arcade_quests.dart';
import '../services/arcade_score_api.dart';
import '../../explore/screens/brand_profile_screen.dart';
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
import '../games/christmas/gift_catch_game.dart';
import '../games/christmas/light_the_tree_game.dart';
import '../games/christmas/sleigh_dash_game.dart';
import '../games/christmas/snowball_smash_game.dart';
import '../../season/flex_card.dart';
import '../../season/rating_ask.dart';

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
  // Christmas edition (ADR 049), listed only while the season is on.
  'gift-catch': (b, back, fin) => GiftCatchGame(bestScore: b, onBack: back, onFinish: fin),
  'snowball-smash': (b, back, fin) => SnowballSmashGame(bestScore: b, onBack: back, onFinish: fin),
  'light-the-tree': (b, back, fin) => LightTheTreeGame(bestScore: b, onBack: back, onFinish: fin),
  'sleigh-dash': (b, back, fin) => SleighDashGame(bestScore: b, onBack: back, onFinish: fin),
};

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
/// catalogue order. Seasonal games show only while their season is on ([arcadeGameListed]).
List<GameCardData> arcadeGamesFor({
  String? category,
  String query = '',
  ArcadeSort sort = ArcadeSort.featured,
  ArcadeProgress progress = const ArcadeProgress(),
}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final all = [...kArcadeGames, ...arcadeBrandGames.value];
  final order = {for (var i = 0; i < all.length; i++) all[i].id: i};
  final games =
      all.where((g) {
        if (!arcadeGameListed(g)) return false;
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

/// The daily pick: one game per calendar day, the same for everyone (a hash of the date),
/// so never a brand's game: those come and go during the day.
class ArcadeScreenPick {
  ArcadeScreenPick._();

  static GameCardData? of(List<GameCardData> listed, DateTime day) {
    final games = listed.where((g) => g.category != kBrandGamesCategory).toList();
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

  /// Opens this game's sheet as soon as the arcade loads (a game tapped on a brand's page).
  final String? initialGameId;
  const ArcadeScreen({super.key, this.initialCategory, this.initialGameId});

  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> with SingleTickerProviderStateMixin {
  ArcadeProgress _progress = const ArcadeProgress();
  bool _loaded = false;
  late String? _category = widget.initialCategory;
  final _search = TextEditingController();
  ArcadeSort _sort = ArcadeSort.featured;

  /// The brand each brand game belongs to (backend ADR 175), from the server.
  Map<String, ArcadeGameBrand> _brands = const {};

  /// Today's chest: its Aura (from the server), and an open request on its way.
  int _chestAura = 50;
  bool _openingChest = false;

  /// The screen popping in, piece by piece, when it opens.
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  /// Keeps "new card in 7h 49m" current while the screen is open.
  late final Timer _minute = Timer.periodic(const Duration(seconds: 30), (_) {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _minute;
    _loadProgress();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (popReduceMotion(context)) _intro.value = 1;
  }

  @override
  void dispose() {
    _minute.cancel();
    _intro.dispose();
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
    _intro.forward();
    await _loadStanding();
    // A game tapped on a brand's page: its sheet opens once the server has answered (or
    // couldn't be reached), so it shows the server's best and the game's brand.
    if (widget.initialGameId == null || !mounted) return;
    final first = arcadeGameById(widget.initialGameId);
    if (first != null) return _openSheet(first);
    ArcadeToast.show(
      Navigator.of(context).overlay!,
      const ArcadeToastText('Can’t open that game', 'It may have ended, or you’re offline.'),
      key: const Key('arcade-game-missing'),
    );
  }

  /// Runs that couldn't be sent earlier go first, then the server's bests (the source of
  /// truth: they follow the player to any phone), today's chest and the games' brands.
  Future<void> _loadStanding() async {
    await ArcadeScoreApi.flushPending();
    final server = await ArcadeScoreApi.fetchStanding();
    if (server == null || !mounted) return;
    var merged = _progress.withServerBests(server.bests);
    // Opened on another phone (or before a reinstall): the server knows.
    if (server.today.chestClaimed) merged = merged.withChestOpened();
    setState(() {
      _progress = merged;
      _chestAura = server.today.chestAura;
      _brands = server.brands;
    });
    await ArcadeProgressService.save(merged);
  }

  /// Opens today's chest: the server checks the four quests and pays the Aura (backend ADR 174).
  Future<void> _openChest() async {
    if (_openingChest || _progress.chestOpenedToday) return;
    setState(() => _openingChest = true);
    final r = await ArcadeScoreApi.openChest();
    if (!mounted) return;
    setState(() => _openingChest = false);
    if (r.opened || r.alreadyOpen) {
      final opened = _progress.withChestOpened();
      setState(() => _progress = opened);
      await ArcadeProgressService.save(opened);
    }
    final text = r.opened
        ? r.held
              ? const ArcadeToastText('Chest opened', 'Aura from games is on hold for your account.')
              : ArcadeToastText('+${r.auraGained} Aura', 'From today’s chest. You ate 🔥', aura: r.auraGained)
        : r.alreadyOpen
        ? const ArcadeToastText('Already open', 'Fresh card at midnight.')
        : ArcadeToastText('Chest didn’t open', r.message ?? 'Couldn’t reach the server. Try again in a sec.');
    if (!mounted) return;
    ArcadeToast.show(Navigator.of(context).overlay!, text, key: const Key('arcade-chest-result'));
  }

  /// A run finished with [score] out of 100: kept on the phone (today's progress, streak), then
  /// sent to the server, which credits a new best's gain as Aura. The answer shows as a card
  /// over the game for a few seconds.
  Future<void> _recordScore(String gameId, int score, [ValueNotifier<int>? bestShown]) async {
    final overlay = mounted ? Navigator.of(context).overlay : null;
    final before = _progress;
    final updated = before.withScore(gameId, score);
    if (mounted) setState(() => _progress = updated);
    _showBest(bestShown, updated.bestScores[gameId]);
    await ArcadeProgressService.save(updated);
    final result = await ArcadeScoreApi.submit(gameId, score);
    if (result != null && result.gone && identical(_progress, updated)) {
      // The server has no such run: neither has the phone.
      if (mounted) setState(() => _progress = before);
      await ArcadeProgressService.save(before);
    }
    if (result != null && result.bestScore > (_progress.bestScores[gameId] ?? 0) && mounted) {
      final synced = _progress.withServerBests({gameId: result.bestScore});
      setState(() => _progress = synced);
      await ArcadeProgressService.save(synced);
    }
    if (result != null) _showBest(bestShown, result.bestScore);
    final title = arcadeGameById(gameId)?.title ?? 'the Arcade';
    if (overlay != null && overlay.mounted) {
      ArcadeToast.show(
        overlay,
        ArcadeToastText.run(score, result),
        key: const Key('arcade-aura-result'),
        // A run worth showing off gets a flex card (Christmas edition, ADR 049).
        onFlex: score >= 50 && !(result?.gone ?? false)
            ? () => showMyFlexCard(overlay.context, kind: FlexKind.run, headline: '$score in $title', detail: 'Aura Arcade run')
            : null,
      );
    }
    // A proud moment: the store's own rating sheet, once per player ever (ADR 049).
    if (result != null && !result.gone) unawaited(RatingAsk.maybeAsk(score));
  }

  void _openGame(String gameId) {
    final game = arcadeGameById(gameId);
    final screen =
        kArcadeGameScreens[gameId] ??
        (game != null && isBrandGameId(gameId)
            ? (b, back, fin) => BrandGameScreen(game: game, bestScore: b, onBack: back, onFinish: fin)
            : null);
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
    ).then((_) => ArcadeToast.dismiss());
  }

  /// Raises the open game's "BEST" to [value] (never lowers it). The notifier holds no
  /// resources, so it is simply dropped with the game's route.
  void _showBest(ValueNotifier<int>? shown, int? value) {
    if (shown == null || value == null || value <= shown.value) return;
    shown.value = value;
  }

  /// Today's daily pick among [games]: the same game for everyone on a given day.
  static GameCardData? dailyPickOf(List<GameCardData> games, {DateTime? now}) => ArcadeScreenPick.of(games, now ?? DateTime.now());


  /// The pre-game sheet: the game's art, the player's best and what's left to farm, then GO.
  void _openSheet(GameCardData game) {
    final pal = PopPalette.of(context);
    final best = _progress.bestScores[game.id] ?? 0;
    final ac = GameCard.accentOf(game);
    final time = ArcadeClock.of(context);
    // Else the search field takes the focus back, and the keyboard opens, when the sheet closes.
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pal.panel,
      barrierColor: Colors.black.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(width: 44, height: 5, decoration: BoxDecoration(color: pal.slot, borderRadius: BorderRadius.circular(3))),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: AfterHours.games.contains(game.id) ? AfterHours.line : PopPalette.edgeOf(ac), offset: const Offset(0, 6))],
                ),
                child: AspectRatio(
                  aspectRatio: 1.9,
                  child: PopGameArt(game: game, color: ac, time: time, radius: BorderRadius.circular(24)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                switch (game.category) {
                  'WeMe' => game.eyebrow,
                  'Aura IQ' => '🧠 BRAIN · ${game.eyebrow}',
                  'Sports' => '🏏 SPORTS · ${game.eyebrow}',
                  kChristmasCategory => '🎄 ${game.eyebrow}',
                  kBrandGamesCategory => '🛍️ BRAND GAME',
                  _ => '⚡ REFLEX · ${game.eyebrow}',
                },
                style: TextStyle(color: pal.mute, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontFamily: 'SpaceGrotesk'),
              ),
              Text(game.title, style: TextStyle(color: pal.ink, fontSize: 27, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 6)),
              if (_brands[game.id] case final brand?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    key: const Key('arcade-sheet-brand'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => BrandProfileScreen(brandId: brand.id, source: 'arcade_game')),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'by ${brand.name} › more from them',
                        style: const TextStyle(color: PopPalette.purple, fontSize: 13.5, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 2),
              Text(game.description, style: TextStyle(color: pal.mute, fontSize: 14, fontFamily: 'SpaceGrotesk')),
              const SizedBox(height: 14),
              Row(
                children: [
                  _SheetStat(best > 0 ? '$best' : '—', 'your best', '🏆'),
                  const SizedBox(width: 8),
                  _SheetStat('${100 - best}', 'Aura left', '💜'),
                  const SizedBox(width: 8),
                  _SheetStat(_progress.completedToday.contains(game.id) ? 'Yes' : 'Not yet', 'played today', '🎮'),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(color: pal.raised, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  best > 0
                      ? 'Beat $best and every point over it is Aura in the bag. Lock in 😤'
                      : "First run = free Aura. Whatever you score is yours, up to 100.",
                  style: TextStyle(color: pal.ink, fontSize: 13.5, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: PopButton(
                  key: const Key('arcade-insert-coin'),
                  semanticLabel: best > 0 ? 'Play ${game.title}, beat $best' : 'Play ${game.title}',
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  radius: 18,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openGame(game.id);
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.play_arrow_rounded, color: PopPalette.yellowInk, size: 26),
                      const SizedBox(width: 4),
                      Text(
                        best > 0 ? 'RUN IT BACK' : "LET'S GO",
                        style: const TextStyle(color: PopPalette.yellowInk, fontSize: 17, letterSpacing: .5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    if (!_loaded) {
      return Scaffold(
        backgroundColor: pal.page,
        body: const Center(child: CircularProgressIndicator(color: PopPalette.purple)),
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
    final nextIndex = quests.indexWhere((q) => !q.done);
    final nextGame = nextIndex < 0 ? null : arcadeQuestGame(nextIndex, _progress, pick);
    final title = switch (category) {
      'Aura Arcade' => 'Reflex mode ⚡',
      'Aura IQ' => 'Big brain time 🧠',
      'Sports' => 'Game day 🏏',
      'WeMe' => 'WeMe zone 🍟',
      kChristmasCategory => 'Jingle grind 🎄',
      kBrandGamesCategory => 'Brand drops 🛍️',
      _ => "Let's play!",
    };
    final pillStyle = TextStyle(color: pal.ink, fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 3.5);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pal.overlay,
      child: Scaffold(
        backgroundColor: pal.page,
        body: ArcadeClock(
          child: Builder(
            builder: (context) {
              final time = ArcadeClock.of(context);
              var n = 0;
              Widget pop(Widget child) => PopIn(intro: _intro, index: n++, child: child);
              return SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      pop(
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
                                  margin: const EdgeInsets.only(bottom: 4),
                                  decoration: BoxDecoration(
                                    color: pal.panel,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [BoxShadow(color: pal.edge, offset: const Offset(0, 4))],
                                  ),
                                  child: Icon(Icons.arrow_back_ios_new_rounded, color: pal.ink, size: 18),
                                ),
                              ),
                            ),
                            const Spacer(),
                            _Pill(
                              emoji: '💜',
                              semantics: '$arcadeAura of ${visibleGames.length * 100} Aura earned',
                              child: PopCount(arcadeAura, textKey: const Key('arcade-aura-total'), style: pillStyle),
                            ),
                            const SizedBox(width: 6),
                            _Pill(
                              emoji: '🔥',
                              semantics: '${_progress.currentStreak} day streak',
                              child: PopCount(_progress.currentStreak, textKey: const Key('arcade-streak'), style: pillStyle),
                            ),
                            const SizedBox(width: 6),
                            _Pill(
                              emoji: '🎮',
                              semantics: '$completedVisible of ${visibleGames.length} played today',
                              child: PopCount(
                                completedVisible,
                                suffix: '/${visibleGames.length}',
                                textKey: const Key('arcade-today'),
                                style: pillStyle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      pop(_WaveTitle(title, time: time, color: pal.ink)),
                      Text(
                        '${visibleGames.length} games · 60 sec each · only your best counts',
                        style: TextStyle(color: pal.mute, fontSize: 13, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                      ),
                      if (pick != null) ...[
                        const SizedBox(height: 14),
                        pop(
                          _DailyPick(
                            game: pick,
                            best: _progress.bestScores[pick.id] ?? 0,
                            done: _progress.completedToday.contains(pick.id),
                            time: time,
                            onPlay: () => _openSheet(pick),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      pop(
                        StickerCard(
                          quests: quests,
                          time: time,
                          resetIn: arcadeTimeToReset(DateTime.now()),
                          nextIndex: nextIndex < 0 ? null : nextIndex,
                          nextGame: nextGame,
                          onGo: nextGame == null ? null : () => _openSheet(nextGame),
                          chestOpened: _progress.chestOpenedToday,
                          chestAura: _chestAura,
                          onOpenChest: _openChest,
                          opening: _openingChest,
                        ),
                      ),

                      // ── Categories, search, sort ─────────────────────────────────────────
                      const SizedBox(height: 22),
                      pop(
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(
                            children: [
                              for (final (label, value) in [
                                ('All', null),
                                // The season's games first while it is on (ADR 049).
                                if (arcadeSeasonGames.value.isNotEmpty) ('🎄 Christmas', kChristmasCategory),
                                ('⚡ Reflex', 'Aura Arcade'),
                                ('🧠 Brain', 'Aura IQ'),
                                ('🏏 Sports', 'Sports'),
                                ('🍟 WeMe', 'WeMe'),
                                if (arcadeBrandGames.value.isNotEmpty || _category == kBrandGamesCategory)
                                  ('🛍️ Brands', kBrandGamesCategory),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: PopChip(
                                    key: Key('arcade-filter-${value ?? 'all'}'),
                                    label: label,
                                    selected: _category == value,
                                    onTap: () => setState(() => _category = value),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      pop(
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: pal.panel,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [BoxShadow(color: pal.edge, offset: const Offset(0, 4))],
                                ),
                                child: TextField(
                                  key: const Key('arcade-search'),
                                  controller: _search,
                                  onChanged: (_) => setState(() {}),
                                  cursorColor: PopPalette.purple,
                                  style: TextStyle(color: pal.ink, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                                  decoration: InputDecoration(
                                    hintText: 'Search ${arcadeListedGames.length + arcadeBrandGames.value.length} games',
                                    hintStyle: TextStyle(color: pal.mute),
                                    prefixIcon: Icon(Icons.search_rounded, color: pal.mute),
                                    suffixIcon: _search.text.isEmpty
                                        ? null
                                        : IconButton(
                                            key: const Key('arcade-search-clear'),
                                            tooltip: 'Clear search',
                                            icon: Icon(Icons.close_rounded, color: pal.mute),
                                            onPressed: () => setState(_search.clear),
                                          ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<ArcadeSort>(
                              key: const Key('arcade-sort'),
                              tooltip: 'Sort games',
                              initialValue: _sort,
                              color: pal.panel,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              onSelected: (s) => setState(() => _sort = s),
                              itemBuilder: (_) => [
                                for (final s in ArcadeSort.values)
                                  PopupMenuItem(
                                    key: Key('arcade-sort-${s.name}'),
                                    value: s,
                                    child: Text(s.label, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk')),
                                  ),
                              ],
                              child: Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: pal.panel,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [BoxShadow(color: pal.edge, offset: const Offset(0, 4))],
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.swap_vert_rounded, color: pal.mute, size: 18),
                                    const SizedBox(width: 4),
                                    Text(_sort.label, style: pillStyle.copyWith(fontSize: 13)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ── The games ─────────────────────────────────────────────────────────
                      const SizedBox(height: 22),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Pick a game 🎯', style: TextStyle(color: pal.ink, fontSize: 20, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4.5)),
                          const Spacer(),
                          Text(
                            '${shownGames.length} shown · ${visibleGames.length - completedVisible} left today',
                            style: TextStyle(color: pal.mute, fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (shownGames.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              'No games match "${_search.text.trim()}"',
                              key: const Key('arcade-empty'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: pal.mute, fontSize: 15, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                            ),
                          ),
                        ),
                      for (var i = 0; i < shownGames.length; i += 2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: PopIn(
                            intro: _intro,
                            index: 7 + i ~/ 2,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var j = i; j < i + 2; j++) ...[
                                  if (j > i) const SizedBox(width: 14),
                                  Expanded(
                                    child: j < shownGames.length
                                        ? GameCard(
                                            key: Key('arcade-game-${shownGames[j].id}'),
                                            game: shownGames[j],
                                            bestScore: _progress.bestScores[shownGames[j].id] ?? 0,
                                            completed: _progress.completedToday.contains(shownGames[j].id),
                                            tried: _progress.bestScores.containsKey(shownGames[j].id),
                                            dailyPick: shownGames[j].id == pick?.id,
                                            onTap: () => _openSheet(shownGames[j]),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A stat pill at the top: an emoji and a number.
class _Pill extends StatelessWidget {
  final String emoji;
  final Widget child;
  final String semantics;
  const _Pill({required this.emoji, required this.child, required this.semantics});

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: pal.panel,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: pal.edge, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Text(emoji, style: const TextStyle(fontSize: 15)), const SizedBox(width: 6), child]),
      ),
    );
  }
}

/// The big title, its letters doing a little wave every few seconds.
class _WaveTitle extends StatelessWidget {
  final String text;
  final ValueListenable<double> time;
  final Color color;
  const _WaveTitle(this.text, {required this.time, required this.color});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: color, fontSize: 31, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', height: 1.15, wordSpacing: 7);
    final chars = text.characters.toList();
    return Semantics(
      header: true,
      label: text,
      excludeSemantics: true,
      child: ValueListenableBuilder<double>(
        valueListenable: time,
        builder: (_, t, _) => Wrap(
          children: [
            for (var i = 0; i < chars.length; i++)
              Transform.translate(
                offset: Offset(0, () {
                  final p = (t % 3.5) - i * .06;
                  return p > 0 && p < .35 ? -7 * math.sin(p / .35 * math.pi) : 0.0;
                }()),
                child: Text(chars[i], style: style),
              ),
          ],
        ),
      ),
    );
  }
}

/// Today's pick: a big purple card with the game's art and a PLAY button that hops.
class _DailyPick extends StatelessWidget {
  final GameCardData game;
  final int best;
  final bool done;
  final ValueListenable<double> time;
  final VoidCallback onPlay;
  const _DailyPick({required this.game, required this.best, required this.done, required this.time, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('arcade-daily-pick'),
      onTap: onPlay,
      child: Container(
        decoration: BoxDecoration(
          color: PopPalette.purple,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(color: PopPalette.purpleEdge, offset: Offset(0, 6))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              Positioned.fill(child: _Twinkle(time: time)),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '★ DAILY PICK',
                            style: TextStyle(color: Color(0xFFDDD6FE), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontFamily: 'SpaceGrotesk'),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            game.title,
                            style: const TextStyle(color: Colors.white, fontSize: 25, height: 1.05, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 5.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            done
                                ? 'Done today · best $best'
                                : best > 0
                                ? 'Best $best · +${100 - best} left to farm'
                                : '+100 Aura up for grabs 👀',
                            style: const TextStyle(color: Color(0xFFEDE9FE), fontSize: 13, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                          ),
                          const SizedBox(height: 12),
                          PopButton(
                            key: const Key('arcade-pick-play'),
                            semanticLabel: 'Play ${game.title}',
                            hop: done ? null : time,
                            onTap: onPlay,
                            child: Text(done ? 'PLAY AGAIN' : 'PLAY +${100 - best}', style: const TextStyle(color: PopPalette.yellowInk, fontSize: 16)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 108,
                      height: 108,
                      child: Transform.rotate(
                        angle: .06,
                        child: PopGameArt(game: game, color: GameCard.accentOf(game), time: time, radius: BorderRadius.circular(24)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Little stars twinkling on the daily pick.
class _Twinkle extends StatelessWidget {
  final ValueListenable<double> time;
  const _Twinkle({required this.time});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ValueListenableBuilder<double>(
      valueListenable: time,
      builder: (_, t, _) => CustomPaint(painter: _TwinklePainter(t)),
    ),
  );
}

class _TwinklePainter extends CustomPainter {
  final double t;
  _TwinklePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    const stars = [(.55, .18, 2.2), (.7, .45, 1.6), (.9, .12, 2.4), (.5, .8, 1.6), (.32, .1, 1.4), (.95, .85, 2.0)];
    for (var i = 0; i < stars.length; i++) {
      final (x, y, r) = stars[i];
      final a = (math.sin(t * 2.4 + i * 1.7) + 1) / 2;
      canvas.drawCircle(Offset(size.width * x, size.height * y), r * (1 + a * .5), Paint()..color = Colors.white.withValues(alpha: .25 + .6 * a));
    }
  }

  @override
  bool shouldRepaint(_TwinklePainter old) => old.t != t;
}

/// A stat in the pre-game sheet: an emoji, a number and what it is.
class _SheetStat extends StatelessWidget {
  final String value;
  final String label;
  final String emoji;
  const _SheetStat(this.value, this.label, this.emoji);

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: pal.raised,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: pal.edge, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Text('$emoji $value', style: TextStyle(color: pal.ink, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: pal.mute, fontSize: 11.5, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk')),
          ],
        ),
      ),
    );
  }
}
