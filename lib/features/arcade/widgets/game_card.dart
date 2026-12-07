import 'package:flutter/material.dart';

class GameCardData {
  final String id;
  final String title;
  final String eyebrow;
  final String description;
  final Color accent;
  final bool available;
  final String category; // 'Aura Arcade' or 'Aura IQ'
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

/// Every game, Aura Arcade (reflex) first, then Aura IQ (brain); 16 since 7 Dec 2026.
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
];

class GameCard extends StatelessWidget {
  final GameCardData game;
  final int bestScore;
  final bool completed;
  final VoidCallback onTap;

  const GameCard({
    super.key,
    required this.game,
    required this.bestScore,
    required this.completed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: game.available ? onTap : null,
      child: Opacity(
        opacity: game.available ? 1.0 : 0.52,
        child: Container(
          constraints: const BoxConstraints(minHeight: 164),
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: const Color(0xFF11172B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: game.accent),
          ),
          padding: const EdgeInsets.all(20),
          child: Stack(
            children: [
              Positioned(
                right: -40,
                top: -70,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(color: game.accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        game.eyebrow,
                        style: TextStyle(
                          color: game.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                          fontFamily: 'SpaceGrotesk',
                        ),
                      ),
                      Text(
                        completed
                            ? 'DONE TODAY'
                            : game.available
                            ? 'PLAY'
                            : 'SOON',
                        style: const TextStyle(
                          color: Color(0xFF9CA8C7),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          fontFamily: 'SpaceGrotesk',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    game.title,
                    style: const TextStyle(
                      color: Color(0xFFF7F8FF),
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'ClashDisplay',
                      wordSpacing: 5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    width: MediaQuery.of(context).size.width * 0.72,
                    child: Text(
                      game.description,
                      style: const TextStyle(
                        color: Color(0xFF9CA8C7),
                        fontSize: 14,
                        height: 1.43,
                        fontFamily: 'SpaceGrotesk',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    bestScore > 0 ? 'BEST  $bestScore / 100' : 'NO SCORE YET · UP TO 100 AURA',
                    style: const TextStyle(
                      color: Color(0xFFF7F8FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                      fontFamily: 'SpaceGrotesk',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
