import 'dart:async';

import 'package:flutter/material.dart';

/// Voice challenges (backend ADR 171, design option A): big lyrics over the
/// dimmed camera, the current line lit and centred, scrolling by itself.
/// Tapping anywhere on it moves on a line, for people who sing faster.
class LyricsTeleprompter extends StatefulWidget {
  const LyricsTeleprompter({
    super.key,
    required this.lines,
    required this.current,
    this.onNext,
  });

  final List<String> lines;
  final int current;
  final VoidCallback? onNext;

  @override
  State<LyricsTeleprompter> createState() => _LyricsTeleprompterState();
}

class _LyricsTeleprompterState extends State<LyricsTeleprompter> {
  final _keys = <GlobalKey>[];
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _keys.addAll(List.generate(widget.lines.length, (_) => GlobalKey()));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _centre(animate: false),
    );
  }

  @override
  void didUpdateWidget(covariant LyricsTeleprompter old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centre());
    }
  }

  void _centre({bool animate = true}) {
    if (!mounted || widget.current >= _keys.length) return;
    final ctx = _keys[widget.current].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.4,
      duration: animate ? const Duration(milliseconds: 450) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('lyrics-teleprompter'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onNext,
      child: ShaderMask(
        shaderCallback:
            (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0, 0.2, 0.72, 1],
            ).createShader(r),
        blendMode: BlendMode.dstIn,
        child: ListView.builder(
          controller: _scroll,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 160),
          itemCount: widget.lines.length,
          itemBuilder: (_, i) {
            final on = i == widget.current;
            return Padding(
              key: _keys[i],
              padding: const EdgeInsets.only(bottom: 18),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 250),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: on ? 1 : 0.32),
                  fontSize: on ? 27 : 23,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  shadows: const [
                    Shadow(blurRadius: 14, color: Colors.black54),
                  ],
                ),
                child: Text(
                  widget.lines[i],
                  key: on ? const Key('lyrics-current') : null,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Performance challenges: a glass strip with the line to sing now and the next
/// one, so the camera (and the moves) stay in view.
class LyricsStrip extends StatelessWidget {
  const LyricsStrip({
    super.key,
    required this.lines,
    required this.current,
    this.onNext,
  });

  final List<String> lines;
  final int current;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final now = lines[current.clamp(0, lines.length - 1)];
    final next = current + 1 < lines.length ? lines[current + 1] : null;
    return GestureDetector(
      key: const Key('lyrics-strip'),
      onTap: onNext,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              now,
              key: const Key('lyrics-current'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              next == null ? 'Last line 🔥' : 'Next: $next',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Performance challenges: four dots flashing on the song's beat, so the moves
/// keep time while no music plays (the tempo is measured on the server).
class BeatLight extends StatefulWidget {
  const BeatLight({super.key, required this.bpm, required this.running});

  final int bpm;
  final bool running;

  @override
  State<BeatLight> createState() => _BeatLightState();
}

class _BeatLightState extends State<BeatLight> {
  Timer? _timer;
  int _beat = 0;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant BeatLight old) {
    super.didUpdateWidget(old);
    if (old.running != widget.running || old.bpm != widget.bpm) _sync();
  }

  void _sync() {
    _timer?.cancel();
    _timer = null;
    if (!widget.running || widget.bpm <= 0) return;
    _beat = 0;
    _timer = Timer.periodic(
      Duration(milliseconds: (60000 / widget.bpm).round()),
      (_) {
        if (mounted) setState(() => _beat = (_beat + 1) % 4);
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('beat-light'),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(4, (i) {
        final on = widget.running && i == _beat;
        return Container(
          width: 9,
          height: 9,
          margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? const Color(0xFFF5C451) : Colors.white30,
          ),
        );
      }),
    ),
  );
}
