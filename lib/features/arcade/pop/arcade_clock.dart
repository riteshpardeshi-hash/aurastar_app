import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// One clock (seconds) for every animated pixel screen on the arcade list, so 16 cabinets
/// share a single ticker instead of 16 controllers. It stands still at a nice frame when the
/// phone asks for reduced motion, or when the route is covered (TickerMode).
class ArcadeClock extends StatefulWidget {
  final Widget child;
  const ArcadeClock({super.key, required this.child});

  /// The clock of the nearest [ArcadeClock]; a still clock when there is none (tests, previews).
  static ValueListenable<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ArcadeClockScope>()?.time ?? _still;

  static final ValueNotifier<double> _still = ValueNotifier(1.3);

  @override
  State<ArcadeClock> createState() => _ArcadeClockState();
}

class _ArcadeClockState extends State<ArcadeClock> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(1.3);
  late final Ticker _ticker = createTicker((elapsed) => _time.value = 1.3 + elapsed.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ArcadeClockScope(time: _time, child: widget.child);
}

class _ArcadeClockScope extends InheritedWidget {
  final ValueNotifier<double> time;
  const _ArcadeClockScope({required this.time, required super.child});

  @override
  bool updateShouldNotify(_ArcadeClockScope old) => old.time != time;
}
