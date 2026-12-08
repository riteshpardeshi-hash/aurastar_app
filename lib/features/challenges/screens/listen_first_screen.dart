import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../core/services/video_cache_service.dart';
import '../../../core/utils/video_diag.dart';
import '../models/challenge_type.dart';
import 'camera_screen.dart';

/// Step 2 of a Voice or Performance challenge (backend ADR 171): the reference
/// plays with sound, as many times as the player likes, with the lyrics hidden.
/// "Let's record" stops it for good and opens the camera, where nothing plays,
/// so the microphone hears only the player.
class ListenFirstScreen extends StatefulWidget {
  const ListenFirstScreen({
    super.key,
    required this.challengeTitle,
    required this.challengeId,
    required this.referenceVideoUrl,
    required this.spec,
    this.controllerBuilder,
  });

  final String challengeTitle;
  final String challengeId;
  final String referenceVideoUrl;
  final ChallengeSpec spec;

  /// Tests inject a fake player; the app builds a real one.
  final Future<VideoPlayerController> Function(String url)? controllerBuilder;

  @override
  State<ListenFirstScreen> createState() => _ListenFirstScreenState();
}

class _ListenFirstScreenState extends State<ListenFirstScreen> {
  VideoPlayerController? _ctrl;
  bool _failed = false;
  bool _heardItAll = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _load();
  }

  Future<VideoPlayerController> _build(String url) async {
    final cachedPath = await VideoCacheService.ensureCached(url);
    final options = VideoPlayerOptions(mixWithOthers: true);
    return cachedPath != null
        ? VideoPlayerController.file(
          File(cachedPath),
          videoPlayerOptions: options,
        )
        : VideoPlayerController.networkUrl(
          Uri.parse(url),
          videoPlayerOptions: options,
        );
  }

  Future<void> _load() async {
    if (widget.referenceVideoUrl.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    VideoPlayerController? ctrl;
    try {
      ctrl = await (widget.controllerBuilder ?? _build)(
        widget.referenceVideoUrl,
      );
      await ctrl.initialize();
    } catch (e) {
      describeVideoFailure(
        e,
        where: 'ListenFirst',
        url: widget.referenceVideoUrl,
        fromCache: false,
        playerError: ctrl?.value.errorDescription,
      );
      ctrl?.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) {
      ctrl.dispose();
      return;
    }
    await ctrl.setLooping(false);
    await ctrl.setVolume(1.0);
    ctrl.addListener(_onTick);
    setState(() => _ctrl = ctrl);
    ctrl.play();
  }

  void _onTick() {
    final v = _ctrl?.value;
    if (v == null || !v.isInitialized || _heardItAll) return;
    if (v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 300)) {
      setState(() => _heardItAll = true);
    }
  }

  void _replay() {
    final c = _ctrl;
    if (c == null) return;
    c.seekTo(Duration.zero);
    c.play();
  }

  void _togglePlay() {
    final c = _ctrl;
    if (c == null) return;
    c.value.isPlaying ? c.pause() : c.play();
  }

  Future<void> _record() async {
    if (_leaving) return;
    _leaving = true;
    final c = _ctrl;
    // How long the take should run: the reference's own length, else the
    // server's measurement of it.
    final length =
        (c != null && c.value.duration > Duration.zero)
            ? c.value.duration
            : widget.spec.referenceSeconds != null
            ? Duration(
              milliseconds: (widget.spec.referenceSeconds! * 1000).round(),
            )
            : null;
    // Silence it completely before the camera opens its microphone.
    await c?.pause();
    await c?.setVolume(0);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder:
            (_) => CameraScreen(
              challengeTitle: widget.challengeTitle,
              challengeId: widget.challengeId,
              referenceVideoUrl: widget.referenceVideoUrl,
              spec: widget.spec,
              referenceLength: length,
            ),
      ),
    );
  }

  @override
  void dispose() {
    _ctrl?.removeListener(_onTick);
    _ctrl?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final ctrl = _ctrl;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (ctrl != null)
            GestureDetector(
              key: const Key('listen-video'),
              onTap: _togglePlay,
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: ctrl.value.size.width,
                  height: ctrl.value.size.height,
                  child: VideoPlayer(ctrl),
                ),
              ),
            )
          else if (!_failed)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFF7B2CBF)),
            ),
          if (_failed)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  "The song couldn't play on this device. You can still record.",
                  key: Key('listen-failed'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            ),
          // Pinned to the top (a plain child of the StackFit.expand Stack was
          // stretched to full height, centring the buttons).
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    _RoundGlassButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.pop(context),
                    ),
                    const Spacer(),
                    const _GlassChip(text: '🔊 Sound on'),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                16,
                40,
                16,
                MediaQuery.of(context).padding.bottom + 16,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.88),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${spec.type.emoji} ${widget.challengeTitle}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (ctrl != null)
                    ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: ctrl,
                      builder: (_, v, __) {
                        final total = v.duration.inMilliseconds;
                        final frac =
                            total > 0
                                ? (v.position.inMilliseconds / total).clamp(
                                  0.0,
                                  1.0,
                                )
                                : 0.0;
                        return Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 4,
                                  color: Colors.white,
                                  backgroundColor: Colors.white24,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _fmt(v.position),
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 11,
                                    ),
                                  ),
                                  Text(
                                    _fmt(v.duration),
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 10),
                  Text(
                    spec.type == ChallengeType.performance
                        ? '🙈 The ${spec.wordsLabel} show when you record. Learn the moves too, the music stays off while you film.'
                        : '🙈 The ${spec.wordsLabel} show when you record. Just vibe and listen for now.',
                    key: const Key('listen-hint'),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _PillButton(
                        key: const Key('listen-replay'),
                        label: '↺ Replay',
                        glass: true,
                        onTap: ctrl == null ? null : _replay,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PillButton(
                          key: const Key('listen-record'),
                          label: "🎙 Let's record",
                          pulse: _heardItAll,
                          onTap: _record,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundGlassButton extends StatelessWidget {
  const _RoundGlassButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    ),
  );
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _PillButton extends StatefulWidget {
  const _PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.glass = false,
    this.pulse = false,
  });
  final String label;
  final VoidCallback? onTap;
  final bool glass;
  final bool pulse;

  @override
  State<_PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<_PillButton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didUpdateWidget(covariant _PillButton old) {
    super.didUpdateWidget(old);
    if (widget.pulse && !_pulse.isAnimating) _pulse.repeat(reverse: true);
    if (!widget.pulse && _pulse.isAnimating) _pulse.stop();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: widget.onTap,
    child: AnimatedBuilder(
      animation: _pulse,
      builder:
          (_, child) => Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  widget.glass
                      ? Colors.white.withValues(alpha: 0.14)
                      : Colors.white,
              borderRadius: BorderRadius.circular(999),
              boxShadow:
                  widget.pulse
                      ? [
                        BoxShadow(
                          color: Colors.white.withValues(
                            alpha: 0.25 * _pulse.value,
                          ),
                          spreadRadius: 6 * _pulse.value,
                        ),
                      ]
                      : null,
            ),
            child: child,
          ),
      child: Text(
        widget.label,
        style: TextStyle(
          color: widget.glass ? Colors.white : const Color(0xFF111111),
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}
