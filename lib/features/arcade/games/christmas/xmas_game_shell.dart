import 'package:flutter/material.dart';

import '../../widgets/arcade_demo.dart';
import '../../widgets/arcade_game_shell.dart' show ArcadePhase;

/// The frame of the Christmas games: the arcade's look before After Hours (ADR 053), which the
/// client asked them to keep. Same parts as [ArcadeGameShell], in the game's own colour.
class XmasGameShell extends StatelessWidget {
  final String title;
  final String eyebrow;
  final String howTo;
  final Color accent;
  final int bestScore;
  final ArcadePhase phase;

  /// Top-centre while playing ("0:23", "ROUND 3 / 8").
  final String status;
  final String message;
  final Widget board;

  /// The run's score out of 100 (the Aura it is worth, see arcade_scoring.dart).
  final int score;

  /// One line under the score ("12 correct, 2 misses").
  final String resultLine;
  final VoidCallback onBack;
  final VoidCallback onStart;

  /// A finger showing the gesture over the board before a run (see arcade_demo.dart).
  final ArcadeDemo? demo;

  const XmasGameShell({
    super.key,
    required this.title,
    required this.eyebrow,
    required this.howTo,
    required this.accent,
    required this.bestScore,
    required this.phase,
    required this.status,
    required this.message,
    required this.board,
    required this.score,
    required this.resultLine,
    required this.onBack,
    required this.onStart,
    this.demo,
  });

  static const _label = TextStyle(
    color: _Colors.muted,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    fontFamily: 'SpaceGrotesk',
  );

  @override
  Widget build(BuildContext context) {
    final playing = phase == ArcadePhase.playing;
    return Scaffold(
      backgroundColor: _Colors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    key: const Key('arcade-back'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onBack,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text('BACK', style: _label),
                    ),
                  ),
                  Text(
                    phase == ArcadePhase.intro ? eyebrow : status,
                    style: _label.copyWith(color: accent, fontWeight: FontWeight.w900),
                  ),
                  Text('BEST $bestScore', style: _label),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _Colors.text,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'ClashDisplay',
                  wordSpacing: 6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                key: const Key('arcade-message'),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  color: _Colors.muted,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'SpaceGrotesk',
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: phase == ArcadePhase.intro && demo != null
                    ? Stack(
                        children: [
                          Positioned.fill(child: Center(child: board)),
                          Positioned.fill(child: ArcadeDemoOverlay(demo: demo!, accent: accent)),
                        ],
                      )
                    : Center(child: board),
              ),
              const SizedBox(height: 14),
              if (phase == ArcadePhase.intro) ...[
                const Text(
                  'HOW TO PLAY',
                  style: TextStyle(
                    color: _Colors.cyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  howTo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _Colors.muted,
                    fontSize: 14,
                    height: 1.45,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
              ],
              if (phase == ArcadePhase.result)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _Colors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _Colors.border),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'AURA SCORE',
                        style: TextStyle(
                          color: _Colors.cyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.7,
                          fontFamily: 'SpaceGrotesk',
                        ),
                      ),
                      Text(
                        '$score / 100',
                        key: const Key('arcade-score'),
                        style: const TextStyle(
                          color: _Colors.text,
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'ClashDisplay', wordSpacing: 8.8,
                        ),
                      ),
                      Text(
                        resultLine,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _Colors.muted, fontSize: 13, fontFamily: 'SpaceGrotesk'),
                      ),
                    ],
                  ),
                ),
              if (!playing) ...[
                const SizedBox(height: 14),
                Material(
                  color: accent,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    key: const Key('arcade-start'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: onStart,
                    child: SizedBox(
                      height: 56,
                      width: double.infinity,
                      child: Center(
                        child: Text(
                          phase == ArcadePhase.result ? 'PLAY AGAIN' : 'START RUN',
                          style: const TextStyle(
                            color: Color(0xFF0B0718),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            fontFamily: 'SpaceGrotesk',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Colors {
  static const bg = Color(0xFF070B18);
  static const surface = Color(0xFF11172B);
  static const border = Color(0xFF293455);
  static const text = Color(0xFFF7F8FF);
  static const muted = Color(0xFF9CA8C7);
  static const cyan = Color(0xFF48D7FF);
}
