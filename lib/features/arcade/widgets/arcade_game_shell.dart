import 'dart:async';

import 'package:flutter/material.dart';

import 'arcade_demo.dart';

/// The screen every Aura Arcade game shares (7 Dec 2026, when the arcade went from 6 games to
/// 16): the BACK / status / BEST bar, the title and live message, the game's own board, then
/// "how to play" before a run, the score after it, and the START / PLAY AGAIN button. A game
/// only builds its board and keeps its own rules.
enum ArcadePhase { intro, playing, result }

class ArcadeColors {
  static const bg = Color(0xFF070B18);
  static const surface = Color(0xFF11172B);
  static const surfaceHigh = Color(0xFF18203A);
  static const border = Color(0xFF293455);
  static const text = Color(0xFFF7F8FF);
  static const muted = Color(0xFF9CA8C7);
  static const cyan = Color(0xFF48D7FF);
  static const good = Color(0xFF36DCA2);
  static const bad = Color(0xFFFF6577);
}

class ArcadeGameShell extends StatelessWidget {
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

  const ArcadeGameShell({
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
    color: ArcadeColors.muted,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    fontFamily: 'SpaceGrotesk',
  );

  @override
  Widget build(BuildContext context) {
    final playing = phase == ArcadePhase.playing;
    return Scaffold(
      backgroundColor: ArcadeColors.bg,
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
                  color: ArcadeColors.text,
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
                  color: ArcadeColors.muted,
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
                    color: ArcadeColors.cyan,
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
                    color: ArcadeColors.muted,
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
                    color: ArcadeColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ArcadeColors.border),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'AURA SCORE',
                        style: TextStyle(
                          color: ArcadeColors.cyan,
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
                          color: ArcadeColors.text,
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'ClashDisplay', wordSpacing: 8.8,
                        ),
                      ),
                      Text(
                        resultLine,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: ArcadeColors.muted, fontSize: 13, fontFamily: 'SpaceGrotesk'),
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

/// A countdown for the timed games: [startClock] ticks [secondsLeft] down once a second and
/// calls `onEnd` at zero.
mixin ArcadeClock<T extends StatefulWidget> on State<T> {
  Timer? _clock;
  int secondsLeft = 0;

  void startClock(int seconds, VoidCallback onEnd) {
    _clock?.cancel();
    secondsLeft = seconds;
    _clock = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => secondsLeft = (secondsLeft - 1).clamp(0, seconds));
      if (secondsLeft == 0) {
        t.cancel();
        onEnd();
      }
    });
  }

  /// Takes [seconds] off the clock (a penalty); the run ends on the next tick at zero.
  void loseSeconds(int seconds) => setState(() => secondsLeft = (secondsLeft - seconds).clamp(1, 999));

  void stopClock() => _clock?.cancel();

  String get clockLabel => '0:${secondsLeft.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }
}

/// A big rounded answer button (TRUE / FALSE, MATCH / NO MATCH, the number options).
class ArcadeChoiceButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final double height;

  const ArcadeChoiceButton({super.key, required this.label, required this.color, this.onTap, this.height = 64});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.7), width: 1.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ),
      ),
    );
  }
}
