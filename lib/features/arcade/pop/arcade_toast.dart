import 'dart:async';

import 'package:flutter/material.dart';

import '../services/arcade_score_api.dart';
import 'pop_palette.dart';
import 'pop_widgets.dart';

/// What the card after a run says: what it earned, or why it earned nothing.
@immutable
class ArcadeToastText {
  final String title;
  final String detail;

  /// The Aura it earned (0: nothing), counted up in place of [title].
  final int aura;
  final bool birthday;
  const ArcadeToastText(this.title, this.detail, {this.aura = 0, this.birthday = false});

  factory ArcadeToastText.run(int score, ArcadeRunResult? r) {
    if (r == null) return ArcadeToastText('Score $score saved', 'It will be sent when you are online.');
    if (r.gone) return const ArcadeToastText('This run didn’t count', 'The brand’s game just ended or is on a break.');
    if (r.held) return ArcadeToastText('New best $score saved', 'Aura from games is on hold for your account.');
    if (r.auraGained > 0) {
      return ArcadeToastText(
        '+${r.auraGained} Aura',
        r.birthdayBonus > 0 ? 'New best ${r.bestScore} / 100 · birthday double' : 'New best ${r.bestScore} / 100',
        aura: r.auraGained,
        birthday: r.birthdayBonus > 0,
      );
    }
    return ArcadeToastText('Best stays ${r.bestScore} / 100', 'Beat it to earn more Aura.');
  }
}

/// A card that slides in under the game's header and leaves by itself. One at a time: a new one
/// replaces the last. An overlay and not a SnackBar, which would cover PLAY AGAIN and, with a
/// button on it, would stay until pressed (Flutter's `SnackBar.persist`).
class ArcadeToast {
  ArcadeToast._();

  static const stay = Duration(seconds: 4);
  static OverlayEntry? _entry;

  static void show(OverlayState overlay, ArcadeToastText text, {Key? key, VoidCallback? onFlex}) {
    dismiss();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastCard(
        key: key,
        text: text,
        onFlex: onFlex,
        onGone: () {
          if (_entry == entry) dismiss();
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  static void dismiss() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }
}

class _ToastCard extends StatefulWidget {
  final ArcadeToastText text;
  final VoidCallback? onFlex;
  final VoidCallback onGone;
  const _ToastCard({super.key, required this.text, required this.onFlex, required this.onGone});

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    reverseDuration: const Duration(milliseconds: 180),
  );
  Timer? _timer;
  late Duration _stay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null) return;
    // Longer for a screen reader, which has to get to the button first.
    _stay = MediaQuery.accessibleNavigationOf(context) ? ArcadeToast.stay * 3 : ArcadeToast.stay;
    _in.forward();
    _timer = Timer(_stay, _leave);
  }

  Future<void> _leave() async {
    await _in.reverse().orCancel.catchError((_) {});
    if (mounted) widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    final still = popReduceMotion(context);
    final t = widget.text;
    final won = t.aura > 0;
    final ink = won ? Colors.white : pal.ink;
    final titleStyle = TextStyle(
      color: won ? PopPalette.yellow : ink,
      fontSize: won ? 24 : 17,
      height: 1.1,
      fontWeight: FontWeight.w700,
      fontFamily: 'ClashDisplay',
      wordSpacing: 3.5,
    );

    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: won ? PopPalette.purple : pal.panel, borderRadius: BorderRadius.circular(22)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      won
                          ? PopCount(t.aura, prefix: '+', suffix: ' Aura', style: titleStyle, textKey: const Key('arcade-toast-title'))
                          : Text(t.title, key: const Key('arcade-toast-title'), style: titleStyle),
                      const SizedBox(height: 4),
                      Text(
                        t.detail,
                        style: TextStyle(
                          color: won ? Colors.white : pal.mute,
                          fontSize: 13.5,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'SpaceGrotesk',
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onFlex != null) ...[
                  const SizedBox(width: 12),
                  PopButton(
                    key: const Key('arcade-toast-flex'),
                    onTap: () {
                      ArcadeToast.dismiss();
                      widget.onFlex!();
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    child: const Text('Flex', style: TextStyle(color: PopPalette.yellowInk)),
                  ),
                ],
              ],
            ),
          ),
          // How long it still stays.
          if (!still)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: _stay,
              builder: (_, v, _) => Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: Container(height: 3, color: ink.withValues(alpha: .35)),
                ),
              ),
            ),
        ],
      ),
    );

    return Positioned(
      top: MediaQuery.paddingOf(context).top + 48, // under the game's BACK and BEST, over its title
      left: 16,
      right: 16,
      child: FadeTransition(
        opacity: _in,
        child: SlideTransition(
          position: Tween(begin: still ? Offset.zero : const Offset(0, -.35), end: Offset.zero)
              .animate(CurvedAnimation(parent: _in, curve: Curves.easeOutCubic)),
          child: Dismissible(
            key: const Key('arcade-toast-swipe'),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onGone(),
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                liveRegion: true,
                container: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(color: won ? PopPalette.purpleEdge : pal.edge, offset: const Offset(0, 5)),
                            BoxShadow(color: Colors.black.withValues(alpha: .45), offset: const Offset(0, 12), blurRadius: 24),
                          ],
                        ),
                        child: card,
                      ),
                      if (t.birthday)
                        Positioned(
                          top: -11,
                          right: 22,
                          child: Transform.rotate(
                            angle: .06,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: PopPalette.yellow,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: const [BoxShadow(color: PopPalette.yellowEdge, offset: Offset(0, 2))],
                              ),
                              child: const ExcludeSemantics(
                                child: Text(
                                  '🎂 ×2',
                                  style: TextStyle(color: PopPalette.yellowInk, fontSize: 12.5, fontWeight: FontWeight.w700, fontFamily: 'ClashDisplay'),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
