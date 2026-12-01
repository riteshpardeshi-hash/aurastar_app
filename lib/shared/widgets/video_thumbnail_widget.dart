import 'dart:async';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../../core/services/challenge_analytics_service.dart';
import '../../core/utils/asset_cache_key.dart';
import 'impression_tracker.dart';

/// Shared in-memory cache of extracted JPEG bytes, keyed by [assetCacheKey] of
/// the video URL (NOT the raw URL — the backend re-signs presigned URLs on
/// every read, so the raw string changes constantly for the same clip).
/// Accessible by dashboard's private widget so the two never re-extract the
/// same video.
final Map<String, Uint8List> videoThumbnailCache = {};

/// Disk copy of frames extracted from videos that have no backend thumbnail.
/// Extracting a frame downloads the *whole* video, so without this every app start
/// downloaded every such video again. Keyed like [videoThumbnailCache]; any storage
/// error is a miss (tests and odd devices have no cache directory), never a failure.
class ExtractedThumbnailStore {
  ExtractedThumbnailStore._();

  static String _key(String key) => 'video-frame:$key';

  /// Swappable in tests (no cache directory there); defaults to the app's disk cache.
  @visibleForTesting
  static Future<Uint8List?> Function(String key) reader = (key) async {
    final hit = await DefaultCacheManager().getFileFromCache(_key(key));
    return hit == null ? null : await hit.file.readAsBytes();
  };

  @visibleForTesting
  static Future<void> Function(String key, Uint8List bytes) writer = (key, bytes) =>
      DefaultCacheManager().putFile(_key(key), bytes,
          key: _key(key), fileExtension: 'jpg', maxAge: const Duration(days: 60));

  static Future<Uint8List?> read(String key) async {
    try {
      return await reader(key).timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, Uint8List bytes) async {
    try {
      await writer(key, bytes);
    } catch (_) {}
  }
}

/// `video_thumbnail` has no partial/byte-range fetch — extracting a frame
/// always downloads the whole clip first. A screen with several thumbnails
/// in view (e.g. Home's hero + brand videos + trending rows) used to fire
/// all of those full-video downloads at once, so on a slow/throttled
/// connection every single thumbnail crawled together instead of the
/// visible ones finishing quickly one after another. Capping how many can
/// run at once lets the front of the queue actually complete.
class _ThumbnailExtractionGate {
  _ThumbnailExtractionGate._();

  static const _maxConcurrent = 3;
  static int _active = 0;
  static final List<Completer<void>> _waiting = [];

  static Future<T> run<T>(Future<T> Function() task) async {
    if (_active >= _maxConcurrent) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _active++;
    try {
      return await task();
    } finally {
      _active--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }
}

class VideoThumbnailWidget extends StatefulWidget {
  final String videoUrl;

  /// Pre-generated thumbnail URL from the backend. When non-null the widget
  /// loads it via [CachedNetworkImage] (disk-cached, keyed on the unsigned
  /// URL) instead of extracting a frame from the whole video.
  final String? thumbnailUrl;

  final BoxFit fit;

  /// Horizontally flips the rendered frame. Set for a front-camera Android
  /// take (see ADR 026 / VideosService.isMirroredVideo) whose stored file is
  /// un-mirrored, so the extracted/backend thumbnail needs the same flip
  /// PreviewScreen applies to match what the user saw while recording.
  final bool mirrored;

  /// When set, this thumbnail is a challenge card: it reports a challenge
  /// **impression** (backend ADR 090) each time it becomes ≥50% visible, and
  /// again after scrolling fully off-screen — so a challenge seen anywhere in
  /// the app counts, every time. Leave null for non-challenge thumbnails
  /// (user submission videos, etc.).
  final String? impressionChallengeId;

  /// The video's own `processingStatus` from the backend, when the caller has
  /// it (e.g. the "My Videos" grid, fed from `GET /profile/videos`). When
  /// this is `"failed"` — backend ADR 099: a video whose async processing
  /// pipeline never completed and was swept to a terminal failure state — the
  /// raw video is presumed gone (that's exactly the case the sweep exists
  /// for) and this widget skips straight to an "unavailable" placeholder
  /// instead of spending up to 30s trying to extract a frame from a URL
  /// that's almost certainly dead. Leave null for feed/challenge thumbnails
  /// that don't carry this field.
  final String? processingStatus;

  const VideoThumbnailWidget({
    super.key,
    required this.videoUrl,
    this.thumbnailUrl,
    this.fit = BoxFit.cover,
    this.mirrored = false,
    this.impressionChallengeId,
    this.processingStatus,
  });

  @override
  State<VideoThumbnailWidget> createState() => _VideoThumbnailWidgetState();
}

class _VideoThumbnailWidgetState extends State<VideoThumbnailWidget> {
  Uint8List? _bytes;
  bool _loading = true;
  bool _useNetwork = false;
  bool _processingFailed = false;

  static const _gradient = BoxDecoration(
    gradient: LinearGradient(
      colors: [Color(0xFF1A0533), Color(0xFF2D1B69)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(VideoThumbnailWidget old) {
    super.didUpdateWidget(old);
    // Compare by the stable (unsigned) key: list screens re-fetch in the
    // background (SWR, ADR 007) and hand every card a freshly re-signed
    // thumbnailUrl/videoUrl. That's the same image — reloading it would
    // flash every visible thumbnail back to the shimmer and re-download on
    // every screen revisit. Only reload when the underlying object changed.
    final urlChanged =
        assetCacheKey(old.videoUrl) != assetCacheKey(widget.videoUrl) ||
            assetCacheKey(old.thumbnailUrl ?? '') !=
                assetCacheKey(widget.thumbnailUrl ?? '') ||
            old.processingStatus != widget.processingStatus;
    if (urlChanged) {
      setState(() {
        _loading = true;
        _bytes = null;
        _useNetwork = false;
        _processingFailed = false;
      });
      _load();
    }
  }

  Future<void> _load() async {
    // Fast path — use stored thumbnail URL (Image.network is instant)
    if (widget.thumbnailUrl != null && widget.thumbnailUrl!.isNotEmpty) {
      if (mounted) setState(() { _useNetwork = true; _loading = false; });
      return;
    }

    if (widget.videoUrl.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    // A video the backend has given up on (ADR 099) has no thumbnail and, in
    // practice, no reliably fetchable raw video either — don't spend up to
    // 30s discovering that via a failed extraction; go straight to the
    // distinct "unavailable" placeholder.
    if (widget.processingStatus == 'failed') {
      if (mounted) setState(() { _loading = false; _processingFailed = true; });
      return;
    }

    // In-memory cache hit (keyed by the stable, unsigned URL)
    final key = assetCacheKey(widget.videoUrl);
    if (videoThumbnailCache.containsKey(key)) {
      if (mounted) {
        setState(() {
          _bytes = videoThumbnailCache[key];
          _loading = false;
        });
      }
      return;
    }

    // HLS manifests (.m3u8) can't be frame-extracted by video_thumbnail — it
    // expects a direct video file. Skip straight to the fallback icon instead
    // of wasting a 12s timeout per card.
    if (_isHlsUrl(widget.videoUrl)) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    // Slow path — extract frame from video (downloads the file). The
    // video_thumbnail plugin has no partial/byte-range fetch, so it always
    // pulls the whole clip before it can decode a frame; 12s was too tight
    // for a several-MB submission on a real mobile connection and was the
    // main cause of thumbnails silently falling back to the placeholder.
    try {
      final data = await _extract(widget.videoUrl);
      if (mounted) setState(() { _bytes = data; _loading = false; });
    } catch (e, st) {
      debugPrint('[VideoThumbnail] FAILED for ${widget.videoUrl}: $e');
      debugPrint('$st');
      if (mounted) setState(() => _loading = false);
    }
  }

  // A grid that repeats a small pool of videos (e.g. Dashboard's endless
  // "More Challenges" grid, which cycles the same ~20 docs) can mount many
  // widget instances for the exact same URL before any of them finishes —
  // sharing one in-flight extraction keeps that from downloading the same
  // clip N times over and eating N of the gate's limited concurrent slots.
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  static Future<Uint8List?> _extract(String url) {
    // Dedupe and cache by the stable key; fetch with the full signed [url].
    final key = assetCacheKey(url);
    return _inFlight.putIfAbsent(key, () async {
      try {
        final saved = await ExtractedThumbnailStore.read(key);
        if (saved != null && saved.isNotEmpty) {
          videoThumbnailCache[key] = saved;
          return saved;
        }
        final data = await _ThumbnailExtractionGate.run(
          () => VideoThumbnail.thumbnailData(
            video: url,
            imageFormat: ImageFormat.JPEG,
            maxWidth: 480,
            quality: 75,
            timeMs: 500,
          ).timeout(const Duration(seconds: 30)),
        );
        debugPrint('[VideoThumbnail] $key -> ${data == null ? "null (no frame extracted)" : "${data.length} bytes"}');
        if (data != null) {
          videoThumbnailCache[key] = data;
          unawaited(ExtractedThumbnailStore.write(key, data));
        }
        return data;
      } finally {
        _inFlight.remove(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = _content(context);
    final id = widget.impressionChallengeId;
    if (id == null || id.isEmpty) return content;
    return ImpressionTracker(
      detectorKey: ValueKey('imp-thumb-$id'),
      onImpression: () => ChallengeAnalyticsService().recordImpression(id),
      child: content,
    );
  }

  Widget _content(BuildContext context) {
    if (_loading) return const VideoThumbnailSkeleton();

    if (_processingFailed) return _unavailable();

    if (_useNetwork) {
      // CachedNetworkImage persists to disk (survives restarts and list
      // re-fetches) and, crucially, is keyed on `cacheKey` — the stable
      // unsigned URL — not the presigned `imageUrl`, so a re-signed URL for
      // the same image is a cache hit instead of a fresh download.
      return _maybeMirror(CachedNetworkImage(
        imageUrl: widget.thumbnailUrl!,
        cacheKey: assetCacheKey(widget.thumbnailUrl!),
        fit: widget.fit,
        memCacheWidth: 480,
        fadeInDuration: const Duration(milliseconds: 120),
        placeholder: (_, __) => const VideoThumbnailSkeleton(),
        errorWidget: (_, __, ___) => _fallback(),
      ));
    }

    if (_bytes != null) {
      return _maybeMirror(
          Image.memory(_bytes!, fit: widget.fit, gaplessPlayback: true));
    }

    return _fallback();
  }

  Widget _maybeMirror(Widget child) => widget.mirrored
      ? Transform.scale(scaleX: -1, child: child)
      : child;

  Widget _fallback() => Container(
        decoration: _gradient,
        child: const Center(
          child: Icon(Icons.play_circle_outline_rounded,
              color: Colors.white24, size: 32),
        ),
      );

  // Distinct from _fallback(): this is a definite, permanent "nothing to
  // show" (ADR 099's video_processing_timeout sweep), not "still loading" or
  // "couldn't extract a frame from an otherwise-fine video" — a different
  // icon so it doesn't read as just another loading state.
  Widget _unavailable() => Container(
        decoration: _gradient,
        child: const Center(
          child: Icon(Icons.videocam_off_rounded,
              color: Colors.white24, size: 28),
        ),
      );
}

bool _isHlsUrl(String url) => url.toLowerCase().contains('.m3u8');

/// Animated shimmer shown while the thumbnail is loading.
class VideoThumbnailSkeleton extends StatefulWidget {
  const VideoThumbnailSkeleton({super.key});

  @override
  State<VideoThumbnailSkeleton> createState() => _VideoThumbnailSkeletonState();
}

class _VideoThumbnailSkeletonState extends State<VideoThumbnailSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                  const Color(0xFF1A0533), const Color(0xFF3D1166), _anim.value)!,
              Color.lerp(
                  const Color(0xFF2D1B69), const Color(0xFF4A2D9E), _anim.value)!,
            ],
          ),
        ),
      ),
    );
  }
}
