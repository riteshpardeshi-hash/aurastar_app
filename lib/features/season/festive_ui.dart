import 'package:flutter/material.dart';

import '../arcade/pop/pop_palette.dart';

/// The Christmas edition's colours (design/christmas/index.html). Colour only where it means
/// something: pine for done, berry for danger or the festive accent, gold for prizes.
class Xmas {
  Xmas._();
  static const pine = Color(0xFF1F8A5B);
  static const pineDeep = Color(0xFF0F4A33);
  static const berry = Color(0xFFE0314B);
  static const gold = Color(0xFFF5C451);
  static const goldInk = Color(0xFF3B2400);
  static const lilac = Color(0xFFC4A6FF);

  /// Gold deepened for text on the light page (4.5:1 on parchment).
  static Color goldText(PopPalette pal) =>
      pal.isDark ? gold : const Color(0xFFA86F00);
  static Color pineText(PopPalette pal) =>
      pal.isDark ? const Color(0xFF36DCA2) : const Color(0xFF17714A);
  static Color berryText(PopPalette pal) =>
      pal.isDark ? const Color(0xFFFF6B80) : const Color(0xFFC0223A);
}

/// A rounded bottom sheet on the phone's mode (true dark or warm parchment) with a grab handle.
Future<T?> showXmasSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final pal = PopPalette.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: pal.panel,
    barrierColor: Colors.black.withValues(alpha: .6),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder:
        (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: pal.slot,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  builder(ctx),
                ],
              ),
            ),
          ),
        ),
  );
}

TextStyle xmasTitle(PopPalette pal, {double size = 24}) => TextStyle(
  color: pal.ink,
  fontSize: size,
  fontWeight: FontWeight.w700,
  fontFamily: 'ClashDisplay',
  wordSpacing: size * .22,
);

TextStyle xmasBody(
  PopPalette pal, {
  double size = 14.5,
  Color? color,
  FontWeight weight = FontWeight.w500,
}) => TextStyle(
  color: color ?? pal.mute,
  fontSize: size,
  height: 1.4,
  fontWeight: weight,
  fontFamily: 'SpaceGrotesk',
);

/// A full-width rounded action button (the prototype's pill buttons).
class XmasButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color ink;
  final bool busy;
  final IconData? icon;

  const XmasButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = PopPalette.purple,
    this.ink = Colors.white,
    this.busy = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    // Its own button for TalkBack/VoiceOver (18 Dec e2e: an InkWell alone left the label merged
    // into the surrounding card, so a screen reader couldn't find "Play your run").
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: busy ? '$label, loading' : label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled || busy ? 1 : .5,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: enabled ? onTap : null,
            child: SizedBox(
              height: 52,
              child: Center(
                child:
                    busy
                        ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: ink,
                          ),
                        )
                        : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (icon != null) ...[
                              Icon(icon, color: ink, size: 20),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              label,
                              style: TextStyle(
                                color: ink,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'SpaceGrotesk',
                              ),
                            ),
                          ],
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A plain text button under a primary one ("Not now", "Later").
class XmasTextButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const XmasTextButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size.fromHeight(46),
      ),
      child: Text(label, style: xmasBody(pal, weight: FontWeight.w700)),
    );
  }
}

/// A rounded panel card on the page.
class XmasCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? border;
  const XmasCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final pal = PopPalette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? pal.panel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border ?? pal.ink.withValues(alpha: .08)),
      ),
      child: child,
    );
  }
}

void xmasSnack(ScaffoldMessengerState? messenger, String text, {Key? key}) {
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: key,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text(text),
      ),
    );
}
