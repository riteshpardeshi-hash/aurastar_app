import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/arcade_game_shell.dart';
import '../arcade_scoring.dart';

/// Echo Sequence: four pads light up in a sequence; tap them back in the same order. Each
/// round adds one more step. One slip ends the run. A round of n steps scores n × 10.
class EchoSequenceGame extends StatefulWidget {
  final int bestScore;
  final VoidCallback onBack;
  final void Function(int score) onFinish;
  final Random? random;

  const EchoSequenceGame({
    super.key,
    required this.bestScore,
    required this.onBack,
    required this.onFinish,
    this.random,
  });

  @override
  State<EchoSequenceGame> createState() => _EchoSequenceGameState();
}

class _EchoSequenceGameState extends State<EchoSequenceGame> {
  static const _accent = Color(0xFF36DCA2);
  static const _pads = [Color(0xFF8C6CFF), Color(0xFF48D7FF), Color(0xFFFF62B7), Color(0xFFFFCE67)];

  late final Random _rng = widget.random ?? Random();
  ArcadePhase _phase = ArcadePhase.intro;
  final List<int> _sequence = [];
  int _input = 0;
  int? _lit;
  bool _showing = false;
  int _score = 0;
  int _token = 0; // bumps on every start, so an old playback stops
  String _message = 'Watch, then repeat';

  int get _cleared => max(0, _sequence.length - 1 - 2);

  void _start() {
    _token++;
    setState(() {
      _phase = ArcadePhase.playing;
      _sequence
        ..clear()
        ..addAll([for (var i = 0; i < 3; i++) _rng.nextInt(4)]);
      _score = 0;
    });
    _play();
  }

  Future<void> _play() async {
    final token = _token;
    setState(() {
      _showing = true;
      _input = 0;
      _lit = null;
      _message = 'Watch…';
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final onMs = max(260, 520 - _sequence.length * 20);
    for (final pad in List.of(_sequence)) {
      if (!mounted || token != _token) return;
      setState(() => _lit = pad);
      await Future<void>.delayed(Duration(milliseconds: onMs));
      if (!mounted || token != _token) return;
      setState(() => _lit = null);
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }
    if (!mounted || token != _token) return;
    setState(() {
      _showing = false;
      _message = 'Your turn: ${_sequence.length} steps';
    });
  }

  void _tap(int pad) {
    if (_phase != ArcadePhase.playing || _showing) return;
    if (pad != _sequence[_input]) {
      setState(() {
        _phase = ArcadePhase.result;
        _message = 'Wrong pad';
        _lit = null;
      });
      widget.onFinish(arcadeAura('echo-sequence', _score));
      return;
    }
    _input++;
    _flash(pad);
    if (_input < _sequence.length) return;
    setState(() {
      final before = _score;
      _score += _sequence.length * 10;
      _message = arcadeChangeLabel('Nice!', 'echo-sequence', before, _score);
      _sequence.add(_rng.nextInt(4));
      _showing = true;
    });
    final token = _token;
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted && token == _token) _play();
    });
  }

  void _flash(int pad) {
    setState(() => _lit = pad);
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (mounted && _lit == pad && !_showing) setState(() => _lit = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ArcadeGameShell(
      title: 'Echo Sequence',
      eyebrow: 'MEMORY',
      howTo: 'Watch the pads light up, then tap them in the same order. One more step each round. One slip ends it.',
      accent: _accent,
      bestScore: widget.bestScore,
      phase: _phase,
      status: 'LENGTH ${_sequence.length}',
      message: _message,
      score: arcadeAura('echo-sequence', _score),
      resultLine: '$_cleared sequences cleared',
      onBack: widget.onBack,
      onStart: _start,
      board: LayoutBuilder(
        builder: (context, box) {
          final side = min(box.maxWidth, box.maxHeight).clamp(0.0, 320.0);
          return SizedBox(
            width: side,
            height: side,
            child: GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 4; i++)
                  GestureDetector(
                    key: Key('echo-pad-$i'),
                    onTapDown: (_) => _tap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 90),
                      decoration: BoxDecoration(
                        color: _lit == i ? _pads[i] : _pads[i].withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: _pads[i].withValues(alpha: 0.6), width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
