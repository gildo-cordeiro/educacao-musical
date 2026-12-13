import 'package:escola_musica/domain/accent.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('parses and writes #RRGGBB', () {
    expect(parseAccent('#1e88e5'), const Color(0xFF1E88E5));
    expect(accentToHex(const Color(0xFF1E88E5)), '#1E88E5');
    expect(parseAccent('1E88E5'), isNull);
    expect(parseAccent('#12345'), isNull);
    expect(parseAccent(null), isNull);
  });

  test('without an accent the theme keeps the gold', () {
    expect(buildTheme(null).colorScheme.primary, BrandColors.gold);
    expect(buildTheme(BrandColors.gold).colorScheme.primary, BrandColors.gold);
    expect(buildTheme(null).extension<SchoolGlow>()?.color, BrandColors.glow);
  });

  test('a dark accent is lightened until it reads on the dark background', () {
    const navy = Color(0xFF0D1B4C);
    final theme = buildTheme(navy);
    expect(theme.colorScheme.primary, isNot(navy));
    expect(contrastRatio(theme.colorScheme.primary, BrandColors.black), greaterThanOrEqualTo(4.5));
  });

  test('an accent that already reads is kept', () {
    const blue = Color(0xFF42A5F5);
    expect(buildTheme(blue).colorScheme.primary, blue);
  });

  final accents = <String, Color>{
    for (final c in schoolAccentPresets) accentToHex(c): c,
    'navy': const Color(0xFF0D1B4C),
    'black': const Color(0xFF000000),
    'white': const Color(0xFFFFFFFF),
    'pure red': const Color(0xFFFF0000),
    'pure green': const Color(0xFF00FF00),
    'dark green': const Color(0xFF004D00),
    'purple': const Color(0xFF4A148C),
  };

  accents.forEach((name, accent) {
    test('theme from $name meets WCAG AA', () {
      final theme = buildTheme(accent);
      final scheme = theme.colorScheme;
      final glow = theme.extension<SchoolGlow>()!.color;
      final pairs = {
        'onPrimary/primary': (scheme.onPrimary, scheme.primary),
        'primary/surface': (scheme.primary, scheme.surface),
        'onPrimaryContainer/primaryContainer': (scheme.onPrimaryContainer, scheme.primaryContainer),
        'onSecondaryContainer/secondaryContainer': (scheme.onSecondaryContainer, scheme.secondaryContainer),
        'onTertiary/tertiary': (scheme.onTertiary, scheme.tertiary),
        'primary/card over black': (scheme.primary, Color.alphaBlend(BrandColors.glass, BrandColors.black)),
        'primary/card over glow': (scheme.primary, Color.alphaBlend(BrandColors.glass, glow)),
        'onSurface/card over glow': (scheme.onSurface, Color.alphaBlend(BrandColors.glass, glow)),
        'onSurfaceVariant/card over glow': (scheme.onSurfaceVariant, Color.alphaBlend(BrandColors.glass, glow)),
      };
      pairs.forEach((pair, colors) {
        expect(contrastRatio(colors.$1, colors.$2), greaterThanOrEqualTo(4.5), reason: pair);
      });
    });
  });
}
