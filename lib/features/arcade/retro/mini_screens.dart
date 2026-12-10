import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'pixel_font.dart';
import 'retro_palette.dart';

/// Each arcade game's little pixel screen: a short loop of how the game is played, drawn on
/// a 64×40 grid and scaled up with hard edges. One painter for all 16, picked by game id.
class GameScreenPainter extends CustomPainter {
  final String gameId;
  final Color accent;
  final ValueListenable<double> time;
  final double offset;

  GameScreenPainter({required this.gameId, required this.accent, required this.time, this.offset = 0})
    : super(repaint: time);

  static const w = 64.0, h = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / w, size.height / h);
    final p = _Px(canvas);
    final t = time.value + offset;
    _background(p, t);
    (_draw[gameId] ?? _flash)(p, t, accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(GameScreenPainter old) => old.gameId != gameId || old.accent != accent || old.time != time;

  void _background(_Px p, double t) {
    p.rect(0, 0, w, h, const Color(0xFF0A0418));
    final grid = accent.withValues(alpha: .14);
    for (var x = (t * 6 % 8).floorToDouble(); x < w; x += 8) {
      p.rect(x, 0, 1, h, grid);
    }
    for (var y = 0.0; y < h; y += 8) {
      p.rect(0, y, w, 1, grid);
    }
  }

  static const _white = Colors.white;
  static const _panel = SynthPalette.surface;
  static const _dim = SynthPalette.dim;
  static const _good = SynthPalette.green;
  static const _bad = SynthPalette.red;
  static const _gold = SynthPalette.amber;

  static final Map<String, void Function(_Px, double, Color)> _draw = {
    'aura-flash-tap': _flash,
    'catch-the-aura': _catch,
    'swipe-direction-rush': _swipe,
    'glow-hunt': _glow,
    'perfect-stop': _stop,
    'odd-shade': _odd,
    'number-hunt': _hunt,
    'color-clash': _clash,
    'pattern-rush': _pattern,
    'blink-memory': _blink,
    'rule-breaker': _rule,
    'true-or-false': _trueFalse,
    'echo-sequence': _echo,
    'unscramble': _unscramble,
    'dot-count': _dots,
    'target-sum': _sum,
    'rooftop-runner': _runner,
    'cricket-super-over': _cricket,
    'archery': _archery,
    'penalty-shootout': _penalty,
    'basketball': _basket,
    'goalkeeper': _keeper,
    'carrom': _carrom,
    'kite-fight': _kiteFight,
    'bowling': _bowling,
    'darts': _darts,
    'table-tennis': _tableTennis,
    'free-kick': _freeKick,
    'car-racing': _racing,
    'badminton': _badminton,
    'javelin': _javelin,
    'long-jump': _longJump,
    'golf-putt': _golf,
    'boxing': _boxing,
    'kabaddi-raid': _kabaddi,
    'gully-catch': _gully,
    'weme-flavour-catch': _wemeCatch,
    'weme-pass-the-packet': _wemePass,
    'weme-pack-the-crunch': _wemePack,
    'weme-half-half': _wemeHalf,
  };

  // Rooftop Runner: rooftops scroll past with gaps; the runner hops each one.
  static void _runner(_Px p, double t, Color ac) {
    const roof = Color(0xFF2A1450);
    final scroll = t * 22 % 30;
    for (var i = -1; i < 4; i++) {
      final x = i * 30 - scroll;
      final top = 26.0 + (i + (t * 22 / 30).floor()) % 3 * 2;
      p.rect(x, top, 22, 40 - top, roof);
      p.rect(x, top, 22, 1, ac);
      for (var wy = top + 3; wy < 39; wy += 4) {
        p.rect(x + 3, wy, 2, 2, _gold.withValues(alpha: .6));
        p.rect(x + 12, wy, 2, 2, _gold.withValues(alpha: .6));
      }
    }
    // The gap reaches the runner at x 18 every 30/22 s; he is in the air across it.
    final ph = (t * 22 + 18) % 30 / 30;
    final jump = ph > .6 ? math.sin((ph - .6) / .4 * math.pi) * 9 : 0.0;
    final y = 26 - jump;
    p.rect(17, y - 8, 3, 5, const Color(0xFF7FF3FF));
    p.disc(18, y - 10, 1.5, SynthPalette.magenta);
    final leg = (t * 10).floor().isEven ? 1.0 : -1.0;
    p.rect(17 + leg, y - 3, 1, 3, _white);
    p.rect(19 - leg, y - 3, 1, 3, _white);
    p.disc(50, 8, 3, _gold);
  }

  // Cricket: the ball comes down the pitch, the bat swings, SIX!
  static void _cricket(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF1E6B34));
    p.rect(27, 4, 10, 32, const Color(0xFFC9A46A));
    final ph = t % 2.4;
    if (ph < 1.2) {
      final k = ph / 1.2;
      p.disc(32 + k * 2, 6 + k * 26 - math.sin(k * math.pi) * 4, 1, _bad);
      p.rect(27, 30, 2, 7, const Color(0xFFE8C486));
    } else {
      final k = (ph - 1.2) / 1.2;
      p.disc(32 - k * 26, 32 - k * 30, 1, _bad);
      p.rect(27, 33, 8, 2, const Color(0xFFE8C486));
      p.ctext('SIX', 48, 10, _gold);
    }
    for (var i = 0; i < 3; i++) {
      p.rect(30 + i * 2, 34, 1, 4, _white);
    }
  }

  // Archery: rings, and an arrow thunks into the gold.
  static void _archery(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 22, const Color(0xFF2B5B8A));
    p.rect(0, 22, 64, 18, const Color(0xFF2D6B25));
    const rings = [_white, Color(0xFF111111), Color(0xFF1D9BF0), _bad, _gold];
    for (var i = 0; i < 5; i++) {
      p.disc(32, 16, 11 - i * 2.2, rings[i]);
    }
    final ph = t % 2;
    if (ph < .8) {
      final k = ph / .8;
      p.rect(32, 38 - k * 20, 1, 4, const Color(0xFFB07A3A));
    } else {
      p.rect(32, 16, 1, 5, const Color(0xFFB07A3A));
      p.rect(31, 20, 3, 2, SynthPalette.magenta);
      p.ctext('10', 52, 3, _gold);
    }
  }

  // Penalty Shootout: the keeper dives the wrong way; the ball hits the top corner.
  static void _penalty(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF1F6B2A));
    p.stroke(const Rect.fromLTWH(10.5, 4.5, 43, 16), _white);
    p.rect(10, 4, 1, 17, _white);
    p.rect(53, 4, 1, 17, _white);
    final ph = t % 2.4, k = (ph / 1.2).clamp(0.0, 1.0);
    final dive = k * 10;
    p.rect(30 - dive, 12, 5, 8, _gold);
    p.disc(32 - dive, 10, 1.5, const Color(0xFFFFD8B0));
    p.disc(32 + k * 17, 34 - k * 26, 1.5, _white);
    if (ph > 1.2) p.ctext('GOAL', 32, 26, _good);
  }

  // Basketball: the ball arcs up and drops through the hoop.
  static void _basket(_Px p, double t, Color ac) {
    p.rect(0, 28, 64, 12, const Color(0xFF9A6330));
    p.rect(38, 4, 18, 12, _white);
    p.stroke(const Rect.fromLTWH(43.5, 7.5, 7, 5), _bad);
    p.rect(40, 16, 12, 1, _bad);
    for (var i = 0; i < 4; i++) {
      p.rect(41 + i * 3, 17, 1, 4, _dim);
    }
    final k = t % 1.8 / 1.8;
    final x = 10 + k * 36, y = 34 - math.sin(k * math.pi * .92) * 28 + (k > .8 ? (k - .8) * 40 : 0);
    p.disc(x, y, 2, const Color(0xFFF97316));
    if (k > .85) p.ctext('SWISH', 22, 3, _gold);
  }

  // Goalkeeper: shots fly in; the keeper slides across and saves.
  static void _keeper(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF1F6B2A));
    p.rect(6, 31, 52, 1, _white);
    p.rect(6, 31, 1, 8, _white);
    p.rect(57, 31, 1, 8, _white);
    final ph = t % 1.6 / 1.6;
    final shot = (t / 1.6).floor() % 3;
    final to = 16.0 + shot * 16;
    final x = 32 + (to - 32) * ph, y = 4 + ph * 24;
    p.disc(x, y, 1.5, _white);
    final kx = 32 + (to - 32) * math.min(1, ph * 1.3);
    p.rect(kx - 3, 26, 7, 5, SynthPalette.magenta);
    p.rect(kx - 5, 26, 2, 2, _good);
    p.rect(kx + 4, 26, 2, 2, _good);
    if (ph > .85) p.ctext('SAVE', 32, 2, _good);
  }

  // Carrom: the striker flies up and knocks a coin into the corner pocket.
  static void _carrom(_Px p, double t, Color ac) {
    p.rect(8, 2, 48, 36, const Color(0xFF5A3416));
    p.rect(10, 4, 44, 32, const Color(0xFFF1D39A));
    for (final (x, y) in const [(11.0, 5.0), (52.0, 5.0), (11.0, 34.0), (52.0, 34.0)]) {
      p.disc(x, y, 1.5, const Color(0xFF120A04));
    }
    final k = t % 2 / 2;
    p.disc(32, 20, 2, _bad);
    p.disc(28, 17, 1.5, _white);
    p.disc(36, 23, 1.5, const Color(0xFF1F1F1F));
    final cx = k < .5 ? 40.0 : 40 + (k - .5) * 24, cy = k < .5 ? 14.0 : 14 - (k - .5) * 18;
    if (k < .95) p.disc(cx, cy, 1.5, _white);
    p.disc(32, 32 - math.min(.5, k) * 34, 2.5, const Color(0xFF7FF3FF));
  }

  // Kite Fight: your pink kite swoops across an orange kite's string; it tumbles.
  static void _kiteFight(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFFFFB25A));
    final k = t % 2.4 / 2.4;
    final rx = 14.0 + k * 20, ry = 10 + (k > .5 ? (k - .5) * 50 : 0);
    for (var i = 0; i < 8; i++) {
      p.rect(rx - i * 2, ry + 3 + i * 3, 1, 1, const Color(0xFF6B3A1A));
    }
    p.rect(rx - 2, ry - 2, 5, 5, const Color(0xFFF59E0B));
    final mx = 50 - k * 34, my = 18 + math.sin(t * 3) * 3;
    for (var i = 0; i < 8; i++) {
      p.rect(mx + (32 - mx) * i / 8, my + 3 + (40 - my) * i / 8, 1, 1, SynthPalette.magenta);
    }
    p.rect(mx - 2, my - 2, 5, 5, SynthPalette.magenta);
    if (k > .5) p.ctext('CUT!', 48, 2, _white);
  }

  // Bowling: the ball rolls up the lane into the pins; STRIKE.
  static void _bowling(_Px p, double t, Color ac) {
    p.rect(22, 0, 20, 40, const Color(0xFFC99158));
    final k = t % 2 / 2;
    final hit = k > .6;
    for (var row = 0; row < 4; row++) {
      for (var i = 0; i <= row; i++) {
        final x = 32 + (i - row / 2) * 4, y = 4 + (3 - row) * 3.0;
        hit ? p.rect(x + (i - row / 2) * 6 * (k - .6) * 3, y - 2 * (k - .6) * 8, 1, 2, _white) : p.rect(x, y, 1, 2, _white);
      }
    }
    if (!hit) p.disc(32, 36 - k / .6 * 24, 2, SynthPalette.violet);
    if (hit) p.ctext('STRIKE', 32, 30, _gold);
  }

  // Darts: the shaky sight wobbles; a dart lands in the treble 20.
  static void _darts(_Px p, double t, Color ac) {
    const cx = 32.0, cy = 20.0;
    p.disc(cx, cy, 17, const Color(0xFF16A34A));
    p.disc(cx, cy, 15, const Color(0xFF111111));
    p.disc(cx, cy, 10, _bad);
    p.disc(cx, cy, 9, const Color(0xFFF3E2B8));
    p.disc(cx, cy, 2, _bad);
    final k = t % 2.4;
    if (k < 1.6) {
      final x = cx + math.sin(t * 2.6) * 9, y = cy - 6 + math.sin(t * 3.8) * 6;
      p.rect(x - 3, y, 7, 1, const Color(0xFF7FF3FF));
      p.rect(x, y - 3, 1, 7, const Color(0xFF7FF3FF));
    } else {
      p.rect(cx, cy - 9, 1, 4, _white);
      p.rect(cx + 1, cy - 6, 2, 2, SynthPalette.magenta);
      p.ctext('T20', 52, 2, _gold);
    }
  }

  // Table Tennis: the ball goes back and forth between the two bats.
  static void _tableTennis(_Px p, double t, Color ac) {
    p.rect(10, 4, 44, 32, const Color(0xFF1D4ED8));
    p.rect(10, 19, 44, 1, _white);
    p.rect(31, 4, 1, 32, const Color(0x80FFFFFF));
    final k = t % 1.6 / 1.6, there = k < .5;
    final by = there ? 34 - k * 2 * 28 : 6 + (k - .5) * 2 * 28;
    final bx = 32 + math.sin(t * 2.1) * 12;
    p.rect(bx - 4, 2, 9, 2, const Color(0xFF111111));
    p.rect(bx - 4 + math.sin(t * 2.1 + .5) * 3, 36, 9, 2, _bad);
    p.disc(bx, by, 1, const Color(0xFFFFF7D6));
  }

  // Free Kick: the ball bends round the wall into the top corner.
  static void _freeKick(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF1F6B2A));
    p.stroke(const Rect.fromLTWH(14.5, 2.5, 35, 11), _white);
    for (var i = 0; i < 4; i++) {
      p.rect(24 + i * 4, 20, 3, 5, _bad);
    }
    final k = t % 2.2 / 2.2;
    final x = 30 + math.sin(k * math.pi) * -14 + k * 16, y = 36 - k * 31;
    if (k < .95) p.disc(x, y, 1.5, _white);
    if (k > .85) p.ctext('GOAL', 32, 30, _good);
  }

  // Car Racing: the road streams by; your car swerves past traffic.
  static void _racing(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF14361D));
    p.rect(14, 0, 36, 40, const Color(0xFF2B2B33));
    for (var y = (t * 30 % 8) - 8; y < 40; y += 8) {
      p.rect(25, y, 1, 4, const Color(0xFFFFD23F));
      p.rect(38, y, 1, 4, const Color(0xFFFFD23F));
    }
    final ty = (t * 22 % 56) - 12;
    p.rect(29, ty, 6, 9, _gold);
    final lane = ty > 10 && ty < 32 ? 1 : 0;
    final mx = [32.0, 44.0][lane];
    p.rect(mx - 3, 28, 6, 9, SynthPalette.magenta);
    p.rect(mx - 2, 29, 4, 2, const Color(0xFFFFF7D6));
  }

  // Badminton: the shuttle arcs over the net; the low one gets smashed.
  static void _badminton(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF15803D));
    p.rect(4, 19, 56, 2, _white);
    final k = t % 2 / 2, there = k < .5;
    final q = there ? k * 2 : (k - .5) * 2;
    final y = there ? 34 - q * 28 : 6 + q * 28;
    final x = 20 + (there ? q : 1 - q) * 24;
    p.disc(x, y - math.sin(q * math.pi) * 5, 1, _white);
    p.disc(30, 4, 2, const Color(0xFF38BDF8));
    p.disc(x, 35, 2, ac);
    if (!there && q > .8) p.ctext('SMASH', 32, 24, _gold);
  }

  // Javelin: the athlete runs to the line and the javelin sails out.
  static void _javelin(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 28, const Color(0xFF1E1B4B));
    p.rect(0, 28, 64, 12, const Color(0xFF166534));
    p.rect(14, 27, 1, 3, _white);
    final k = t % 2.4 / 2.4;
    final rx = k < .4 ? 2 + k / .4 * 11 : 13.0;
    p.rect(rx, 21, 2, 7, ac);
    if (k > .4) {
      final q = (k - .4) / .6, x = 14 + q * 44, y = 20 - math.sin(q * math.pi) * 14;
      p.rect(x - 3, y, 7, 1, _white);
    }
    if (k > .95) p.ctext('78M', 46, 2, _gold);
  }

  // Long Jump: run, take off from the board, land in the sand.
  static void _longJump(_Px p, double t, Color ac) {
    p.rect(0, 30, 34, 3, const Color(0xFFB91C1C));
    p.rect(34, 30, 30, 3, const Color(0xFFFDE68A));
    p.rect(33, 30, 2, 3, _white);
    final k = t % 2.2 / 2.2;
    final x = k < .45 ? 2 + k / .45 * 31 : 33 + (k - .45) / .55 * 24;
    final y = k < .45 ? 23.0 : 23 - math.sin((k - .45) / .55 * math.pi) * 12;
    p.rect(x, y, 2, 7, ac);
    if (k > .9) p.ctext('8.1M', 46, 4, _gold);
  }

  // Golf Putt: the ball curls across the slope into the cup.
  static void _golf(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF22A355));
    p.disc(46, 8, 2, const Color(0xFF052E16));
    p.rect(46, 0, 1, 7, _white);
    p.rect(47, 0, 3, 2, _bad);
    final k = math.min(1.0, t % 2.4 / 1.8);
    final x = 16 + k * 30 - math.sin(k * math.pi) * 10, y = 34 - k * 26;
    if (k < 1) p.disc(x, y, 1, _white);
    if (k >= 1) p.ctext('IN ONE', 32, 26, _gold);
  }

  // Boxing: his glove glows, you slip it, then the punches land.
  static void _boxing(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFF140A0A));
    p.disc(32, 13, 6, const Color(0xFFC68642));
    p.rect(26, 19, 12, 12, const Color(0xFFC68642));
    final k = t % 2 / 2;
    final glow = k < .4;
    p.disc(glow ? 44 : 39, 18, 3, glow ? _gold : _bad);
    p.disc(25, 18, 3, _bad);
    final punch = k > .55 && (k * 10).floor().isEven;
    p.disc(punch ? 30 : 22, punch ? 16 : 35, 3, const Color(0xFF2563EB));
    p.disc(42, 35, 3, const Color(0xFF2563EB));
    if (k > .55) p.ctext('POW', 52, 4, _gold);
  }

  // Kabaddi Raid: the raider crosses the line, tags a defender and runs back.
  static void _kabaddi(_Px p, double t, Color ac) {
    p.rect(0, 0, 64, 40, const Color(0xFFB45309));
    p.rect(0, 28, 64, 1, _white);
    final k = t % 2.6 / 2.6;
    for (var i = 0; i < 4; i++) {
      p.disc(14 + i * 12, 10 + (i.isOdd ? 3 : 0), 2, i == 2 && k > .45 ? _dim : const Color(0xFF2563EB));
    }
    final y = k < .45 ? 36 - k / .45 * 22 : 14 + (k - .45) / .55 * 22;
    p.disc(38, y, 2, _bad);
    if (k > .85) p.ctext('+1', 52, 30, _good);
  }

  // Gully Catch: the batter skies it and the fielder runs under it.
  static void _gully(_Px p, double t, Color ac) {
    p.rect(0, 0, 10, 40, const Color(0xFFF472B6));
    p.rect(54, 0, 10, 40, const Color(0xFFFBBF24));
    p.rect(10, 0, 44, 40, const Color(0xFF78716C));
    p.disc(32, 4, 2, const Color(0xFF7C3AED));
    final k = t % 2.2 / 2.2;
    final gx = 32 + k * 12, gy = 4 + k * 28;
    p.disc(gx, gy, 1, const Color(0x80000000));
    p.disc(gx, gy - math.sin(k * math.pi) * 10, 1, _bad);
    final fx = 30 + math.min(1.0, k * 1.4) * 14;
    p.disc(fx, 33, 2, ac);
    if (k > .92) p.ctext('OUT!', 32, 14, _good);
  }

  static const _weme = [Color(0xFF1FA6A8), Color(0xFFC4161C), Color(0xFF2E9E4F)];
  static const _wemeNames = ['NIMBU', 'MIRCHI', 'CREAM'];
  static const _chipGold = Color(0xFFE8B04A);

  // WeMe Flavour Catch: chips of three flavours fall; the packet slides to the called one.
  static void _wemeCatch(_Px p, double t, Color ac) {
    final call = (t / 3).floor() % 3;
    p.ctext(_wemeNames[call], 32, 1, _weme[call]);
    var aim = 32.0;
    for (var i = 0; i < 5; i++) {
      final k = (i + (t / 3).floor()) % 3;
      final x = 6 + _rnd(i * 7.0) * 52, y = (t * 14 + i * 9) % 34 + 7;
      p.disc(x, y, 2.5, _weme[k]);
      p.disc(x, y, 1, _chipGold);
      if (k == call && y > 14) aim = x;
    }
    final px = 32 + (aim - 32) * (.5 + .5 * math.sin(t * 2));
    p.rect(px - 4, 32, 9, 8, _white);
    p.rect(px - 3, 33, 7, 6, _weme[call]);
  }

  // WeMe Pass the Packet: the packet goes round the circle; grab it at the bottom seat.
  static void _wemePass(_Px p, double t, Color ac) {
    final seat = (t * 1.6).floor() % 6;
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 2 + i * math.pi / 3;
      p.disc(32 + math.cos(a) * 15, 20 + math.sin(a) * 15, 2.5, i == 0 && seat == 0 ? _gold : SynthPalette.mute);
    }
    final a = math.pi / 2 + seat * math.pi / 3;
    p.rect(32 + math.cos(a) * 8 - 2, 20 + math.sin(a) * 8 - 3, 5, 6, const Color(0xFFB5182B));
    if (seat == 0) p.ctext('GRAB!', 32, 1, _gold);
  }

  // WeMe Pack the Crunch: chips stick round a spinning packet; one more flies up.
  static void _wemePack(_Px p, double t, Color ac) {
    final rot = t * 1.8;
    for (var i = 0; i < 5; i++) {
      final a = rot + i * 1.25;
      p.disc(32 + math.cos(a) * 11, 14 + math.sin(a) * 11, 2, _chipGold);
    }
    p.disc(32, 14, 7, _white);
    p.disc(32, 14, 6, const Color(0xFF2E9E4F));
    final fly = (t * 1.2) % 1;
    p.disc(32, 38 - fly * 14, 2, _chipGold);
    p.ctext('PACK', 32, 34, _dim);
  }

  // WeMe Half for You, Half for Me: a knife sweeps; the chip splits 50/50.
  static void _wemeHalf(_Px p, double t, Color ac) {
    final ph = t % 2.4;
    final cut = ph > 1.4;
    final split = cut ? 3.0 : 0.0;
    p.disc(32 - split, 18, 11, _chipGold);
    if (cut) {
      p.rect(31, 6, 3, 25, const Color(0xFF0A0418));
      p.disc(32 + split, 18, 11, _chipGold);
      p.rect(29 + split, 6, 3, 25, const Color(0xFF0A0418));
      p.ctext('50|50', 32, 33, _good);
    } else {
      final kx = 32 + math.sin(t * 3) * 12;
      p.rect(kx, 3, 1, 30, _white);
      p.ctext('CUT', 32, 33, _dim);
    }
    p.disc(26, 15, 1, const Color(0xFFFF5A1F));
    p.disc(36, 21, 1, const Color(0xFFFF5A1F));
  }

  // Wait… then FLASH: tap the instant the aura flashes.
  static void _flash(_Px p, double t, Color ac) {
    final ph = t % 1.8, on = ph > 1.25 && ph < 1.55;
    final r = on ? 9 + ((ph - 1.25) * 30).floorToDouble() : 6 + math.sin(t * 4) * 1.2;
    if (on) p.disc(32, 20, r + 4, _white.withValues(alpha: .15));
    p.disc(32, 20, r.floorToDouble(), on ? _white : ac);
    p.disc(32, 20, math.max(2, r.floorToDouble() - 4), on ? _gold : SynthPalette.panel);
    if (on) {
      p.ctext('TAP!', 32, 2, _gold);
      for (var i = 0; i < 8; i++) {
        final a = i / 8 * math.pi * 2, d = r + 5;
        p.rect(32 + math.cos(a) * d, 20 + math.sin(a) * d, 2, 2, _white);
      }
    } else {
      p.ctext('WAIT', 32, 2, SynthPalette.purple);
    }
  }

  // Orbs drift; the crosshair locks onto one.
  static void _catch(_Px p, double t, Color ac) {
    final target = (t / 1.2).floor() % 3;
    var tx = 0.0, ty = 0.0;
    const orbs = [(0.0, 1.3), (2.0, 1.7), (4.0, 1.1)];
    for (var i = 0; i < 3; i++) {
      final (o, s) = orbs[i];
      final x = 32 + math.sin(t * s + o) * 24, y = 20 + math.cos(t * s * 1.3 + o) * 13;
      p.disc(x, y, 3, i == target ? _white : ac);
      p.disc(x, y, 1, const Color(0xFF0A0418));
      if (i == target) {
        tx = x;
        ty = y;
      }
    }
    p.rect(tx - 5, ty, 3, 1, _gold);
    p.rect(tx + 3, ty, 3, 1, _gold);
    p.rect(tx, ty - 5, 1, 3, _gold);
    p.rect(tx, ty + 3, 1, 3, _gold);
  }

  // An arrow points one way, then slides off in that direction.
  static void _swipe(_Px p, double t, Color ac) {
    final k = (t / .9).floor() % 4, ph = (t % .9) / .9;
    final off = ph > .6 ? (ph - .6) * 60 : 0.0;
    p.canvas.save();
    p.canvas.translate(32, 20);
    p.canvas.rotate(const [0.0, math.pi, -math.pi / 2, math.pi / 2][k]);
    p.rect(-10 + off, -2, 12, 5, ac);
    for (var i = 0; i < 7; i++) {
      p.rect(2 + i + off, -7 + i.toDouble(), 1, 15 - 2.0 * i, ac);
    }
    for (var i = 1; i < 4; i++) {
      p.rect(-16 - i * 4 + off, 0, 2, 1, _white);
    }
    p.canvas.restore();
    p.ctext('SWIPE', 32, 33, SynthPalette.pink);
  }

  // Glows light up; violet ones are taps, red ones are traps.
  static void _glow(_Px p, double t, Color ac) {
    for (var i = 0; i < 12; i++) {
      final gx = 10.0 + (i % 4) * 15, gy = 8.0 + (i ~/ 4) * 12;
      final cycle = t * 1.5 + _rnd(i.toDouble()) * 5;
      final ph = cycle % 3, lit = ph < 1;
      final red = _rnd(i * 3.0 + (cycle / 3).floor()) > .7;
      p.disc(gx, gy, lit ? 3 : 1, lit ? (red ? _bad : SynthPalette.pink) : SynthPalette.line);
      if (lit && !red && ph < .25) p.disc(gx, gy, 5, _white.withValues(alpha: .25));
    }
  }

  // A marker sweeps; stop it inside the shrinking zone.
  static void _stop(_Px p, double t, Color ac) {
    final zw = 6 + (math.sin(t * .5)).abs() * 14, zx = 32 - zw / 2;
    p.rect(6, 18, 52, 6, _panel);
    p.rect(zx, 18, zw, 6, _good);
    final mx = 6 + (math.sin(t * 2.4) * .5 + .5) * 52;
    p.rect(mx - 1, 13, 3, 16, _gold);
    final inZone = mx > zx && mx < zx + zw;
    p.ctext(inZone ? 'PERFECT' : 'STOP!', 32, 4, inZone ? _good : _gold);
    p.ctext('TAP', 32, 32, _dim);
  }

  // One tile is a shade off; it gets spotted.
  static void _odd(_Px p, double t, Color ac) {
    final round = (t / 2.2).floor(), odd = (_rnd(round.toDouble()) * 16).floor();
    final base = HSLColor.fromColor(ac);
    for (var i = 0; i < 16; i++) {
      final c = base.withLightness((i == odd ? .66 : .52)).toColor();
      p.rect(8.0 + (i % 4) * 12, 1 + (i ~/ 4) * 9.5, 10, 8, c);
    }
    if (t % 2.2 > 1.4) {
      final x = 8.0 + (odd % 4) * 12, y = 1 + (odd ~/ 4) * 9.5;
      p.stroke(Rect.fromLTWH(x - 1.5, y - 1.5, 13, 11), _white);
    }
  }

  // 1 → 16 light up in order.
  static void _hunt(_Px p, double t, Color ac) {
    final n = (t * 3).floor() % 17;
    const order = [7, 2, 12, 5, 15, 1, 9, 14, 3, 11, 6, 16, 10, 4, 13, 8];
    for (var i = 0; i < 16; i++) {
      final v = order[i], x = 2.0 + (i % 4) * 16, y = 1.0 + (i ~/ 4) * 10;
      final done = v <= n;
      p.rect(x, y, 14, 8, done ? ac : _panel);
      p.text('$v', x + (v > 9 ? 1 : 5), y + 2, done ? const Color(0xFF12052A) : SynthPalette.mute);
    }
  }

  // The word and its colour disagree (or not).
  static void _clash(_Px p, double t, Color ac) {
    const words = [('RED', SynthPalette.cyan, false), ('BLUE', SynthPalette.purple, true), ('GREEN', SynthPalette.magenta, false), ('GOLD', SynthPalette.amber, true)];
    final (w, col, ok) = words[(t / 1.1).floor() % 4];
    p.ctext(w, 32, 9, col, scale: 2);
    if (t % 1.1 > .55) p.ctext(ok ? 'MATCH' : 'CLASH', 32, 28, ok ? _good : _bad);
  }

  // 2 4 8 → ?
  static void _pattern(_Px p, double t, Color ac) {
    const seqs = [[2, 4, 8, 16], [3, 6, 9, 12], [1, 4, 9, 16], [5, 10, 20, 40]];
    final s = seqs[(t / 2.4).floor() % 4], ph = t % 2.4;
    p.ctext(s.take(3).join(' '), 32, 8, _white);
    p.ctext(ph > 1.4 ? '${s[3]}' : '?', 32, 20, ph > 1.4 ? _gold : ac, scale: 2);
  }

  // Cells blink, go dark, then get tapped back.
  static void _blink(_Px p, double t, Color ac) {
    final round = (t / 2.6).floor(), ph = t % 2.6;
    for (var i = 0; i < 16; i++) {
      final x = 10.0 + (i % 4) * 12, y = 1 + (i ~/ 4) * 9.5;
      final sel = _rnd(round * 16.0 + i) > .68;
      final show = ph < .9 || (ph > 1.6 && sel && (ph - 1.6) * 6 > (i % 5));
      p.rect(x, y, 10, 8, show && sel ? ac : _panel);
      if (show && sel) p.rect(x + 1, y + 1, 3, 2, _white);
    }
    p.ctext(ph < .9 ? 'LOOK' : ph < 1.6 ? '...' : 'TAP', 58, 33, _dim);
  }

  // Four numbers share a rule; the odd one shakes.
  static void _rule(_Px p, double t, Color ac) {
    const sets = [[2, 4, 7, 8, 2], [3, 9, 12, 15, 1], [10, 20, 25, 40, 2]];
    final s = sets[(t / 2.4).floor() % 3], ph = t % 2.4;
    for (var i = 0; i < 4; i++) {
      final odd = i == s[4] && ph > 1.2;
      final x = 4.0 + i * 15 + (odd ? math.sin(t * 40) * 1.5 : 0);
      p.rect(x, 12, 13, 14, odd ? _bad : _panel);
      p.ctext('${s[i]}', x + 6.5, 17, odd ? _white : SynthPalette.mute);
    }
    p.ctext(ph > 1.2 ? 'BROKEN!' : 'FIND IT', 32, 32, ph > 1.2 ? _bad : _dim);
  }

  // A sum, then TRUE or FALSE stamped under it.
  static void _trueFalse(_Px p, double t, Color ac) {
    const qs = [('3+4=8', false), ('5+2=7', true), ('9-3=5', false), ('6+6=12', true)];
    final (q, ok) = qs[(t / 1.4).floor() % 4];
    p.ctext(q, 32, 9, _white);
    if (t % 1.4 > .7) p.ctext(ok ? 'TRUE' : 'FALSE', 32, 22, ok ? _good : _bad);
  }

  // Four pads light up in a sequence, then it's your turn.
  static void _echo(_Px p, double t, Color ac) {
    const cols = [SynthPalette.green, SynthPalette.magenta, SynthPalette.amber, SynthPalette.cyan];
    const seq = [0, 2, 1, 3, 2, 0];
    final k = (t * 2.5).floor() % (seq.length + 2), on = k < seq.length ? seq[k] : -1;
    const pads = [(18.0, 6.0), (34.0, 6.0), (18.0, 21.0), (34.0, 21.0)];
    for (var i = 0; i < 4; i++) {
      final (x, y) = pads[i];
      p.rect(x, y, 13, 12, i == on ? cols[i] : cols[i].withValues(alpha: .25));
      if (i == on) p.rect(x + 2, y + 2, 4, 3, _white);
    }
    p.ctext(k >= seq.length ? 'YOU' : 'WATCH', 57, 33, _dim);
  }

  // RAUA swaps itself into AURA.
  static void _unscramble(_Px p, double t, Color ac) {
    const word = 'AURA';
    const from = [1, 0, 3, 2];
    final ph = (t % 3) / 3, k = ((ph - .3) * 3).clamp(0.0, 1.0);
    for (var i = 0; i < 4; i++) {
      final x = 8 + (from[i] + (i - from[i]) * k) * 13;
      final y = 14 + math.sin(k * math.pi) * -6 * (i.isOdd ? 1 : -1);
      p.rect(x, y, 11, 12, k >= 1 ? ac : _panel);
      p.text(word[i], x + 4, y + 4, k >= 1 ? const Color(0xFF12052A) : SynthPalette.ice);
    }
    if (ph > .7) p.ctext('NICE', 32, 33, _good);
  }

  // Dots flash for a blink… how many?
  static void _dots(_Px p, double t, Color ac) {
    final round = (t / 2).floor(), ph = t % 2;
    final n = 4 + (_rnd(round.toDouble()) * 6).floor();
    if (ph < .6) {
      for (var i = 0; i < n; i++) {
        p.disc(6 + _rnd(round * 9.0 + i) * 52, 4 + _rnd(round * 7.0 + i * 3) * 24, 1.5, ac);
      }
    } else {
      p.ctext('HOW MANY?', 32, 8, _dim);
      if (ph > 1.2) p.ctext('$n', 32, 20, _white, scale: 2);
    }
  }

  // Two numbers pair up to hit the target.
  static void _sum(_Px p, double t, Color ac) {
    const nums = [3, 8, 5, 2, 7];
    final ph = t % 2.4;
    p.ctext('= 10', 32, 3, _gold);
    for (var i = 0; i < nums.length; i++) {
      final x = 4.0 + i * 12, hit = ph > 1 && (i == 0 || i == 4);
      p.rect(x, 18, 10, 11, hit ? ac : _panel);
      p.ctext('${nums[i]}', x + 5, 21, hit ? _white : SynthPalette.mute);
    }
    if (ph > 1) {
      for (var x = 9.0; x < 57; x += 2) {
        p.rect(x, 32, 1, 1, _gold);
      }
      p.rect(9, 30, 1, 3, _gold);
      p.rect(56, 30, 1, 3, _gold);
    }
  }
}

double _rnd(double n) {
  final x = math.sin(n * 127.1) * 43758.5453;
  return x - x.floorToDouble();
}

/// Tiny drawing helper on the 64×40 grid: hard-edged rects, filled discs and pixel text.
class _Px {
  final Canvas canvas;
  final Paint _paint = Paint()..isAntiAlias = false;
  _Px(this.canvas);

  void rect(num x, num y, num w, num h, Color c) {
    _paint
      ..color = c
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(x.floorToDouble(), y.floorToDouble(), w.floorToDouble(), h.floorToDouble()), _paint);
  }

  void stroke(Rect r, Color c) {
    canvas.drawRect(
      r,
      Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..isAntiAlias = false,
    );
  }

  void disc(double x, double y, double r, Color c) {
    final ri = r.round();
    for (var j = -ri; j <= ri; j++) {
      final w = math.sqrt((ri * ri - j * j).toDouble()).round();
      rect(x - w, y + j, w * 2 + 1, 1, c);
    }
  }

  void text(String s, num x, num y, Color c, {double scale = 1}) =>
      paintPixelText(canvas, s, Offset(x.floorToDouble(), y.floorToDouble()), _paint..color = c, scale: scale);

  void ctext(String s, num cx, num y, Color c, {double scale = 1}) =>
      text(s, (cx - pixelTextWidth(s) * scale / 2).round(), y, c, scale: scale);
}

/// A game's pixel screen with CRT scanlines, sized by its parent.
class GameScreen extends StatelessWidget {
  final String gameId;
  final Color accent;
  final ValueListenable<double> time;
  final double offset;
  final BorderRadius radius;

  const GameScreen({
    super.key,
    required this.gameId,
    required this.accent,
    required this.time,
    this.offset = 0,
    this.radius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: GameScreenPainter(gameId: gameId, accent: accent, time: time, offset: offset),
          foregroundPainter: const ScanlinePainter(),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// CRT scanlines and a soft vignette over a screen.
class ScanlinePainter extends CustomPainter {
  final double opacity;
  const ScanlinePainter({this.opacity = .28});

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = Colors.black.withValues(alpha: opacity);
    for (var y = 0.0; y < size.height; y += 3) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), line);
    }
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: .85,
          colors: [Colors.transparent, Colors.black.withValues(alpha: .5)],
          stops: const [.6, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(ScanlinePainter old) => old.opacity != opacity;
}
