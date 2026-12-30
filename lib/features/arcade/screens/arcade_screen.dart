import 'dart:async';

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
import '../../../shared/widgets/app_bottom_nav.dart';
import '../../shell/main_shell_controller.dart';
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
  final _searchFocus = FocusNode();
  bool _searching = false;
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
    _searchFocus.dispose();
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
    const pal = PopPalette.dark;
    final best = _progress.bestScores[game.id] ?? 0;
    final ac = GameCard.accentOf(game);
    final time = ArcadeClock.of(context);
    // Else the search field takes the focus back, and the keyboard opens, when the sheet closes.
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AfterHours.panel,
      barrierColor: Colors.black.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (sheetContext) => SafeArea(
        top: false,
        // Scrolls on a small phone or with big text.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(width: 44, height: 5, decoration: BoxDecoration(color: pal.slot, borderRadius: BorderRadius.circular(3))),
              ),
              const SizedBox(height: 14),
              AspectRatio(
                aspectRatio: 1.5,
                child: PopGameArt(game: game, color: ac, time: time, radius: BorderRadius.circular(24)),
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
              Text(game.title, style: AfterHours.poster.copyWith(fontSize: 34)),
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
                        style: const TextStyle(color: Color(0xFFC9A6FF), fontSize: 13.5, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'),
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
              AfterHoursButton(
                key: const Key('arcade-insert-coin'),
                label: best > 0 ? 'RUN IT BACK' : "LET'S GO",
                visible: true,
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

  /// The categories in the menu, with their short names.
  List<(String, String?)> get _categories => [
    ('All games', null),
    // The season's games first while it is on (ADR 049).
    if (arcadeSeasonGames.value.isNotEmpty) ('Christmas', kChristmasCategory),
    ('Reflex', 'Aura Arcade'),
    ('Brain', 'Aura IQ'),
    ('Sports', 'Sports'),
    ('WeMe', 'WeMe'),
    if (arcadeBrandGames.value.isNotEmpty || _category == kBrandGamesCategory) ('Brand games', kBrandGamesCategory),
  ];

  /// "All games ⌄": which games, and in what order.
  Widget _menu() {
    PopupMenuItem<VoidCallback> item(Key key, String label, bool selected, VoidCallback pick) => PopupMenuItem(
      key: key,
      value: pick,
      child: Semantics(
        selected: selected,
        child: Row(
          children: [
            Expanded(child: Text(label, style: _menuText.copyWith(color: selected ? AfterHours.ink : AfterHours.mute))),
            if (selected) const Icon(Icons.check_rounded, color: AfterHours.violet, size: 18),
          ],
        ),
      ),
    );
    final categories = _categories;
    return PopupMenuButton<VoidCallback>(
      key: const Key('arcade-menu'),
      tooltip: 'Filter and sort games',
      position: PopupMenuPosition.under,
      color: const Color(0xFF14111D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AfterHours.line),
      ),
      onSelected: (pick) => setState(pick),
      itemBuilder: (_) => [
        for (final (label, value) in categories)
          item(Key('arcade-filter-${value ?? 'all'}'), label, _category == value, () => _category = value),
        const PopupMenuDivider(color: AfterHours.line),
        for (final sort in ArcadeSort.values)
          item(Key('arcade-sort-${sort.name}'), sort.label, _sort == sort, () => _sort = sort),
      ],
      child: Container(
        height: 40,
        // Taller to the finger than to the eye.
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.only(left: 16, right: 10),
        decoration: BoxDecoration(
          color: AfterHours.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: .2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(categories.firstWhere((c) => c.$2 == _category, orElse: () => (_category!, _category)).$1, style: _menuText),
            const SizedBox(width: 14),
            const Icon(Icons.keyboard_arrow_down_rounded, color: AfterHours.ink, size: 22),
          ],
        ),
      ),
    );
  }

  static const _menuText = TextStyle(color: AfterHours.ink, fontSize: 14, fontWeight: FontWeight.w500, fontFamily: 'SpaceGrotesk');

  Widget _searchField() => Container(
    margin: const EdgeInsets.only(top: 12),
    decoration: BoxDecoration(
      color: AfterHours.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AfterHours.line),
    ),
    child: TextField(
      key: const Key('arcade-search'),
      controller: _search,
      focusNode: _searchFocus,
      keyboardAppearance: Brightness.dark,
      onChanged: (_) => setState(() {}),
      cursorColor: AfterHours.violet,
      style: _menuText,
      decoration: InputDecoration(
        hintText: 'Search ${arcadeListedGames.length + arcadeBrandGames.value.length} games',
        hintStyle: _menuText.copyWith(color: AfterHours.mute),
        prefixIcon: const Icon(Icons.search_rounded, color: AfterHours.mute),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                key: const Key('arcade-search-clear'),
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded, color: AfterHours.mute),
                onPressed: () => setState(_search.clear),
              ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: AfterHours.overlay,
    // The design exists only in dark (ADR 055): the sticker card follows it, whatever the phone's mode.
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(platformBrightness: Brightness.dark),
      child: Scaffold(
        backgroundColor: AfterHours.page,
        bottomNavigationBar: const _AfterHoursNav(),
        body: _loaded
            ? ArcadeClock(child: Builder(builder: _page))
            : const Center(child: CircularProgressIndicator(color: AfterHours.violet)),
      ),
    ),
  );

  Widget _page(BuildContext context) {
    final time = ArcadeClock.of(context);
    final visibleGames = arcadeGamesFor(category: _category);
    final shownGames = arcadeGamesFor(category: _category, query: _search.text, sort: _sort, progress: _progress);
    final pick = dailyPickOf(visibleGames);
    final rows = [
      for (var i = 0; i < shownGames.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PopIn(
            intro: _intro,
            index: 1 + i ~/ 2,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = i; j < i + 2; j++) ...[
                  if (j > i) const SizedBox(width: 10),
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
    ];
    // Six games first, as in the client's design; then today's goals, then every other game.
    final first = rows.take(3).toList(), rest = rows.skip(3).toList();
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            // Never unloaded: the sticker card plays what was won while a game was open.
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PopIn(intro: _intro, index: 0, child: _header(context)),
                  if (_searching) _searchField(),
                  if (_sort != ArcadeSort.featured)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, left: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.swap_vert_rounded, color: AfterHours.mute, size: 16),
                          const SizedBox(width: 4),
                          Text(_sort.label, style: _menuText.copyWith(color: AfterHours.mute, fontSize: 13)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  if (shownGames.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        _search.text.trim().isEmpty ? 'No games here right now' : 'No games match "${_search.text.trim()}"',
                        key: const Key('arcade-empty'),
                        textAlign: TextAlign.center,
                        style: _menuText.copyWith(color: AfterHours.mute),
                      ),
                    ),
                  ...first,
                  // Out of the way of search results, but kept: a sticker won meanwhile plays once it shows again.
                  Visibility(
                    key: const Key('arcade-day'),
                    visible: _search.text.trim().isEmpty,
                    maintainState: true,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _today(visibleGames, pick, time)),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            // Built as they scroll in, so 40 pictures aren't loaded at once.
            sliver: SliverList.builder(itemCount: rest.length, itemBuilder: (_, i) => rest[i]),
          ),
        ],
      ),
    );
  }

  /// The logo, then "PLAY" with search and "All games".
  Widget _header(BuildContext context) => Column(
    children: [
      SizedBox(
        height: 74,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 4,
              child: IconButton(
                key: const Key('arcade-leave'),
                tooltip: 'Back',
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AfterHours.mute, size: 18),
              ),
            ),
            Center(
              child: Semantics(
                label: 'Aura Arena',
                excludeSemantics: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/images/Aura Arena Mono.png', height: 34),
                    const SizedBox(height: 6),
                    Image.asset('assets/images/Aura arena.png', width: 136),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                header: true,
                child: Padding(
                  padding: const EdgeInsets.only(left: 5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('PLAY', style: AfterHours.poster.copyWith(fontSize: 52, height: 1), textScaler: TextScaler.noScaling),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            key: const Key('arcade-search-open'),
            tooltip: _searching ? 'Close search' : 'Search games',
            onPressed: () => setState(() {
              _searching = !_searching;
              if (_searching) {
                WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
              } else {
                _search.clear();
              }
            }),
            icon: Icon(_searching ? Icons.search_off_rounded : Icons.search_rounded, color: AfterHours.ink, size: 24),
          ),
          const SizedBox(width: 4),
          MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: _menu()),
        ],
      ),
    ],
  );

  /// What the player has going today: their numbers, the daily pick and the sticker card.
  List<Widget> _today(List<GameCardData> games, GameCardData? pick, ValueListenable<double> time) {
    final quests = arcadeQuestsFor(_progress);
    final nextIndex = quests.indexWhere((q) => !q.done);
    final nextGame = nextIndex < 0 ? null : arcadeQuestGame(nextIndex, _progress, pick);
    return [
      const SizedBox(height: 14),
      Row(
        children: [
          // Only the best score in each game counts, so the Aura the arcade has paid is their sum.
          _SheetStat(
            '${games.fold<int>(0, (sum, g) => sum + (_progress.bestScores[g.id] ?? 0))}',
            'Aura earned',
            '💜',
            valueKey: const Key('arcade-aura-total'),
          ),
          const SizedBox(width: 8),
          _SheetStat('${_progress.currentStreak}', 'day streak', '🔥', valueKey: const Key('arcade-streak')),
          const SizedBox(width: 8),
          _SheetStat(
            '${games.where((g) => _progress.completedToday.contains(g.id)).length}/${games.length}',
            'played today',
            '🎮',
            valueKey: const Key('arcade-today'),
          ),
        ],
      ),
      if (pick != null) ...[
        const SizedBox(height: 14),
        _DailyPick(
          game: pick,
          best: _progress.bestScores[pick.id] ?? 0,
          done: _progress.completedToday.contains(pick.id),
          time: time,
          onPlay: () => _openSheet(pick),
        ),
      ],
      const SizedBox(height: 14),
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
      const SizedBox(height: 24),
    ];
  }
}

/// The Arcade's own tab bar, as in the client's design: Home, Play, Leaderboard, Profile. Every tab
/// but Play goes back to the shell, on that tab ([AppBottomNav] does the same).
class _AfterHoursNav extends StatelessWidget {
  const _AfterHoursNav();

  static const _active = LinearGradient(colors: [Color(0xFFD24BFF), AfterHours.violet]);

  @override
  Widget build(BuildContext context) {
    Widget tab(IconData icon, String label, AppNavTab? to) {
      final active = to == null;
      final go = to == null
          ? null
          : () {
              Navigator.of(context).popUntil((route) => route.isFirst);
              MainShellController.instance.select(to.shellIndex);
            };
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          excludeSemantics: true,
          onTap: go,
          child: GestureDetector(
            key: Key('arcade-nav-${label.toLowerCase()}'),
            behavior: HitTestBehavior.opaque,
            onTap: go,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (active)
                  ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: _active.createShader,
                    child: Icon(icon, color: Colors.white, size: 30),
                  )
                else
                  SizedBox(height: 30, child: Icon(icon, color: AfterHours.mute, size: 26)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: active ? AfterHours.ink : AfterHours.mute,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'SpaceGrotesk',
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  width: 44,
                  height: 3,
                  decoration: active ? BoxDecoration(gradient: _active, borderRadius: BorderRadius.circular(2)) : null,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xFF08070D),
          border: Border(top: BorderSide(color: Color(0xFF24212E))),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              children: [
                tab(Icons.home_outlined, 'Home', AppNavTab.home),
                tab(Icons.play_arrow_rounded, 'Play', null),
                tab(Icons.leaderboard_outlined, 'Leaderboard', AppNavTab.leaderboard),
                tab(Icons.person_outline_rounded, 'Profile', AppNavTab.profile),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Today's pick: the game's picture across the card, its name and a PLAY button.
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
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: AfterHours.panel, borderRadius: BorderRadius.circular(22)),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AfterHours.violet.withValues(alpha: .45)),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: 190,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: const LinearGradient(colors: [Colors.transparent, Colors.white], stops: [0, .4]).createShader,
                child: PopGameArt(game: game, color: GameCard.accentOf(game), time: time),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DAILY PICK', style: AfterHours.label.copyWith(color: const Color(0xFFC9A6FF))),
                  const SizedBox(height: 4),
                  FractionallySizedBox(
                    widthFactor: .62,
                    child: Text(game.title, style: AfterHours.poster.copyWith(fontSize: 30)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    done
                        ? 'Done today · best $best'
                        : best > 0
                        ? 'Best $best · +${100 - best} left to farm'
                        : '+100 Aura up for grabs 👀',
                    style: const TextStyle(color: AfterHours.silver, fontSize: 13, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 150,
                    child: AfterHoursButton(
                      key: const Key('arcade-pick-play'),
                      label: done ? 'PLAY AGAIN' : 'PLAY +${100 - best}',
                      visible: true,
                      onTap: onPlay,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A stat: an emoji, a number and what it is.
class _SheetStat extends StatelessWidget {
  final String value;
  final String label;
  final String emoji;
  final Key? valueKey;
  const _SheetStat(this.value, this.label, this.emoji, {this.valueKey});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF16121F),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AfterHours.line),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 5),
                  Text(
                    value,
                    key: valueKey,
                    style: const TextStyle(color: AfterHours.ink, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(color: AfterHours.mute, fontSize: 11.5, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk')),
          ],
        ),
      ),
    ),
  );
}
