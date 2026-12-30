import 'dart:async';

import 'package:flutter/material.dart';

import '../after_hours/after_hours.dart';
import 'arcade_demo.dart';

/// The screen every Aura Arcade game shares (7 Dec 2026, when the arcade went from 6 games to
/// 16): the BACK / status / BEST bar, the title and live message, the game's own board, then
/// "how to play" before a run, the score after it, and the START / PLAY AGAIN button. A game
/// only builds its board and keeps its own rules. It wears After Hours (ADR 053); the
/// Christmas games have their own frame (xmas_game_shell.dart).
enum ArcadePhase { intro, playing, result }

class ArcadeColors {
  static const bg = AfterHours.page;
  static const surface = Color(0xFF120E1C);
  static const surfaceHigh = Color(0xFF1D1730);
  static const border = Color(0xFF3A3152);
  static const text = AfterHours.ink;
  static const muted = AfterHours.mute;
  static const good = AfterHours.good;
  static const bad = AfterHours.bad;
}

class ArcadeGameShell extends StatelessWidget {
  final String title;
  final String eyebrow;
  final String howTo;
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

  @override
  Widget build(BuildContext context) {
    // A quarter of the screen, ending in the middle of a line: a half line says there is more.
    final line = MediaQuery.textScalerOf(context).scale(14) * 1.45;
    final howToHeight = ((MediaQuery.sizeOf(context).height * .25 / line).floor() + .5) * line;
    return AfterHoursPage(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
        child: Column(
          children: [
            AfterHoursBar(status: phase == ArcadePhase.intro ? eyebrow : status, bestScore: bestScore, onBack: onBack),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AfterHours.title.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              key: const Key('arcade-message'),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(color: AfterHours.mute, fontSize: 15, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: phase == ArcadePhase.intro && demo != null
                  ? Stack(
                      children: [
                        Positioned.fill(child: Center(child: board)),
                        Positioned.fill(child: ArcadeDemoOverlay(demo: demo!, accent: AfterHours.violet)),
                      ],
                    )
                  : Center(child: board),
            ),
            const SizedBox(height: 14),
            if (phase == ArcadePhase.intro) ...[
              const Text('HOW TO PLAY', style: AfterHours.label),
              const SizedBox(height: 6),
              // Scrolls when the text is big, so the board keeps its room.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: howToHeight),
                child: SingleChildScrollView(
                  child: Text(
                    howTo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AfterHours.ink, fontSize: 14, height: 1.45, fontFamily: 'SpaceGrotesk'),
                  ),
                ),
              ),
            ],
            if (phase == ArcadePhase.result) ...[
              const Text('AURA SCORE', style: AfterHours.label),
              Text(
                '$score / 100',
                key: const Key('arcade-score'),
                style: AfterHours.title.copyWith(fontSize: 44, wordSpacing: 8.8),
              ),
              Text(
                resultLine,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AfterHours.mute, fontSize: 14, fontFamily: 'SpaceGrotesk'),
              ),
            ],
            if (phase != ArcadePhase.playing) ...[
              const SizedBox(height: 14),
              AfterHoursButton(
                key: const Key('arcade-start'),
                label: phase == ArcadePhase.result ? 'PLAY AGAIN' : 'START RUN',
                visible: true,
                onTap: onStart,
              ),
            ],
          ],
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
