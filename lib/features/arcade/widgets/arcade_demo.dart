import 'package:flutter/material.dart';

/// A short "how to play" demo over a game's board before a run (client, 18 Dec 2026: "in the
/// games let's put a short demo showing how to play"): a finger shows the gesture, again and
/// again, with a one-line caption, until the player taps START.
///
/// Positions are fractions of the board (0,0 top-left, 1,1 bottom-right), so a demo fits any
/// screen. A game describes its gesture once with [ArcadeDemo]; the shell draws it.
enum ArcadeDemoMove { tap, swipe }

class ArcadeDemoStep {
  final ArcadeDemoMove move;
  final Offset at;

  /// Where a swipe ends; ignored for a tap.
  final Offset to;
  final String caption;

  const ArcadeDemoStep.tap(this.at, this.caption)
      : move = ArcadeDemoMove.tap,
        to = at;

  const ArcadeDemoStep.swipe(this.at, this.to, this.caption) : move = ArcadeDemoMove.swipe;
}

class ArcadeDemo {
  final List<ArcadeDemoStep> steps;
  const ArcadeDemo(this.steps);
}

/// Loops [demo] over its parent (a Stack over the board). It ignores touches, so the board
/// below still works, and stays still when the phone asks for reduced motion (the caption of
/// the first step shows instead).
class ArcadeDemoOverlay extends StatefulWidget {
  final ArcadeDemo demo;
  final Color accent;
  const ArcadeDemoOverlay({super.key, required this.demo, required this.accent});

  @override
  State<ArcadeDemoOverlay> createState() => _ArcadeDemoOverlayState();
}

class _ArcadeDemoOverlayState extends State<ArcadeDemoOverlay> with SingleTickerProviderStateMixin {
  static const _stepLength = Duration(milliseconds: 1600);

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _stepLength * widget.demo.steps.length,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.demo.steps;
    if (steps.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final t = _clock.value * steps.length;
            final i = t.floor().clamp(0, steps.length - 1);
            final step = steps[i];
            final p = t - i; // 0..1 through this step
            // A step: the finger arrives (0–.2), does the move (.2–.65), lifts and fades (.65–1).
            final move = Curves.easeInOutCubic.transform(((p - .2) / .45).clamp(0.0, 1.0));
            final pos = Offset.lerp(step.at, step.to, step.move == ArcadeDemoMove.swipe ? move : 0)!;
            final fade = p < .15 ? p / .15 : (p > .8 ? (1 - p) / .2 : 1.0);
            final pressed = p > .2 && p < .65;
            final ripple = step.move == ArcadeDemoMove.tap ? ((p - .25) / .4).clamp(0.0, 1.0) : 0.0;
            final at = Offset(pos.dx * box.maxWidth, pos.dy * box.maxHeight);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (step.move == ArcadeDemoMove.swipe && pressed)
                  CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: _TrailPainter(
                      from: Offset(step.at.dx * box.maxWidth, step.at.dy * box.maxHeight),
                      to: at,
                      color: widget.accent,
                    ),
                  ),
                if (ripple > 0 && ripple < 1)
                  Positioned(
                    left: at.dx - 36 * ripple,
                    top: at.dy - 36 * ripple,
                    child: Container(
                      width: 72 * ripple,
                      height: 72 * ripple,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: widget.accent.withValues(alpha: 1 - ripple), width: 3),
                      ),
                    ),
                  ),
                Positioned(
                  left: at.dx - 14,
                  top: at.dy - 6,
                  child: Opacity(
                    opacity: fade.clamp(0.0, 1.0),
                    child: AnimatedScale(
                      scale: pressed ? .86 : 1,
                      duration: const Duration(milliseconds: 120),
                      child: const Text('👆', key: Key('arcade-demo-finger'), style: TextStyle(fontSize: 40)),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: widget.accent.withValues(alpha: .6)),
                      ),
                      child: Text(
                        step.caption,
                        key: const Key('arcade-demo-caption'),
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'SpaceGrotesk'),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TrailPainter extends CustomPainter {
  final Offset from, to;
  final Color color;
  _TrailPainter({required this.from, required this.to, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(from, to, paint);
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.from != from || old.to != to || old.color != color;
}
