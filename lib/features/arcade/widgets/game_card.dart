import 'package:flutter/material.dart';

import '../retro/arcade_clock.dart';
import '../retro/mini_screens.dart';
import '../retro/pixel_font.dart';
import '../retro/retro_palette.dart';

class GameCardData {
  final String id;
  final String title;
  final String eyebrow;
  final String description;
  final Color accent;
  final bool available;
  final String category; // 'Aura Arcade', 'Aura IQ', 'Sports' or a brand ('WeMe')
  final IconData icon;

  const GameCardData({
    required this.id,
    required this.title,
    required this.eyebrow,
    required this.description,
    required this.accent,
    required this.available,
    required this.category,
    required this.icon,
  });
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
    title: 'Catch The Aura',
    eyebrow: 'PRECISION',
    description: 'Catch shifting aura orbs before they disappear.',
    accent: Color(0xFF48D7FF),
    available: true,
    category: 'Aura Arcade',
    icon: Icons.radio_button_checked_rounded,
  ),
  GameCardData(
    id: 'swipe-direction-rush',
    title: 'Swipe Direction Rush',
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
    icon: Icons.adjust_rounded,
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
    icon: Icons.sports_soccer_rounded,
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
    icon: Icons.sports_tennis_rounded,
  ),
  GameCardData(
    id: 'javelin',
    title: 'Javelin',
    eyebrow: 'THROW',
    description: 'Swipe at 45° just before the foul line.',
    accent: Color(0xFFF97316),
    available: true,
    category: 'Sports',
    icon: Icons.sports_handball_rounded,
  ),
  GameCardData(
    id: 'long-jump',
    title: 'Long Jump',
    eyebrow: 'LEAP',
    description: 'Tap to sprint, hold at the board, fly.',
    accent: Color(0xFFEAB308),
    available: true,
    category: 'Sports',
    icon: Icons.directions_run_rounded,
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
    icon: Icons.sports_cricket_rounded,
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
    icon: Icons.adjust_rounded,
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
];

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
};

bool isNewArcadeGame(String id, int bestScore, {DateTime? now}) {
  final added = kArcadeGameAdded[id];
  if (added == null || bestScore > 0) return false;
  return (now ?? DateTime.now()).difference(DateTime.parse(added)).inDays < 21;
}

/// One game as a little arcade cabinet: a marquee band with its name, a live pixel screen of
/// how it's played, and a control panel with the player's high score.
class GameCard extends StatelessWidget {
  final GameCardData game;
  final int bestScore;
  final bool completed;
  final VoidCallback onTap;
  final bool dailyPick;

  const GameCard({
    super.key,
    required this.game,
    required this.bestScore,
    required this.completed,
    required this.onTap,
    this.dailyPick = false,
  });

  /// The cabinet colour: the Synthwave accents, handed out in catalogue order.
  /// Brand games keep the brand's own colour.
  static Color accentOf(GameCardData game) =>
      game.category == 'WeMe' ? game.accent : SynthPalette.accentFor(kArcadeGames.indexOf(game));

  /// The short name on the cabinet band (the long one doesn't fit at pixel size).
  static String bandName(GameCardData game) =>
      switch (game.id) {
        'swipe-direction-rush' => 'Swipe Rush',
        'weme-half-half' => 'Half + Half',
        'weme-pack-the-crunch' => 'Pack The Crunch',
        'cricket-super-over' => 'Super Over',
        'penalty-shootout' => 'Penalties',
        _ => game.title,
      }.toUpperCase();

  @override
  Widget build(BuildContext context) {
    final ac = accentOf(game);
    final time = ArcadeClock.of(context);
    final (tagText, tagColor, tagInk) =
        dailyPick
            ? ('★ PICK', SynthPalette.magenta, Colors.white)
            : isNewArcadeGame(game.id, bestScore)
            ? ('✦ NEW', const Color(0xFFB8FF3A), const Color(0xFF112000))
            : bestScore == 0
            ? ('NOT TRIED', SynthPalette.cyan, const Color(0xFF00222A))
            : bestScore >= 90
            ? ('👑 MASTER', SynthPalette.amber, const Color(0xFF2A1600))
            : ('+${100 - bestScore}', SynthPalette.purple, Colors.white);
    return Semantics(
      button: true,
      label:
          '${game.title}. ${bestScore > 0 ? 'High score $bestScore of 100' : 'Not played yet'}'
          '${completed ? ', played today' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: game.available ? onTap : null,
        child: Opacity(
          opacity: game.available ? 1 : .5,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0B0620),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black, width: 3),
              boxShadow: [
                BoxShadow(color: ac, spreadRadius: 2),
                const BoxShadow(color: Colors.black, offset: Offset(0, 6), spreadRadius: 2),
                BoxShadow(color: ac.withValues(alpha: .45), offset: const Offset(0, 8), blurRadius: 18, spreadRadius: -6),
              ],
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ac,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                        border: const Border(bottom: BorderSide(color: Colors.black, width: 3)),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: PixelText(bandName(game), scale: 2, color: const Color(0xFF0B0620)),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: AspectRatio(
                        aspectRatio: 64 / 40,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.black, width: 2),
                          ),
                          child: GameScreen(
                            gameId: game.id,
                            accent: ac,
                            time: time,
                            offset: kArcadeGames.indexOf(game) * .37,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 9),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PixelText(
                                  'HI ${bestScore > 0 ? bestScore.toString().padLeft(3, '0') : '---'}',
                                  scale: 2,
                                  color: bestScore > 0 ? SynthPalette.amber : SynthPalette.dim,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  game.eyebrow.toLowerCase(),
                                  style: const TextStyle(color: SynthPalette.mute, fontSize: 10.5, fontFamily: 'SpaceGrotesk'),
                                ),
                              ],
                            ),
                          ),
                          _Joystick(color: ac),
                          const SizedBox(width: 6),
                          const _Buttons(),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!completed)
                  Positioned(left: 11, top: 35, child: _Sticker(tagText, tagColor, tagInk))
                else
                  Positioned(
                    right: 8,
                    top: 38,
                    child: Transform.rotate(
                      angle: .2,
                      child: Container(
                        key: Key('arcade-played-${game.id}'),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .6),
                          border: Border.all(color: SynthPalette.green, width: 2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const PixelText('PLAYED', scale: 1.5, color: SynthPalette.green),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sticker extends StatelessWidget {
  final String text;
  final Color color;
  final Color ink;
  const _Sticker(this.text, this.color, this.ink);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.black, width: 1.5),
    ),
    child: Text(
      text,
      style: TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: .8, fontFamily: 'SpaceGrotesk'),
    ),
  );
}

class _Joystick extends StatelessWidget {
  final Color color;
  const _Joystick({required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 16,
    height: 18,
    child: Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Container(width: 4, height: 10, decoration: BoxDecoration(color: const Color(0xFFBBBBBB), borderRadius: BorderRadius.circular(2))),
        Positioned(
          top: 0,
          child: Container(width: 11, height: 11, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
      ],
    ),
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(width: 8, height: 8, decoration: const BoxDecoration(color: SynthPalette.magenta, shape: BoxShape.circle)),
      const SizedBox(width: 3),
      Container(width: 8, height: 8, decoration: const BoxDecoration(color: SynthPalette.cyan, shape: BoxShape.circle)),
    ],
  );
}
