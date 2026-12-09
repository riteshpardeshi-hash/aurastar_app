import 'package:flutter/material.dart';

/// The Daily Arcade's "Synthwave Aura" palette: the app's purples with magenta and cyan,
/// an 80s sunset arcade. Every colour on the arcade list screen comes from here.
class SynthPalette {
  SynthPalette._();

  static const page = Color(0xFF080810); // AppColors.background
  static const panel = Color(0xFF12052A);
  static const surface = Color(0xFF1A0A2E);
  static const line = Color(0xFF3A2A6E);
  static const ink = Color(0xFFF7F3FF);
  static const mute = Color(0xFFB7A9E0);
  static const dim = Color(0xFF7A6CA8);

  static const purple = Color(0xFF7B2FF7);
  static const violet = Color(0xFF9B4DFF);
  static const magenta = Color(0xFFF107A3);
  static const pink = Color(0xFFFF7AD1);
  static const cyan = Color(0xFF06B6D4);
  static const ice = Color(0xFF7FF3FF);
  static const amber = Color(0xFFF59E0B);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);

  /// Cabinet colours, handed out in catalogue order so neighbours differ.
  static const accents = [magenta, cyan, purple, amber, violet, Color(0xFF22D3EE)];

  static Color accentFor(int catalogueIndex) => accents[catalogueIndex % accents.length];

  /// The marquee's sky.
  static const marqueeSky = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF12052A), Color(0xFF3A0A4E), Color(0xFF5C0D4A)],
    stops: [0, .55, 1],
  );

  /// The pixel title's fill, top to bottom.
  static const titleFill = [Colors.white, ice, magenta];
}
