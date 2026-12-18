/// Every Aura Arcade game scores out of 100, and that score is the Aura it earns; only a
/// player's best score in a game counts (client, 7 Dec 2026; backend ADR 170).
///
/// Each game keeps its own points while you play (combos, speed bonuses); at the end they turn
/// into 0–100 here. [floor] points or fewer is 0, [par] or more is 100, and in between it is a
/// straight line. Pars are set so a strong run reaches 100 and an average one lands near half.
const kArcadeMaxScore = 100;

class _Scale {
  final int floor;
  final int par;
  const _Scale(this.par, {this.floor = 0});
}

const _scales = <String, _Scale>{
  // Reflex
  'aura-flash-tap': _Scale(1000, floor: 500), // its points are 1200 − average ms: 200 ms → 100, 700 ms → 0
  'catch-the-aura': _Scale(500),
  'swipe-direction-rush': _Scale(900),
  'glow-hunt': _Scale(300),
  'perfect-stop': _Scale(800), // 8 rounds × 100
  'odd-shade': _Scale(400),
  'number-hunt': _Scale(700), // about 25 s for three boards
  'color-clash': _Scale(300),
  // Brain
  'pattern-rush': _Scale(1200),
  'blink-memory': _Scale(1600),
  'rule-breaker': _Scale(1200),
  'true-or-false': _Scale(250),
  'echo-sequence': _Scale(500), // reaching a 10-step sequence
  'unscramble': _Scale(200),
  'dot-count': _Scale(900),
  'target-sum': _Scale(200),
  // Sports & action (9 Dec 2026)
  'rooftop-runner': _Scale(1400), // a metre each, 15 a coin
  'cricket-super-over': _Scale(60), // runs off 12 balls
  'archery': _Scale(72), // 8 arrows, rings 10 to 1
  'penalty-shootout': _Scale(10), // goals from 10 kicks
  'basketball': _Scale(60), // 2 a basket, 3 a swish, doubled on fire
  'goalkeeper': _Scale(110), // +5 a save, −3 a goal
  'carrom': _Scale(10), // 1 a coin, 3 the queen, in 10 strikes
  'kite-fight': _Scale(60), // +5 a kite cut, −8 when you're cut
  'bowling': _Scale(90), // 6 frames: pins + 5 a strike, 2 a spare
  'darts': _Scale(300), // 9 darts
  'table-tennis': _Scale(70), // +1 a return, +5 a winner
  'free-kick': _Scale(100), // 10 a goal, 15 a top corner, 8 kicks
  'car-racing': _Scale(1400), // a metre each, 20 a boost
  'badminton': _Scale(60), // 1 a return, 3 a smash, 5 a winner
  'javelin': _Scale(210), // metres over 3 throws (about 70 each)
  'long-jump': _Scale(220), // tenths of a metre over 3 jumps (about 7.3 m each)
  'golf-putt': _Scale(45), // 6 greens: 10 a hole in one, 6 two putts, 3 three, 1 four
  'boxing': _Scale(90), // 3 a punch while he's open, 1 a jab
  'kabaddi-raid': _Scale(18), // 5 raids: a touch 1, the bonus line 1
  'gully-catch': _Scale(150), // 10 a catch + 2 a catch in a row
  // WeMe brand games
  'weme-flavour-catch': _Scale(160), // +5 a right catch, −6 a wrong one
  'weme-pass-the-packet': _Scale(100), // 4–10 a grab, −5 an early tap
  'weme-pack-the-crunch': _Scale(40), // one a chip packed
  'weme-half-half': _Scale(100), // ten cuts, up to 10 each
  // Christmas edition (18 Dec 2026)
  'gift-catch': _Scale(80), // 30 s: +2 a gift, +6 a gold gift, −5 a coal
  'snowball-smash': _Scale(66), // 20 s: +3 an elf, −8 a snowman, −1 a miss
  'light-the-tree': _Scale(450), // 10 a right light; finishing round 9 is 450
  'sleigh-dash': _Scale(1200), // a metre each, 15 a present
};

/// The lowest score (and Aura) a run shows or earns: never 0 (Ritesh, 11 Dec 2026: "Score should
/// not be 0"; the user, 14 Dec 2026: every game gives at least 1 Aura).
const kArcadeMinScore = 1;

/// [points] from game [gameId] as a score out of 100 (also the Aura it is worth), at least
/// [kArcadeMinScore].
int arcadeAura(String gameId, int points) {
  final s = _scales[gameId];
  if (s == null) return points.clamp(kArcadeMinScore, kArcadeMaxScore);
  final v = (points - s.floor) * kArcadeMaxScore / (s.par - s.floor);
  return v.round().clamp(kArcadeMinScore, kArcadeMaxScore);
}

/// What a move did to the score the player sees (out of 100), for a game's message: "+3",
/// "−5", or "" when the shown score didn't move (a 0 can't drop, small gains can round away).
/// Games count raw points while you play, so "−15" raw points may move the shown score by 5
/// (Suhani's report, 11 Dec 2026): messages show this instead.
String arcadeChange(String gameId, int before, int after) {
  final d = arcadeAura(gameId, after) - arcadeAura(gameId, before);
  return d > 0 ? '+$d' : d < 0 ? '−${-d}' : '';
}

/// [label] and the shown change, e.g. "Red! −5", or just [label] when nothing moved.
String arcadeChangeLabel(String label, String gameId, int before, int after) {
  final c = arcadeChange(gameId, before, after);
  return c.isEmpty ? label : '$label  $c';
}

/// The games that have a scale (all of them); a test checks it matches the catalogue.
Iterable<String> get arcadeScaledGames => _scales.keys;
