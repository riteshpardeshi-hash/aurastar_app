import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'season_config.dart';
import 'season_service.dart';

/// The festive layer over the shell's tabs (Christmas edition, ADR 049): slow snow, a sleigh
/// with two reindeer crossing Home now and then, and an elf that sometimes peeks from behind
/// the bottom bar (tap it: +5 Aura, 3 a day). It lives inside [MainShell]'s body, so games,
/// the camera and every pushed screen cover it, and its tickers stop while they do
/// (TickerMode) or while the app is in the background.
///
/// It never takes a tap except on the elf itself: snow and sleigh sit under [IgnorePointer].
class FestiveOverlay extends StatelessWidget {
  final Widget child;

  /// Whether Home is the tab on screen (the sleigh flies over Home only).
  final bool homeVisible;

  /// How often the sleigh may cross, and the gap range between elf visits (tests shorten them).
  final Duration sleighEvery;
  final Duration elfMinGap;
  final Duration elfMaxGap;
  final math.Random? random;

  const FestiveOverlay({
    super.key,
    required this.child,
    required this.homeVisible,
    this.sleighEvery = const Duration(seconds: 40),
    this.elfMinGap = const Duration(seconds: 45),
    this.elfMaxGap = const Duration(seconds: 120),
    this.random,
  });

  @override
  Widget build(BuildContext context) {
    final service = SeasonService.instance;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ValueListenableBuilder<SeasonConfig>(
      valueListenable: service.config,
      builder: (context, season, _) => ValueListenableBuilder<bool>(
        valueListenable: service.festiveEffects,
        builder: (context, switchOn, _) {
          final flags = festiveFlags(season: season, switchOn: switchOn, reduceMotion: reduceMotion);
          // Always the same Stack around [child], festive or not: the season loading (or the
          // switch flipping) must never re-parent the shell's tabs, which would rebuild them
          // and lose their state.
          return Stack(
            children: [
              Positioned.fill(child: child),
              if (flags.snow) const Positioned.fill(child: IgnorePointer(child: SnowLayer())),
              if (flags.sleigh)
                Positioned(
                  left: 0,
                  right: 0,
                  top: MediaQuery.paddingOf(context).top + 6,
                  height: 70,
                  child: IgnorePointer(child: SleighFlyby(active: homeVisible, every: sleighEvery)),
                ),
              if (flags.elf)
                Positioned.fill(
                  child: PeekingElf(minGap: elfMinGap, maxGap: elfMaxGap, random: random),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ── Snow ─────────────────────────────────────────────────────────────────────

class _Flake {
  double x, y; // 0..1 of the layer
  final double r, speed, drift, phase;
  _Flake(this.x, this.y, this.r, this.speed, this.drift, this.phase);
}

/// About 35 slow flakes on one painter, moved by one ticker. The ticker stops in the
/// background and when a screen covers the shell (TickerMode), so it costs almost nothing.
class SnowLayer extends StatefulWidget {
  final int flakes;
  const SnowLayer({super.key, this.flakes = 35});

  @override
  State<SnowLayer> createState() => _SnowLayerState();
}

class _SnowLayerState extends State<SnowLayer> with SingleTickerProviderStateMixin {
  final _rng = math.Random(12);
  late final List<_Flake> _flakes = [
    for (var i = 0; i < widget.flakes; i++)
      _Flake(
        _rng.nextDouble(),
        _rng.nextDouble(),
        1.2 + _rng.nextDouble() * 2.2,
        .018 + _rng.nextDouble() * .03,
        .004 + _rng.nextDouble() * .01,
        _rng.nextDouble() * math.pi * 2,
      ),
  ];
  final _repaint = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  late final AppLifecycleListener _life = AppLifecycleListener(
    onHide: () => _ticker.stop(),
    onShow: _resume,
  );

  @override
  void initState() {
    super.initState();
    _life;
    _resume();
  }

  void _resume() {
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = elapsed;
    final t = elapsed.inMicroseconds / 1e6;
    for (final f in _flakes) {
      f.y += f.speed * dt;
      f.x += math.sin(t * .6 + f.phase) * f.drift * dt;
      if (f.y > 1.02) {
        f.y = -.02;
        f.x = _rng.nextDouble();
      }
    }
    _repaint.value = t;
  }

  @override
  void dispose() {
    _life.dispose();
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(key: const Key('festive-snow'), painter: _SnowPainter(_flakes, _repaint)),
  );
}

class _SnowPainter extends CustomPainter {
  final List<_Flake> flakes;
  _SnowPainter(this.flakes, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: .55);
    for (final f in flakes) {
      canvas.drawCircle(Offset(f.x * size.width, f.y * size.height), f.r, p);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => false;
}

// ── Sleigh ───────────────────────────────────────────────────────────────────

/// A sleigh pulled by two reindeer crossing the top of Home, at most once every [every]
/// while Home is on screen.
class SleighFlyby extends StatefulWidget {
  final bool active;
  final Duration every;
  const SleighFlyby({super.key, required this.active, this.every = const Duration(seconds: 40)});

  @override
  State<SleighFlyby> createState() => _SleighFlybyState();
}

class _SleighFlybyState extends State<SleighFlyby> with SingleTickerProviderStateMixin {
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _schedule(first: true);
  }

  @override
  void didUpdateWidget(SleighFlyby old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active || old.every != widget.every) _schedule();
  }

  void _schedule({bool first = false}) {
    _next?.cancel();
    if (!widget.active) return;
    // The first crossing comes a few seconds after Home shows, then every [every].
    _next = Timer(first ? const Duration(seconds: 4) : widget.every, () {
      if (!mounted || !widget.active) return;
      _fly.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted) _schedule();
      });
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _fly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _fly,
    builder: (context, _) {
      if (!_fly.isAnimating) return const SizedBox.shrink();
      return LayoutBuilder(
        builder: (context, box) {
          final t = _fly.value;
          const w = 180.0;
          final x = -w + (box.maxWidth + w * 2) * t;
          final y = 14 - math.sin(t * math.pi) * 10;
          final fade = t < .08 ? t / .08 : (t > .92 ? (1 - t) / .08 : 1.0);
          return Stack(
            children: [
              Positioned(
                left: x,
                top: y,
                width: w,
                height: 52,
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0) * .9,
                  child: Transform.rotate(
                    angle: -.05,
                    child: const CustomPaint(key: Key('festive-sleigh'), painter: SleighPainter()),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// The sleigh and two reindeer, in the logo's lilac (the prototype's art, 240×70 units).
class SleighPainter extends CustomPainter {
  const SleighPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 70);
    const body = Color(0xFFD9CCFF);
    final fill = Paint()..color = body;
    final line = Paint()
      ..color = body
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // Reins.
    canvas.drawPath(
      Path()
        ..moveTo(60, 42)
        ..cubicTo(90, 40, 120, 44, 150, 46),
      Paint()
        ..color = const Color(0xFFC4A6FF).withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    for (final (dx, dy, nose) in [(150.0, 26.0, true), (96.0, 30.0, false)]) {
      canvas.save();
      canvas.translate(dx, dy);
      canvas.drawOval(Rect.fromCenter(center: const Offset(22, 18), width: 36, height: 16), fill);
      canvas.drawCircle(const Offset(42, 10), 6, fill);
      line.strokeWidth = 2;
      canvas.drawPath(
        Path()
          ..moveTo(44, 5)
          ..relativeLineTo(6, -10)
          ..moveTo(46, 4)
          ..relativeLineTo(-2, -10)
          ..moveTo(40, 5)
          ..relativeLineTo(-6, -9),
        line,
      );
      line.strokeWidth = 2.6;
      for (final (lx, ly, ex, ey) in [(8.0, 24.0, -4.0, 12.0), (14.0, 25.0, 2.0, 12.0), (30.0, 24.0, -4.0, 12.0), (36.0, 24.0, 4.0, 11.0)]) {
        canvas.drawLine(Offset(lx, ly), Offset(lx + ex, ly + ey), line);
      }
      if (nose) canvas.drawCircle(const Offset(47, 11), 2.4, Paint()..color = const Color(0xFFE0314B));
      canvas.restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo(4, 40)
        ..lineTo(56, 40)
        ..quadraticBezierTo(66, 40, 66, 28)
        ..lineTo(66, 18)
        ..lineTo(52, 18)
        ..quadraticBezierTo(48, 34, 26, 34)
        ..lineTo(4, 34)
        ..close(),
      fill,
    );
    line.strokeWidth = 3;
    canvas.drawPath(
      Path()
        ..moveTo(2, 52)
        ..lineTo(60, 52)
        ..quadraticBezierTo(68, 52, 70, 44),
      line,
    );
    canvas.drawRRect(RRect.fromLTRBR(18, 16, 32, 30, const Radius.circular(3)), Paint()..color = const Color(0xFFE0314B));
    canvas.drawRRect(RRect.fromLTRBR(30, 20, 42, 31, const Radius.circular(3)), Paint()..color = const Color(0xFF1F8A5B));
    canvas.restore();
  }

  @override
  bool shouldRepaint(SleighPainter old) => false;
}

// ── Elf ──────────────────────────────────────────────────────────────────────

/// An elf that peeks up from behind the bottom bar now and then and hides again after a few
/// seconds. Tapping it asks the server for +5 Aura (3 a day, India time); once the day's three
/// are found it stops peeking until tomorrow.
class PeekingElf extends StatefulWidget {
  final Duration minGap;
  final Duration maxGap;
  final math.Random? random;
  const PeekingElf({super.key, required this.minGap, required this.maxGap, this.random});

  @override
  State<PeekingElf> createState() => _PeekingElfState();
}

class _PeekingElfState extends State<PeekingElf> with SingleTickerProviderStateMixin {
  static const _maxedKey = 'season.elf.maxedOn';
  static const _size = 64.0;

  late final math.Random _rng = widget.random ?? math.Random();
  late final AnimationController _peek = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  Timer? _timer;
  double _x = .7;
  bool _catching = false;
  bool _doneToday = false;

  @override
  void initState() {
    super.initState();
    _loadMaxed();
  }

  /// "Today" in India time, like the server's daily count.
  static String _istToday() {
    final d = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${d.year}-${d.month}-${d.day}';
  }

  Future<void> _loadMaxed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _doneToday = prefs.getString(_maxedKey) == _istToday();
    } catch (_) {}
    if (mounted) _scheduleNext();
  }

  Future<void> _markMaxed() async {
    _doneToday = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_maxedKey, _istToday());
    } catch (_) {}
  }

  void _scheduleNext() {
    _timer?.cancel();
    if (_doneToday) return;
    final span = widget.maxGap - widget.minGap;
    final gap = widget.minGap + span * _rng.nextDouble();
    _timer = Timer(gap, _showUp);
  }

  void _showUp() {
    if (!mounted || _doneToday) return;
    setState(() => _x = .12 + _rng.nextDouble() * .76);
    _peek.forward(from: 0);
    _timer = Timer(const Duration(seconds: 6), _hide);
  }

  void _hide() {
    if (!mounted) return;
    _peek.reverse().whenCompleteOrCancel(() {
      if (mounted) _scheduleNext();
    });
  }

  Future<void> _catch() async {
    if (_catching) return;
    _catching = true;
    _timer?.cancel();
    final messenger = ScaffoldMessenger.maybeOf(context);
    _peek.reverse();
    final r = await SeasonService.instance.catchElf();
    _catching = false;
    if (r.maxedOut || (r.caught && r.foundToday >= r.max)) await _markMaxed();
    messenger?.showSnackBar(
      SnackBar(
        key: const Key('elf-result'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text(r.text),
      ),
    );
    if (mounted) _scheduleNext();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _peek.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => AnimatedBuilder(
      animation: _peek,
      builder: (context, _) {
        if (_peek.value == 0) return const SizedBox.shrink();
        final shown = Curves.easeOutBack.transform(_peek.value);
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: _x * (box.maxWidth - _size),
              bottom: -_size + _size * .78 * shown,
              width: _size,
              height: _size,
              child: Semantics(
                button: true,
                label: 'A hidden elf. Tap to catch it',
                child: GestureDetector(
                  key: const Key('festive-elf'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _catch,
                  child: const CustomPaint(painter: ElfPainter()),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The elf (the prototype's art, 60×70 units): pointy green hat, round face, a wave.
class ElfPainter extends CustomPainter {
  const ElfPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 60, size.height / 70);
    const green = Color(0xFF1F8A5B), skin = Color(0xFFF2C7A5);
    canvas.drawPath(Path()
      ..moveTo(14, 30)
      ..lineTo(30, 2)
      ..lineTo(46, 30)
      ..close(), Paint()..color = green);
    canvas.drawCircle(const Offset(30, 3), 4, Paint()..color = Colors.white);
    canvas.drawRRect(RRect.fromLTRBR(12, 28, 48, 34, const Radius.circular(3)), Paint()..color = Colors.white);
    canvas.drawPath(Path()
      ..moveTo(10, 42)
      ..lineTo(2, 36)
      ..lineTo(11, 36)
      ..close()
      ..moveTo(50, 42)
      ..lineTo(58, 36)
      ..lineTo(49, 36)
      ..close(), Paint()..color = skin);
    canvas.drawCircle(const Offset(30, 44), 16, Paint()..color = skin);
    final eye = Paint()..color = const Color(0xFF1F1D1A);
    canvas.drawCircle(const Offset(24, 42), 2.2, eye);
    canvas.drawCircle(const Offset(36, 42), 2.2, eye);
    canvas.drawPath(
      Path()
        ..moveTo(24, 50)
        ..quadraticBezierTo(30, 55, 36, 50),
      Paint()
        ..color = const Color(0xFFC0223A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    final blush = Paint()..color = const Color(0xFFF3A0A0).withValues(alpha: .7);
    canvas.drawCircle(const Offset(20, 48), 2.6, blush);
    canvas.drawCircle(const Offset(40, 48), 2.6, blush);
    canvas.drawRRect(RRect.fromLTRBR(14, 58, 46, 72, const Radius.circular(6)), Paint()..color = green);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ElfPainter old) => false;
}

/// A small Santa hat, for the Home tab's icon while the season is on.
class SantaHatPainter extends CustomPainter {
  const SantaHatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * .12, h * .78)
        ..quadraticBezierTo(w * .45, -h * .1, w * .92, h * .3)
        ..lineTo(w * .8, h * .8)
        ..close(),
      Paint()..color = const Color(0xFFE0314B),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(0, h * .66, w * .9, h, Radius.circular(h * .17)),
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(Offset(w * .93, h * .3), h * .16, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(SantaHatPainter old) => false;
}
