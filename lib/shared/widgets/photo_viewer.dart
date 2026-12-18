import 'package:flutter/material.dart';

import 'app_network_image.dart';

/// A photo opened full screen (client, 18 Dec 2026: "photo should enlarge when clicked"):
/// pinch or double-tap to zoom, and swipe down, tap the ✕ or press back to close.
///
/// Wrap the small picture in [PhotoViewerTap] so a tap opens it and it grows out of the same
/// spot (a [Hero] keyed on [heroTag]).
Future<void> showPhotoViewer(BuildContext context, {required String url, required Object heroTag}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => PhotoViewerScreen(url: url, heroTag: heroTag),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child),
    ),
  );
}

/// Makes [child] (an avatar or logo showing [url]) open the full-screen viewer when tapped.
/// With no photo ([url] empty) it does nothing, so the letter placeholder stays a plain tile.
class PhotoViewerTap extends StatelessWidget {
  final String url;
  final Object heroTag;
  final Widget child;
  final String semanticLabel;

  const PhotoViewerTap({
    super.key,
    required this.url,
    required this.heroTag,
    required this.child,
    this.semanticLabel = 'Open photo',
  });

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return child;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showPhotoViewer(context, url: url, heroTag: heroTag),
        child: Hero(tag: heroTag, child: child),
      ),
    );
  }
}

class PhotoViewerScreen extends StatefulWidget {
  final String url;
  final Object heroTag;

  const PhotoViewerScreen({super.key, required this.url, required this.heroTag});

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final AnimationController _zoomAnim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Animation<Matrix4>? _zoomTween;
  TapDownDetails? _doubleTapAt;
  double _drag = 0;

  bool get _zoomedIn => _zoom.value.getMaxScaleOnAxis() > 1.01;

  @override
  void initState() {
    super.initState();
    _zoomAnim.addListener(() {
      if (_zoomTween != null) _zoom.value = _zoomTween!.value;
    });
  }

  @override
  void dispose() {
    _zoomAnim.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final at = _doubleTapAt?.localPosition ?? Offset.zero;
    final Matrix4 target = _zoomedIn
        ? Matrix4.identity()
        : (Matrix4.identity()
          ..translateByDouble(-at.dx * 1.5, -at.dy * 1.5, 0, 1)
          ..scaleByDouble(2.5, 2.5, 1, 1));
    _zoomTween = Matrix4Tween(begin: _zoom.value, end: target)
        .animate(CurvedAnimation(parent: _zoomAnim, curve: Curves.easeInOutCubic));
    _zoomAnim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final fade = (1 - (_drag.abs() / 300)).clamp(0.3, 1.0);
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: fade),
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const Key('photo-viewer-drag'),
              // Swipe down (or up) to close, only while not zoomed in, so a zoomed photo pans.
              onVerticalDragUpdate: _zoomedIn ? null : (d) => setState(() => _drag += d.delta.dy),
              onVerticalDragEnd: _zoomedIn
                  ? null
                  : (d) {
                      if (_drag.abs() > 120 || (d.primaryVelocity ?? 0).abs() > 900) {
                        Navigator.of(context).maybePop();
                      } else {
                        setState(() => _drag = 0);
                      }
                    },
              onDoubleTapDown: (d) => _doubleTapAt = d,
              onDoubleTap: _toggleZoom,
              child: Transform.translate(
                offset: Offset(0, _drag),
                child: InteractiveViewer(
                  transformationController: _zoom,
                  minScale: 1,
                  maxScale: 5,
                  onInteractionEnd: (_) => setState(() {}),
                  child: Center(
                    child: Hero(
                      tag: widget.heroTag,
                      child: Image(
                        key: const Key('photo-viewer-image'),
                        image: appImageProvider(widget.url),
                        fit: BoxFit.contain,
                        semanticLabel: 'Photo',
                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: const Key('photo-viewer-close'),
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
