import 'dart:math';

import 'package:material_ui/material_ui.dart';

const minTextContrast = 4.5;

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

final _hex = RegExp(r'^#[0-9A-Fa-f]{6}$');

Color? parseAccent(String? hex) {
  if (hex == null || !_hex.hasMatch(hex)) return null;
  return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}

String accentToHex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

Color mostReadableOn(Color background, Color dark, Color light) =>
    contrastRatio(dark, background) >= contrastRatio(light, background) ? dark : light;

Color _withLightness(Color color, double lightness) =>
    HSLColor.fromColor(color).withLightness(lightness.clamp(0.0, 1.0)).toColor();

Color glowOf(Color accent, Color black) => Color.lerp(black, accent, 0.2)!;

Color cardOver(Color ground, Color glass) => Color.alphaBlend(glass, ground);

/// Lightens [accent] until it reads on the page and on a glass card over its own glow (AA).
Color readableAccent(Color accent, {required Color black, required Color glass}) {
  bool reads(Color c) =>
      contrastRatio(c, black) >= minTextContrast &&
      contrastRatio(c, cardOver(black, glass)) >= minTextContrast &&
      contrastRatio(c, cardOver(glowOf(c, black), glass)) >= minTextContrast;
  var candidate = accent;
  var lightness = HSLColor.fromColor(accent).lightness;
  while (!reads(candidate) && lightness < 1) {
    lightness += 0.02;
    candidate = _withLightness(accent, lightness);
  }
  return candidate;
}

/// Darkens [accent] until [onColor] reads on it (AA).
Color containerOf(Color accent, {required Color onColor}) {
  var lightness = min(HSLColor.fromColor(accent).lightness, 0.3);
  var candidate = _withLightness(accent, lightness);
  while (contrastRatio(onColor, candidate) < minTextContrast && lightness > 0) {
    lightness -= 0.02;
    candidate = _withLightness(accent, lightness);
  }
  return candidate;
}
