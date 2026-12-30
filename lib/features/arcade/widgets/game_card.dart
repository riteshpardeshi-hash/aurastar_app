import 'package:flutter/material.dart';

import '../../../core/services/brand_game_id.dart';
import '../after_hours/after_hours.dart';
import '../pop/arcade_clock.dart';
import '../pop/pop_palette.dart';
import '../pop/pop_widgets.dart';

class GameCardData {
  final String id;
  final String title;
  final String eyebrow;
  final String description;
  final Color accent;
  final bool available;
  final String category; // 'Aura Arcade', 'Aura IQ', 'Sports' or a brand ('WeMe')
  final IconData icon;

  /// The product photo on a brand's own game (its art, in place of [icon]).
  final String? image;

  const GameCardData({
    required this.id,
    required this.title,
    required this.eyebrow,
    required this.description,
    required this.accent,
    required this.available,
    required this.category,
    required this.icon,
    this.image,
  });

  /// A brand's AI-made game as the server lists it (backend ADR 199), or null when [d] is
  /// anything else: the server may know games this build doesn't.
  static GameCardData? brandGame(Map<String, dynamic> d) {
    final id = d['gameId'], title = d['title'], tagline = d['tagline'], image = d['image'], brand = d['brand'];
    if (id is! String || !isBrandGameId(id) || title is! String || title.isEmpty) return null;
    final by = brand is Map ? brand['displayName'] : null;
    return GameCardData(
      id: id,
      title: title,
      eyebrow: by is String ? by : '',
      description: tagline is String ? tagline : '',
      accent: PopPalette.purple,
      available: true,
      category: kBrandGamesCategory,
      icon: Icons.sports_esports_rounded,
      image: image is String && image.isNotEmpty ? image : null,
    );
  }
}

/// Every game: Aura Arcade (reflex), Aura IQ (brain), Sports, then brand games (40 on 10 Dec 2026).
const kArcadeGames = [
  GameCardData(
    id: 'aura-flash-tap',
    title: 'Aura Flash Tap',
    eyebrow: 'REACTION',
    description: 'Wait for the aura. Tap the instant it flashes.',
    accent: Color(0xFF8C6CFF),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.bolt_rounded,
  ),
  GameCardData(
    id: 'catch-the-aura',
    title: 'Catch the Aura',
    eyebrow: 'PRECISION',
    description: 'Catch shifting aura orbs before they disappear.',
    accent: Color(0xFF48D7FF),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.radio_button_checked_rounded,
  ),
  GameCardData(
    id: 'swipe-direction-rush',
    title: 'Swipe Direction',
    eyebrow: 'FOCUS',
    description: 'Read the signal and swipe in the correct direction.',
    accent: Color(0xFFFF62B7),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.swap_horiz_rounded,
  ),
  GameCardData(
    id: 'glow-hunt',
    title: 'Glow Hunt',
    eyebrow: 'REFLEX',
    description: 'Tap the violet glows. Leave the red ones alone.',
    accent: Color(0xFF8C6CFF),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.flare_rounded,
  ),
  GameCardData(
    id: 'perfect-stop',
    title: 'Perfect Stop',
    eyebrow: 'TIMING',
    description: 'Stop the sweeping marker inside the shrinking zone.',
    accent: Color(0xFFFFCE67),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.pause_circle_outline_rounded,
  ),
  GameCardData(
    id: 'odd-shade',
    title: 'Odd Shade',
    eyebrow: 'PERCEPTION',
    description: 'One tile is a shade off. Spot it before time runs out.',
    accent: Color(0xFF48D7FF),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.palette_outlined,
  ),
  GameCardData(
    id: 'number-hunt',
    title: 'Number Hunt',
    eyebrow: 'SPEED',
    description: 'Tap 1 to 16 in order. Three boards, against the clock.',
    accent: Color(0xFFFF62B7),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.format_list_numbered_rounded,
  ),
  GameCardData(
    id: 'color-clash',
    title: 'Colour Clash',
    eyebrow: 'FOCUS',
    description: 'Does the colour match the word? Trust your eyes, not your reading.',
    accent: Color(0xFFFF9F43),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.text_fields_rounded,
  ),
  GameCardData(
    id: 'pattern-rush',
    title: 'Pattern Rush',
    eyebrow: 'IQ',
    description: 'Spot the hidden rule. Pick the next number.',
    accent: Color(0xFFFFCE67),
    available: true,
    category: 'Aura IQ',
    icon: Icons.pin_outlined,
  ),
  GameCardData(
    id: 'blink-memory',
    title: 'Blink Memory',
    eyebrow: 'IQ',
    description: 'Memorise the lit cells. Recall them before time runs out.',
    accent: Color(0xFF36DCA2),
    available: true,
    category: 'Aura IQ',
    icon: Icons.grid_view_rounded,
  ),
  GameCardData(
    id: 'rule-breaker',
    title: 'Rule Breaker',
    eyebrow: 'IQ',
    description: 'Four numbers share a rule. One breaks it — find it fast.',
    accent: Color(0xFFFF6577),
    available: true,
    category: 'Aura IQ',
    icon: Icons.rule_rounded,
  ),
  GameCardData(
    id: 'true-or-false',
    title: 'True or False',
    eyebrow: 'MATHS',
    description: 'Quick sums. Call each one right or wrong.',
    accent: Color(0xFF5B8CFF),
    available: true,
    category: 'Aura IQ',
    icon: Icons.check_circle_outline_rounded,
  ),
  GameCardData(
    id: 'echo-sequence',
    title: 'Echo Sequence',
    eyebrow: 'MEMORY',
    description: 'Watch the pads light up, then play them back.',
    accent: Color(0xFF36DCA2),
    available: true,
    category: 'Aura IQ',
    icon: Icons.graphic_eq_rounded,
  ),
  GameCardData(
    id: 'unscramble',
    title: 'Unscramble',
    eyebrow: 'WORDS',
    description: 'Put the letters back in order to spell the word.',
    accent: Color(0xFFB8F35A),
    available: true,
    category: 'Aura IQ',
    icon: Icons.abc_rounded,
  ),
  GameCardData(
    id: 'dot-count',
    title: 'Dot Count',
    eyebrow: 'ESTIMATE',
    description: 'Dots flash for a blink. How many were there?',
    accent: Color(0xFF2EE6D6),
    available: true,
    category: 'Aura IQ',
    icon: Icons.scatter_plot_rounded,
  ),
  GameCardData(
    id: 'target-sum',
    title: 'Target Sum',
    eyebrow: 'MATHS',
    description: 'Find the two numbers that add up to the target.',
    accent: Color(0xFFFF6577),
    available: true,
    category: 'Aura IQ',
    icon: Icons.calculate_outlined,
  ),
  // Sports & action (9 Dec 2026): games people already know, scored like the rest.
  GameCardData(
    id: 'rooftop-runner',
    title: 'Rooftop Runner',
    eyebrow: 'RUN · JUMP',
    description: 'Sprint across the rooftops and jump the gaps. One fall and it\'s over.',
    accent: Color(0xFFB46CFF),
    available: true,
    category: 'Sports',
    icon: Icons.directions_run_rounded,
  ),
  GameCardData(
    id: 'cricket-super-over',
    title: 'Cricket: Super Over',
    eyebrow: 'TIMING',
    description: '12 balls, 2 wickets. Time your swing for a six.',
    accent: Color(0xFF36DCA2),
    available: true,
    category: 'Sports',
    icon: Icons.sports_cricket_rounded,
  ),
  GameCardData(
    id: 'archery',
    title: 'Archery',
    eyebrow: 'AIM',
    description: '8 arrows. Beat the wind and hit the bullseye.',
    accent: Color(0xFFF59E0B),
    available: true,
    category: 'Sports',
    icon: Icons.gps_fixed_rounded,
  ),
  GameCardData(
    id: 'penalty-shootout',
    title: 'Penalty Shootout',
    eyebrow: 'SWIPE',
    description: '10 kicks. Swipe to shoot past the keeper.',
    accent: Color(0xFF48D7FF),
    available: true,
    category: 'Sports',
    icon: Icons.sports_soccer_rounded,
  ),
  GameCardData(
    id: 'basketball',
    title: 'Basketball',
    eyebrow: 'FLICK',
    description: 'Flick it in. Three in a row and you\'re on fire.',
    accent: Color(0xFFF97316),
    available: true,
    category: 'Sports',
    icon: Icons.sports_basketball_rounded,
  ),
  GameCardData(
    id: 'goalkeeper',
    title: 'Goalkeeper',
    eyebrow: 'REFLEX',
    description: 'You\'re in goal. Save every shot you can.',
    accent: Color(0xFFF107A3),
    available: true,
    category: 'Sports',
    icon: Icons.sports_handball_rounded,
  ),
  GameCardData(
    id: 'carrom',
    title: 'Carrom',
    eyebrow: 'FLICK',
    description: 'Slide, aim, flick. Pocket the queen for 3.',
    accent: Color(0xFFC98B4A),
    available: true,
    category: 'Sports',
    icon: Icons.album_rounded,
  ),
  GameCardData(
    id: 'kite-fight',
    title: 'Kite Fight',
    eyebrow: 'PATANG',
    description: 'Cut their strings, guard yours. Kai Po Che!',
    accent: Color(0xFFFF9A3C),
    available: true,
    category: 'Sports',
    icon: Icons.air_rounded,
  ),
  GameCardData(
    id: 'bowling',
    title: 'Bowling',
    eyebrow: 'SWIPE',
    description: 'Swipe to roll, flick to hook. Strike!',
    accent: Color(0xFFB46CFF),
    available: true,
    category: 'Sports',
    icon: Icons.sports_rounded,
  ),
  GameCardData(
    id: 'darts',
    title: 'Darts',
    eyebrow: 'TIMING',
    description: 'Tap when the shaky aim is on the treble 20.',
    accent: Color(0xFF22C55E),
    available: true,
    category: 'Sports',
    icon: Icons.track_changes_rounded,
  ),
  GameCardData(
    id: 'table-tennis',
    title: 'Table Tennis',
    eyebrow: 'REFLEX',
    description: 'Keep the rally going. Angle it past them.',
    accent: Color(0xFF48D7FF),
    available: true,
    category: 'Sports',
    icon: Icons.sports_tennis_rounded,
  ),
  GameCardData(
    id: 'free-kick',
    title: 'Free Kick',
    eyebrow: 'CURL',
    description: 'Bend it round the wall into the top corner.',
    accent: Color(0xFF06B6D4),
    available: true,
    category: 'Sports',
    icon: Icons.flag_rounded,
  ),
  GameCardData(
    id: 'car-racing',
    title: 'Car Racing',
    eyebrow: 'DODGE',
    description: 'Switch lanes, dodge traffic, grab boosts.',
    accent: Color(0xFFF107A3),
    available: true,
    category: 'Sports',
    icon: Icons.directions_car_rounded,
  ),
  // Sports batch 3 (10 Dec 2026): the last seven to 40.
  GameCardData(
    id: 'badminton',
    title: 'Badminton',
    eyebrow: 'RALLY',
    description: 'Get under the shuttle. Let it drop, then smash.',
    accent: Color(0xFF84CC16),
    available: true,
    category: 'Sports',
    icon: Icons.change_history_rounded,
  ),
  GameCardData(
    id: 'javelin',
    title: 'Javelin',
    eyebrow: 'THROW',
    description: 'Swipe at 45° just before the foul line.',
    accent: Color(0xFFF97316),
    available: true,
    category: 'Sports',
    icon: Icons.north_east_rounded,
  ),
  GameCardData(
    id: 'long-jump',
    title: 'Long Jump',
    eyebrow: 'LEAP',
    description: 'Tap to sprint, hold at the board, fly.',
    accent: Color(0xFFEAB308),
    available: true,
    category: 'Sports',
    icon: Icons.sports_gymnastics_rounded,
  ),
  GameCardData(
    id: 'golf-putt',
    title: 'Golf Putt',
    eyebrow: 'PUTT',
    description: 'Read the slope. Sink it in one.',
    accent: Color(0xFF22C55E),
    available: true,
    category: 'Sports',
    icon: Icons.golf_course_rounded,
  ),
  GameCardData(
    id: 'boxing',
    title: 'Boxing',
    eyebrow: 'SLIP & HIT',
    description: 'Slip his punch, then let them fly.',
    accent: Color(0xFFEF4444),
    available: true,
    category: 'Sports',
    icon: Icons.sports_mma_rounded,
  ),
  GameCardData(
    id: 'kabaddi-raid',
    title: 'Kabaddi Raid',
    eyebrow: 'RAID',
    description: 'Touch, bonus, get back. One breath.',
    accent: Color(0xFFF59E0B),
    available: true,
    category: 'Sports',
    icon: Icons.sports_kabaddi_rounded,
  ),
  GameCardData(
    id: 'gully-catch',
    title: 'Gully Catch',
    eyebrow: 'CATCH',
    description: 'Run under the skier. Safe hands only.',
    accent: Color(0xFF14B8A6),
    available: true,
    category: 'Sports',
    icon: Icons.sports_baseball_rounded,
  ),
  // Brand games: WeMe chips (9 Dec 2026), in WeMe's own colours.
  GameCardData(
    id: 'weme-flavour-catch',
    title: 'Flavour Catch',
    eyebrow: 'WEME · REFLEX',
    description: 'Move the packet. Catch the called flavour, dodge the rest.',
    accent: Color(0xFFFFD23F),
    available: true,
    category: 'WeMe',
    icon: Icons.shopping_bag_rounded,
  ),
  GameCardData(
    id: 'weme-pass-the-packet',
    title: 'Pass the Packet',
    eyebrow: 'WEME · TIMING',
    description: 'Grab a chip only when the packet waits in front of you.',
    accent: Color(0xFF1FA6A8),
    available: true,
    category: 'WeMe',
    icon: Icons.groups_rounded,
  ),
  GameCardData(
    id: 'weme-pack-the-crunch',
    title: 'Pack the Crunch!',
    eyebrow: 'WEME · AIM',
    description: 'Launch chips into the spinning packet. Don\'t hit a chip.',
    accent: Color(0xFF2E9E4F),
    available: true,
    category: 'WeMe',
    icon: Icons.inventory_2_rounded,
  ),
  GameCardData(
    id: 'weme-half-half',
    title: 'Half for You, Half for Me',
    eyebrow: 'WEME · PRECISION',
    description: 'Cut every chip exactly in half.',
    accent: Color(0xFFFF9A6B),
    available: true,
    category: 'WeMe',
    icon: Icons.content_cut_rounded,
  ),
  // Christmas edition (18 Dec 2026): four season-only games. They are listed only while the
  // season config (GET /season) is active and names them; best scores are kept after it ends.
  GameCardData(
    id: 'gift-catch',
    title: 'Gift Catch',
    eyebrow: 'XMAS · CATCH',
    description: 'Drag the sack. Gifts +2, gold gifts +6, coal −5. 30 seconds.',
    accent: Color(0xFFE0314B),
    available: true,
    category: kChristmasCategory,
    icon: Icons.card_giftcard_rounded,
  ),
  GameCardData(
    id: 'snowball-smash',
    title: 'Snowball Smash',
    eyebrow: 'XMAS · REFLEX',
    description: 'Tap the elves (+3). Leave the snowmen alone (−8). 20 seconds.',
    accent: Color(0xFF4F7CFF),
    available: true,
    category: kChristmasCategory,
    icon: Icons.ac_unit_rounded,
  ),
  GameCardData(
    id: 'light-the-tree',
    title: 'Light the Tree',
    eyebrow: 'XMAS · MEMORY',
    description: 'Watch the lights flash, then repeat the order. It grows every round.',
    accent: Color(0xFF1F8A5B),
    available: true,
    category: kChristmasCategory,
    icon: Icons.park_rounded,
  ),
  GameCardData(
    id: 'sleigh-dash',
    title: 'Sleigh Dash',
    eyebrow: 'XMAS · FLY',
    description: 'Tap to fly the sleigh over chimneys and grab presents. It only gets faster.',
    accent: Color(0xFFF5C451),
    available: true,
    category: kChristmasCategory,
    icon: Icons.sledding_rounded,
  ),
];

/// The Christmas games' category (season-only, see [arcadeSeasonGames]).
const kChristmasCategory = 'Christmas';

/// The seasonal games the Arcade lists right now: the season config's `games` while the season
/// is active (set by SeasonService), else none. A seasonal game outside it stays in
/// [kArcadeGames] (scores, brand lookups) but is not listed anywhere.
final ValueNotifier<Set<String>> arcadeSeasonGames = ValueNotifier<Set<String>>(const {});

/// Whether [g] shows in the Arcade, on Home and on the Games board right now.
bool arcadeGameListed(GameCardData g) => g.category != kChristmasCategory || arcadeSeasonGames.value.contains(g.id);

/// The brands' own games (backend ADR 199): theirs come and go without an app release.
const kBrandGamesCategory = 'Brand games';

/// The brand games live now, newest first, as the server last listed them (ArcadeScoreApi).
final ValueNotifier<List<GameCardData>> arcadeBrandGames = ValueNotifier(const []);

/// The game with this id, ours or a brand's; null for one this phone doesn't know.
GameCardData? arcadeGameById(String? id) =>
    kArcadeGames.followedBy(arcadeBrandGames.value).where((g) => g.id == id).firstOrNull;

/// Every built-in game listed right now ([kArcadeGames] without the seasonal games that are off).
List<GameCardData> get arcadeListedGames => kArcadeGames.where((g) => g.available && arcadeGameListed(g)).toList();

/// Games added on 7 Dec 2026 (the second eight plus two reflex games). A game shows "New"
/// for three weeks after it was added, until the player has a score in it.
const Map<String, String> kArcadeGameAdded = {
  'glow-hunt': '2026-12-07',
  'perfect-stop': '2026-12-07',
  'odd-shade': '2026-12-07',
  'number-hunt': '2026-12-07',
  'color-clash': '2026-12-07',
  'true-or-false': '2026-12-07',
  'echo-sequence': '2026-12-07',
  'unscramble': '2026-12-07',
  'dot-count': '2026-12-07',
  'target-sum': '2026-12-07',
  'weme-flavour-catch': '2026-12-09',
  'weme-pass-the-packet': '2026-12-09',
  'weme-pack-the-crunch': '2026-12-09',
  'weme-half-half': '2026-12-09',
  'rooftop-runner': '2026-12-09',
  'cricket-super-over': '2026-12-09',
  'archery': '2026-12-09',
  'penalty-shootout': '2026-12-09',
  'basketball': '2026-12-09',
  'goalkeeper': '2026-12-09',
  'carrom': '2026-12-09',
  'kite-fight': '2026-12-09',
  'bowling': '2026-12-09',
  'darts': '2026-12-09',
  'table-tennis': '2026-12-09',
  'free-kick': '2026-12-09',
  'car-racing': '2026-12-09',
  'badminton': '2026-12-10',
  'javelin': '2026-12-10',
  'long-jump': '2026-12-10',
  'golf-putt': '2026-12-10',
  'boxing': '2026-12-10',
  'kabaddi-raid': '2026-12-10',
  'gully-catch': '2026-12-10',
  'gift-catch': '2026-12-18',
  'snowball-smash': '2026-12-18',
  'light-the-tree': '2026-12-18',
  'sleigh-dash': '2026-12-18',
};

bool isNewArcadeGame(String id, int bestScore, {DateTime? now}) {
  final added = kArcadeGameAdded[id];
  if (added == null || bestScore > 0) return false;
  return (now ?? DateTime.now()).difference(DateTime.parse(added)).inDays < 21;
}

/// One game's card: its picture with its name, the player's best and a play button on it, as in the
/// client's After Hours design (ADR 055). A Christmas game keeps its chunky Pop card, whose sticker
/// says NEW, today's pick, a crown for 90+, or that it was played today.
class GameCard extends StatelessWidget {
  final GameCardData game;
  final int bestScore;
  final bool completed;
  final VoidCallback onTap;
  final bool dailyPick;

  /// Played at least once, even if every run scored 0 (then it isn't "Not played").
  final bool tried;

  const GameCard({
    super.key,
    required this.game,
    required this.bestScore,
    required this.completed,
    required this.onTap,
    this.dailyPick = false,
    this.tried = false,
  });

  /// The card colour, handed out in catalogue order so neighbours differ. Brand games keep the
  /// brand's own colour, deepened so white text stays readable on it.
  static Color accentOf(GameCardData game) => _accents[game.id] ??= game.category == 'WeMe'
      ? PopPalette.readable(game.accent)
      : game.category == kBrandGamesCategory
      ? PopPalette.cards[int.parse(game.id.substring(game.id.length - 2), radix: 16) % PopPalette.cards.length]
      : PopPalette.cards[kArcadeGames.indexOf(game) % PopPalette.cards.length];
  static final _accents = <String, Color>{};

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${game.title}. ${bestScore > 0 ? 'Best $bestScore of 100' : 'Not played yet'}'
          '${completed ? ', played today' : ''}',
      excludeSemantics: true,
      onTap: game.available ? onTap : null,
      child: _Squish(
        onTap: game.available ? onTap : null,
        child: Opacity(opacity: game.available ? 1 : .5, child: wearsAfterHours(game) ? _afterHours(context) : _pop(context)),
      ),
    );
  }

  Widget _afterHours(BuildContext context) => AspectRatio(
    aspectRatio: 588 / 533,
    child: LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final played = bestScore > 0 || tried || completed;
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AfterHours.panel, borderRadius: BorderRadius.circular(w * .06)),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(w * .06),
            border: Border.all(color: Colors.white.withValues(alpha: .12)),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AfterHoursArt(game: game),
              // The words stay readable on any picture.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000A0810), Color(0xB80A0810), Color(0xF50A0810)],
                    stops: [.56, .78, 1],
                  ),
                ),
              ),
              Positioned(
                left: w * .065,
                right: w * .065,
                bottom: w * .06,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            game.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AfterHours.poster.copyWith(
                              fontSize: w * .108,
                              // A long title runs over the picture.
                              shadows: const [Shadow(color: Color(0xE6000000), blurRadius: 6)],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            bestScore >= 100
                                ? 'Maxed out 🐐'
                                : played
                                ? 'Best $bestScore${completed ? ' · today ✓' : ''}'
                                : 'Not played',
                            key: Key('arcade-best-${game.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AfterHours.mute,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'SpaceGrotesk',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: w * .14,
                      height: w * .14,
                      margin: EdgeInsets.only(bottom: w * .015),
                      decoration: BoxDecoration(
                        color: const Color(0xD92A2733),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: .14)),
                      ),
                      child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: w * .1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _pop(BuildContext context) {
    final ac = accentOf(game);
    final time = ArcadeClock.of(context);
    final tag = completed
        ? ('✓ Played', PopPalette.green, Colors.white, PopPalette.greenEdge)
        : dailyPick
        ? ('★ Pick', Colors.white, PopPalette.purple, const Color(0xFFC4B5FD))
        : isNewArcadeGame(game.id, bestScore)
        ? ('NEW', PopPalette.yellow, PopPalette.yellowInk, PopPalette.yellowEdge)
        : bestScore >= 90
        ? ('👑', PopPalette.yellow, PopPalette.yellowInk, PopPalette.yellowEdge)
        : null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: PopPalette.candyOf(ac),
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(color: PopPalette.edgeOf(ac), offset: const Offset(0, 6)),
            ],
          ),
          child: Column(
            // Only as tall as its content: in Home's row the card has room to spare.
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.45,
                child: PopGameArt(
                  game: game,
                  color: Color.lerp(ac, Colors.white, .16)!,
                  time: time,
                  radius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                game.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15.5,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'ClashDisplay',
                  wordSpacing: 3.5,
                ),
              ),
              const SizedBox(height: 3),
              // The small line sits on a darker pill so it stays readable on the brighter
              // end of the gradient (small text needs 4.5:1).
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    bestScore >= 100
                        ? 'Maxed out 🐐'
                        : bestScore > 0 || tried || completed
                        ? 'Best $bestScore / 100'
                        : 'Not tried yet',
                    key: Key('arcade-best-${game.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (tag != null)
          Positioned(
            top: -8,
            right: 10,
            child: Container(
              key: completed ? Key('arcade-played-${game.id}') : null,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
              decoration: BoxDecoration(
                color: tag.$2,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [BoxShadow(color: tag.$4, offset: const Offset(0, 3))],
              ),
              child: Text(
                tag.$1,
                style: TextStyle(color: tag.$3, fontSize: 11, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 2.5),
              ),
            ),
          ),
      ],
    );
  }
}

/// Squashes a little when pressed and springs back, like a soft button.
class _Squish extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Squish({required this.child, required this.onTap});

  @override
  State<_Squish> createState() => _SquishState();
}

class _SquishState extends State<_Squish> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
    onTapCancel: () => setState(() => _down = false),
    onTapUp: (_) => setState(() => _down = false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? .95 : 1,
      duration: Duration(milliseconds: _down ? 70 : 260),
      curve: _down ? Curves.easeOut : Curves.elasticOut,
      child: widget.child,
    ),
  );
}

/// When each game came to the Arcade (from git history), so Home can show the newest first.
/// A new game gets its date here; a test checks every game has one.
const kArcadeAddedOn = <String, String>{
  'aura-flash-tap': '2026-06-16T11:41',
  'catch-the-aura': '2026-06-16T11:41',
  'swipe-direction-rush': '2026-06-16T11:41',
  'glow-hunt': '2026-12-07T18:09',
  'perfect-stop': '2026-12-07T18:09',
  'odd-shade': '2026-12-07T18:09',
  'number-hunt': '2026-12-07T18:09',
  'color-clash': '2026-12-07T18:09',
  'pattern-rush': '2026-06-16T18:13',
  'blink-memory': '2026-06-16T18:13',
  'rule-breaker': '2026-06-16T18:13',
  'true-or-false': '2026-12-07T18:09',
  'echo-sequence': '2026-12-07T18:09',
  'unscramble': '2026-12-07T18:09',
  'dot-count': '2026-12-07T18:09',
  'target-sum': '2026-12-07T18:09',
  'rooftop-runner': '2026-12-09T19:53',
  'cricket-super-over': '2026-12-09T19:53',
  'archery': '2026-12-09T19:53',
  'penalty-shootout': '2026-12-09T19:53',
  'basketball': '2026-12-09T19:53',
  'goalkeeper': '2026-12-09T19:53',
  'carrom': '2026-12-09T21:03',
  'kite-fight': '2026-12-09T21:03',
  'bowling': '2026-12-09T21:03',
  'darts': '2026-12-09T21:03',
  'table-tennis': '2026-12-09T21:03',
  'free-kick': '2026-12-09T21:03',
  'car-racing': '2026-12-09T21:03',
  'badminton': '2026-12-10T10:11',
  'javelin': '2026-12-10T10:11',
  'long-jump': '2026-12-10T10:11',
  'golf-putt': '2026-12-10T10:11',
  'boxing': '2026-12-10T10:11',
  'kabaddi-raid': '2026-12-10T10:11',
  'gully-catch': '2026-12-10T10:11',
  'weme-flavour-catch': '2026-12-09T19:26',
  'weme-pass-the-packet': '2026-12-09T19:26',
  'weme-pack-the-crunch': '2026-12-09T19:26',
  'weme-half-half': '2026-12-09T19:26',
  'gift-catch': '2026-12-18T18:00',
  'snowball-smash': '2026-12-18T18:00',
  'light-the-tree': '2026-12-18T18:00',
  'sleigh-dash': '2026-12-18T18:00',
};
