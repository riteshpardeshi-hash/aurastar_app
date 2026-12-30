import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/arcade_quests.dart';
import '../widgets/game_card.dart';
import 'pop_palette.dart';
import 'pop_widgets.dart';

/// The daily quests as a sticker card (the client's pick, 10 Dec 2026): four sticker spots, one
/// per quest, that a sticker slaps onto when the quest is done; the fifth spot is the chest.
/// At four the chest is ready: tapping it (or OPEN) opens it for [chestAura] Aura, paid by the
/// server once a day (backend ADR 174), and it bursts open. Under the spots, the next quest
/// with a GO that opens a game for it.
class StickerCard extends StatelessWidget {
  final List<ArcadeQuest> quests;
  final ValueListenable<double> time;
  final String resetIn;

  /// The first quest not done, its game, and what GO does.
  final int? nextIndex;
  final GameCardData? nextGame;
  final VoidCallback? onGo;

  /// Today's chest: opened (its Aura paid), its Aura, what opening it does, and whether that is
  /// on its way to the server.
  final bool chestOpened;
  final int chestAura;
  final VoidCallback? onOpenChest;
  final bool opening;

  const StickerCard({
    super.key,
    required this.quests,
    required this.time,
    required this.resetIn,
    this.nextIndex,
    this.nextGame,
    this.onGo,
    this.chestOpened = false,
    this.chestAura = 50,
    this.onOpenChest,
    this.opening = false,
  });

  static const stickerColours = [Color(0xFF8B5CF6), Color(0xFFEC4899), Color(0xFFF97316), Color(0xFF0EA5E9)];
  static const tilts = [-.14, .1, -.07, .16];

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final done = quests.where((q) => q.done).length;
    final next = nextIndex == null ? null : quests[nextIndex!];
    return Container(
      key: const Key('arcade-quests'),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        color: pal.panel,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: pal.edge, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Today's sticker card",
                      style: TextStyle(color: pal.ink, fontSize: 19, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 4),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$done/4 stickers · new card in $resetIn',
                      key: const Key('arcade-quests-done'),
                      style: TextStyle(color: pal.mute, fontSize: 12.5, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                    ),
                  ],
                ),
              ),
              if (done == 3) RepaintBoundary(child: _OneLeft(time: time)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < quests.length; i++)
                Expanded(
                  child: _Sticker(index: i, quest: quests[i], colour: stickerColours[i % 4], tilt: tilts[i % 4]),
                ),
              Expanded(
                child: _ChestSpot(done: done, opened: chestOpened, time: time, onTap: done >= 4 && !chestOpened && !opening ? onOpenChest : null),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(color: pal.raised, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        next != null
                            ? '${next.emoji} ${next.label}'
                            : chestOpened
                            ? '🎉 Chest opened · +$chestAura Aura'
                            : '🎁 Chest ready: +$chestAura Aura',
                        key: const Key('arcade-quest-next'),
                        style: TextStyle(color: pal.ink, fontSize: 14.5, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 3),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        next != null
                            ? nextGame != null
                                ? 'Try ${nextGame!.title}'
                                : 'Any game counts'
                            : chestOpened
                            ? 'You ate that 🔥 Fresh card in $resetIn'
                            : 'Card full, no cap. Tap to open it 👀',
                        style: TextStyle(color: pal.mute, fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'SpaceGrotesk'),
                      ),
                    ],
                  ),
                ),
                if (next == null && !chestOpened && onOpenChest != null)
                  PopButton(
                    key: const Key('arcade-chest-claim'),
                    semanticLabel: 'Open the chest for $chestAura Aura',
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    radius: 14,
                    hop: opening ? null : time,
                    onTap: opening ? () {} : onOpenChest!,
                    child: opening
                        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: PopPalette.yellowInk))
                        : Text('OPEN +$chestAura', style: const TextStyle(color: PopPalette.yellowInk)),
                  ),
                if (next != null && onGo != null)
                  PopButton(
                    key: const Key('arcade-quest-go'),
                    semanticLabel: nextGame != null ? 'Go: play ${nextGame!.title}' : 'Go',
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    radius: 14,
                    onTap: onGo!,
                    child: const Text('GO', style: TextStyle(color: PopPalette.yellowInk)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "1 left!": an orange pill that wiggles for attention.
class _OneLeft extends StatelessWidget {
  final ValueListenable<double> time;
  const _OneLeft({required this.time});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: time,
    builder: (_, t, child) {
      final p = t % 2;
      final a = p > 1.4 ? math.sin((p - 1.4) * 30) * (2 - p) * .25 : 0.0;
      return Transform.rotate(angle: a, child: child);
    },
    child: Container(
      key: const Key('arcade-quest-one-left'),
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: PopPalette.orange,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [BoxShadow(color: PopPalette.orangeEdge, offset: Offset(0, 3))],
      ),
      child: const Text(
        '1 left!',
        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay', wordSpacing: 2.5),
      ),
    ),
  );
}

class _Sticker extends StatelessWidget {
  final int index;
  final ArcadeQuest quest;
  final Color colour;
  final double tilt;
  const _Sticker({required this.index, required this.quest, required this.colour, required this.tilt});

  static const size = 56.0;

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return Semantics(
      label: '${quest.label}${quest.done ? ', done' : ''}',
      excludeSemantics: true,
      child: Column(
        // The "-done" key sits on the label, never up here: a key that changes when the quest
        // is done would make Flutter build a fresh sticker, which starts out finished and so
        // never plays its slap.
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Celebrate(
              active: quest.done,
              builder: (context, t) => Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (!quest.done || t < .25)
                    CustomPaint(
                      size: const Size.square(size),
                      painter: _SpotPainter(ring: pal.slot, fill: PopPalette.green, progress: quest.progress / quest.goal),
                      child: SizedBox.square(
                        dimension: size,
                        child: Center(
                          child: Opacity(
                            opacity: .35,
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.matrix([
                                .33, .33, .33, 0, 0, //
                                .33, .33, .33, 0, 0,
                                .33, .33, .33, 0, 0,
                                0, 0, 0, 1, 0,
                              ]),
                              child: Text(quest.emoji, style: const TextStyle(fontSize: 24)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (quest.done) _slap(t),
                  if (quest.done && t > 0 && t < 1)
                    Positioned(
                      left: -50,
                      top: -50,
                      right: -50,
                      bottom: -50,
                      child: IgnorePointer(child: CustomPaint(painter: ConfettiPainter(t: t, seed: index + 3, spread: 60))),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            quest.goal > 1 ? '${quest.short}\n${quest.progress}/${quest.goal}' : quest.short,
            key: Key('arcade-quest-$index${quest.done ? '-done' : ''}'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: quest.done ? pal.ink : pal.mute,
              fontSize: 11.5,
              height: 1.15,
              fontWeight: FontWeight.w700,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
        ],
      ),
    );
  }

  /// The sticker comes down big and crooked, lands a little small, and settles at its tilt.
  Widget _slap(double t) {
    final scale = t < .6 ? lerpDouble(1.9, .9, Curves.easeIn.transform(t / .6))! : lerpDouble(.9, 1, Curves.easeOutBack.transform((t - .6) / .4))!;
    final angle = t < .6 ? lerpDouble(-.45, tilt, t / .6)! : tilt;
    return Opacity(
      opacity: (t / .15).clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: angle,
        child: Transform.scale(
          scale: scale,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colour,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x59000000), offset: Offset(0, 4))],
            ),
            child: Text(quest.emoji, style: const TextStyle(fontSize: 24)),
          ),
        ),
      ),
    );
  }
}

/// An empty sticker spot: a dashed ring, with the part done so far (e.g. 2 of 3 games) in green.
class _SpotPainter extends CustomPainter {
  final Color ring;
  final Color fill;
  final double progress;
  _SpotPainter({required this.ring, required this.fill, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 2);
    final dash = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const n = 14;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(r, i * 2 * math.pi / n, math.pi / n, false, dash);
    }
    if (progress > 0 && progress < 1) {
      canvas.drawArc(
        r,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..color = fill
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.progress != progress || old.ring != ring;
}

/// The fifth spot: the chest. It wobbles with one quest left, bounces when it's ready to open,
/// and bursts open (lid, rays, coins, confetti) once it has been opened.
class _ChestSpot extends StatelessWidget {
  final int done;
  final bool opened;
  final ValueListenable<double> time;
  final VoidCallback? onTap;
  const _ChestSpot({required this.done, required this.opened, required this.time, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final ready = done >= 4 && !opened;
    return Semantics(
      button: ready,
      label: opened ? 'Chest opened' : ready ? 'Chest ready, tap to open' : 'Chest, opens at 4 stickers',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          // The state keys sit on the label: a key that changed up here would rebuild the
          // chest from scratch and skip its burst (see _Sticker).
          children: [
            SizedBox(
              width: 58,
              height: 56,
              // It moves all the time; the page round it doesn't.
              child: RepaintBoundary(
                child: Celebrate(
                  active: opened,
                  duration: const Duration(milliseconds: 1400),
                  builder: (context, t) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ValueListenableBuilder<double>(
                        valueListenable: time,
                        builder: (_, now, _) => Transform.translate(
                          offset: Offset(0, ready ? -4 * math.sin(now * 5).abs() : 0),
                          child: CustomPaint(
                            size: const Size(58, 54),
                            painter: PopChestPainter(
                              open: opened ? Curves.easeOutBack.transform(t.clamp(0, 1)) : 0,
                              time: now,
                              wobble: done == 3 || ready,
                            ),
                          ),
                        ),
                      ),
                      if (opened && t > 0 && t < 1)
                        Positioned(
                          left: -80,
                          top: -80,
                          right: -80,
                          bottom: -80,
                          child: IgnorePointer(child: CustomPaint(painter: ConfettiPainter(t: t, seed: 42, count: 40, spread: 110))),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              opened ? 'Opened' : ready ? 'Tap me!' : 'Chest',
              key: Key(opened ? 'arcade-chest-open' : ready ? 'arcade-chest-ready' : 'arcade-chest'),
              style: TextStyle(
                color: opened || ready ? pal.ink : pal.mute,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
