import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Reports an offer **view** when at least [threshold] of the card stays on screen for
/// [dwell] (decision 10: 50% for 1 second). Re-arms once the card leaves the screen, so
/// every sighting reports again; the backend counts one per player, offer and day.
class OfferViewTracker extends StatefulWidget {
  const OfferViewTracker({
    super.key,
    required this.detectorKey,
    required this.onView,
    required this.child,
    this.threshold = 0.5,
    this.dwell = const Duration(seconds: 1),
    this.enabled = true,
  });

  final Key detectorKey;
  final VoidCallback onView;
  final Widget child;
  final double threshold;
  final Duration dwell;
  final bool enabled;

  @override
  State<OfferViewTracker> createState() => _OfferViewTrackerState();
}

class _OfferViewTrackerState extends State<OfferViewTracker> {
  Timer? _dwell;
  bool _countedThisPass = false;

  void _onVisibilityChanged(VisibilityInfo info) {
    if (!mounted || !widget.enabled) return;
    final f = info.visibleFraction;
    if (f >= widget.threshold) {
      if (!_countedThisPass && _dwell == null) {
        _dwell = Timer(widget.dwell, () {
          _dwell = null;
          if (!mounted) return;
          _countedThisPass = true;
          widget.onView();
        });
      }
    } else {
      _dwell?.cancel();
      _dwell = null;
      if (f == 0) _countedThisPass = false;
    }
  }

  @override
  void dispose() {
    _dwell?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return VisibilityDetector(key: widget.detectorKey, onVisibilityChanged: _onVisibilityChanged, child: widget.child);
  }
}
