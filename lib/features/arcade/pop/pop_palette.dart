import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The arcade's "Playful Pop" colours: solid, bright and chunky, with a 3D bottom edge on
/// everything you can press. One palette per mode; the mode follows the phone. Dark is true
/// dark (a pure black page); light is warm parchment, never glaring white.
@immutable
class PopPalette {
  final Brightness brightness;
  final Color page;
  final Color panel;
  final Color raised;
  final Color edge; // the 3D bottom edge under panels and grey buttons
  final Color slot; // empty tracks and sticker outlines
  final Color ink;
  final Color mute;

  const PopPalette._({
    required this.brightness,
    required this.page,
    required this.panel,
    required this.raised,
    required this.edge,
    required this.slot,
    required this.ink,
    required this.mute,
  });

  static const dark = PopPalette._(
    brightness: Brightness.dark,
    page: Color(0xFF000000),
    panel: Color(0xFF17171F),
    raised: Color(0xFF24243A),
    edge: Color(0xFF09090D),
    slot: Color(0xFF3A3A4E),
    ink: Color(0xFFFFFFFF),
    mute: Color(0xFFA3A3B8),
  );

  static const light = PopPalette._(
    brightness: Brightness.light,
    page: Color(0xFFF6F1E7),
    panel: Color(0xFFFFFCF6),
    raised: Color(0xFFF0E8D8),
    edge: Color(0xFFDDD2BD),
    slot: Color(0xFFC9BEA8),
    ink: Color(0xFF1F1D1A),
    mute: Color(0xFF5F5A52),
  );

  static PopPalette of(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.light ? light : dark;

  bool get isDark => brightness == Brightness.dark;

  /// Status bar and Android navigation bar to match the page.
  SystemUiOverlayStyle get overlay => (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: page,
    systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
  );

  // Colours that mean something; deep enough for white text on them in both modes.
  static const purple = Color(0xFF7C3AED);
  static const purpleEdge = Color(0xFF5B21B6);
  static const yellow = Color(0xFFFACC15);
  static const yellowInk = Color(0xFF3B2400);
  static const yellowEdge = Color(0xFFB45309);
  static const green = Color(0xFF16A34A);
  static const greenEdge = Color(0xFF14532D);
  static const orange = Color(0xFFEA580C);
  static const orangeEdge = Color(0xFF9A3412);

  /// Game card colours, handed out in catalogue order so neighbours differ. Each holds white
  /// text at 4.5:1 or better.
  static const cards = [
    Color(0xFFDB2777),
    Color(0xFF047857),
    Color(0xFFC2410C),
    Color(0xFF0369A1),
    Color(0xFF6D28D9),
    Color(0xFF4D7C0F),
    Color(0xFFB91C1C),
    Color(0xFF0F766E),
  ];

  /// [c], darkened just enough for white text on it to hold 4.5:1 (a brand's own colour may be
  /// too light, e.g. a yellow).
  static Color readable(Color c) {
    var out = c;
    for (var i = 0; i < 20 && 1.05 / (out.computeLuminance() + .05) < 4.6; i++) {
      out = Color.lerp(out, Colors.black, .08)!;
    }
    return out;
  }

  /// Option B, "candy gradients" (client's pick, 17 Dec 2026): a game card runs from its own
  /// colour to a brighter neighbour on the colour wheel, like the Aura logo's purple → blue.
  /// Both ends hold white text at 4.5:1.
  static List<Color> candyOf(Color c) {
    final hsl = HSLColor.fromColor(c);
    final partner = hsl
        .withHue((hsl.hue + 42) % 360)
        .withSaturation((hsl.saturation + .12).clamp(0.0, 1.0))
        .withLightness((hsl.lightness + .08).clamp(0.0, 1.0))
        .toColor();
    return [readable(Color.lerp(c, Colors.white, .1)!), readable(partner)];
  }

  /// The darker shade under a card (its 3D edge).
  static Color edgeOf(Color c) => Color.lerp(c, Colors.black, .38)!;
}
