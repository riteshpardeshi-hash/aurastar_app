"""Paints the Arcade cards' pictures into assets/images/arcade (ADR 055).
pip install numpy scipy pillow; python tool/arcade_art/run.py [game id ...]; about 25 s each.
FLUTTER_ROOT must point at the Flutter SDK: a few figures are cut from its Material icon font."""
import sys
from multiprocessing import Pool
from pathlib import Path

import games  # noqa: F401  registers every game's picture
import paint

WIDTH = 660
OUT = Path(__file__).parents[2] / 'assets/images/arcade'
# Game id in the app: its function here.
IDS = {
    'aura-flash-tap': 'flash', 'catch-the-aura': 'catch', 'swipe-direction-rush': 'swipe', 'glow-hunt': 'glow',
    'perfect-stop': 'stop', 'odd-shade': 'shade', 'number-hunt': 'number', 'color-clash': 'clash',
    'pattern-rush': 'pattern', 'blink-memory': 'blink', 'rule-breaker': 'rule', 'true-or-false': 'truefalse',
    'echo-sequence': 'echo', 'unscramble': 'unscramble', 'dot-count': 'dots', 'target-sum': 'target',
    'rooftop-runner': 'rooftop', 'cricket-super-over': 'cricket', 'archery': 'archery',
    'penalty-shootout': 'penalty', 'basketball': 'basketball', 'goalkeeper': 'goalkeeper', 'carrom': 'carrom',
    'kite-fight': 'kite', 'bowling': 'bowling', 'darts': 'darts', 'table-tennis': 'tabletennis',
    'free-kick': 'freekick', 'car-racing': 'car', 'badminton': 'badminton', 'javelin': 'javelin',
    'long-jump': 'longjump', 'golf-putt': 'golf', 'boxing': 'boxing', 'kabaddi-raid': 'kabaddi',
    'gully-catch': 'gully', 'weme-flavour-catch': 'weme-catch', 'weme-pass-the-packet': 'weme-pass',
    'weme-pack-the-crunch': 'weme-pack', 'weme-half-half': 'weme-half',
}


def draw(game_id):
    name = IDS[game_id]
    p = paint.P(WIDTH * paint.SS, seed=sum(map(ord, name)) % 97)
    paint.ART[name](p)
    p.done(OUT / f'{game_id}.webp', WIDTH)
    return game_id


if __name__ == '__main__':
    with Pool(3) as pool:
        for done in pool.imap_unordered(draw, sys.argv[1:] or IDS):
            print(done, flush=True)
