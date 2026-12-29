import 'dart:math';

import 'package:flutter/material.dart';

import '../../arcade_scoring.dart';
import '../../widgets/arcade_demo.dart';
import '../../widgets/arcade_game_shell.dart';
import '../sports/sports_common.dart';
import 'xmas_common.dart';
import 'xmas_game_shell.dart';

/// Gift Catch (Christmas, 18 Dec 2026): drag Santa's sack along the bottom to catch falling
/// gifts for 30 seconds. A gift is +2, a gold gift +6, a lump of coal −5 (points never go below
/// 0). About 60% gifts, 11% gold and 29% coal, falling a little faster as the run goes on.
///
/// Blind play doesn't pay: coal is common enough that sweeping the sack non-stop nets little,
/// and a sack that sits still for two seconds gets half the coal dropped right on it.
class GiftCatchGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const GiftCatchGame({super.key, required this.bestScore, required this.onBack, required this.onFinish, this.random});

  @override
  State<GiftCatchGame> createState() => GiftCatchGameState();
}

enum _Kind { gift, gold, coal }

class _Drop {
  double x, y, rot;
  final double v, vr;
  final _Kind kind;
  final Color box;
  _Drop(this.x, this.y, this.v, this.rot, this.vr, this.kind, this.box);
}

class GiftCatchGameState extends State<GiftCatchGame> with SingleTickerProviderStateMixin, WemeTicker {
  static const id = 'gift-catch';
  static const _length = 30.0;
  static const _accent = Color(0xFFE0314B);
  static const _reach = 40.0; // half the sack's catching width, board units
  static const _boxes = [XmasColors.red, XmasColors.green, XmasColors.blue, Color(0xFFB07CFF)];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  double _left = _length, _spawn = 0, _still = 0;
  double _sx = VBoard.width / 2; // the sack's centre, board units
  int _points = 0, _gifts = 0, _gold = 0, _coal = 0;
  String _message = 'Catch the gifts, dodge the coal';
  final List<_Drop> _drops = [];
  final List<WemeFloat> _floats = [];
  VBoard _vb = VBoard(Size.zero);

  double get _sackY => _vb.height - 92;

  /// What is falling, in board units (390 wide), for tests that play it with their eyes open.
  @visibleForTesting
  List<({double x, double y, bool coal})> get drops => [for (final d in _drops) (x: d.x, y: d.y, coal: d.kind == _Kind.coal)];

  /// Where the sack catches: its height on the board, in board units.
  @visibleForTesting
  double get sackY => _sackY;

  void _start() {
    setState(() {
      _phase = ArcadePhase.playing;
      _left = _length;
      _spawn = .4;
      _still = 0;
      _sx = VBoard.width / 2;
      _points = _gifts = _gold = _coal = 0;
      _message = 'Lock in 🎁';
      _drops.clear();
      _floats.clear();
    });
    startTicker();
  }

  void _finish() {
    stopTicker();
    setState(() {
      _phase = ArcadePhase.result;
      _drops.clear();
      _message = _points >= 50 ? 'Sack full. Certified W 🎅' : 'Time! Santa says run it back';
    });
    widget.onFinish(arcadeAura(id, _points));
  }

  void _spawnDrop() {
    final r = _rng.nextDouble();
    final kind = r < .6 ? _Kind.gift : (r < .71 ? _Kind.gold : _Kind.coal);
    var x = 30 + _rng.nextDouble() * (VBoard.width - 60);
    // A lazy sack gets coal dropped right on it.
    if (kind == _Kind.coal && _still > 2 && _rng.nextBool()) x = _sx;
    final run = _length - _left;
    _drops.add(_Drop(x, -30, 190 + _rng.nextDouble() * 70 + run * 4, _rng.nextDouble() * 6, _rng.nextDouble() * 3 - 1.5, kind,
        _boxes[_rng.nextInt(_boxes.length)]));
  }

  @override
  void onTick(double dt) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    _left -= dt;
    if (_left <= 0) return _finish();
    _still += dt;
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = .5 - (_length - _left) * .0045; // .5 s → about .36 s
      _spawnDrop();
    }
    final y = _sackY;
    for (final d in _drops) {
      d.y += d.v * dt;
      d.rot += d.vr * dt;
    }
    _drops.removeWhere((d) {
      if (d.y > y - 22 && d.y < y + 22 && (d.x - _sx).abs() < _reach) {
        _catch(d);
        return true;
      }
      return d.y > _vb.height + 30;
    });
    ageFloats(_floats, dt);
    setState(() {});
  }

  void _catch(_Drop d) {
    final before = _points;
    final at = Offset(d.x, _sackY - 30);
    switch (d.kind) {
      case _Kind.gift:
        _points += 2;
        _gifts++;
        _floats.add(WemeFloat('+2', at, XmasColors.green));
        _message = arcadeChangeLabel('Gift!', id, before, _points);
      case _Kind.gold:
        _points += 6;
        _gold++;
        _floats.add(WemeFloat('+6', at, XmasColors.gold));
        _message = arcadeChangeLabel('Gold gift, W', id, before, _points);
      case _Kind.coal:
        _points = max(0, _points - 5);
        _coal++;
        _floats.add(WemeFloat('COAL', at, const Color(0xFFFF6577)));
        _message = arcadeChangeLabel('Coal. Naughty list', id, before, _points);
    }
  }

  void _moveTo(Offset p) {
    if (_phase != ArcadePhase.playing || !_vb.ready) return;
    final x = _vb.toV(p).dx.clamp(_reach + 6, VBoard.width - _reach - 6);
    if ((x - _sx).abs() > .5) _still = 0;
    _sx = x;
  }

  @override
  Widget build(BuildContext context) {
    final score = arcadeAura(id, _points);
    return XmasGameShell(
      demo: const ArcadeDemo([
        ArcadeDemoStep.swipe(Offset(.3, .86), Offset(.7, .86), 'Drag the sack'),
        ArcadeDemoStep.swipe(Offset(.7, .86), Offset(.4, .86), 'Dodge the coal'),
      ]),
      title: 'Gift Catch',
      eyebrow: 'XMAS · CATCH',
      howTo:
          'Drag the sack to catch falling gifts. Gift +2, gold gift +6, coal −5. Stay on the move: a lazy sack gets coal. 30 seconds, no cap.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: '${clockLabel(_left)}  ·  $score',
      message: _message,
      score: score,
      resultLine: '$_gifts gifts · $_gold gold · $_coal coal',
      onBack: widget.onBack,
      onStart: _start,
      board: SportsBoard(
        edge: Colors.transparent,
        boardKey: const Key('gift-catch-board'),
        onSize: (s) => _vb = VBoard(s),
        onDown: _moveTo,
        onMove: _moveTo,
        painter: _GiftPainter(this),
      ),
    );
  }
}

class _GiftPainter extends VBoardPainter {
  final GiftCatchGameState s;
  _GiftPainter(this.s);

  @override
  void paintBoard(Canvas canvas, double w, double h) {
    paintNightSky(canvas, Size(w, h));
    canvas.drawCircle(Offset(w * .8, h * .12), 30, Paint()..color = const Color(0xFFFFF3C4));
    paintSnowDots(canvas, Size(w, h), s.clock);
    paintSnowGround(canvas, w, h - 50, h);
    for (final d in s._drops) {
      final at = Offset(d.x, d.y);
      switch (d.kind) {
        case _Kind.gift:
          paintGift(canvas, at, 38, box: d.box, rot: d.rot * .2);
        case _Kind.gold:
          paintGoldGift(canvas, at, 40, rot: d.rot * .2, t: s.clock);
        case _Kind.coal:
          paintCoal(canvas, at, 36, rot: d.rot);
      }
    }
    paintSack(canvas, Offset(s._sx, h - 102), 96);
    paintFloats(canvas, s._floats);
  }
}
