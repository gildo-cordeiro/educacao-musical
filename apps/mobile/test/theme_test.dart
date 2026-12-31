import 'dart:math';

import 'package:escola_musica/screens/login_screen.dart';
import 'package:escola_musica/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  final scheme = appTheme.colorScheme;

  test('uses the logo colors: dark background and gold primary', () {
    expect(scheme.brightness, Brightness.dark);
    expect(scheme.primary, BrandColors.gold);
    expect(scheme.surface, BrandColors.black);
  });

  test('text and background pairs meet WCAG AA (4.5:1)', () {
    final pairs = {
      'onSurface/surface': (scheme.onSurface, scheme.surface),
      'onSurfaceVariant/surface': (scheme.onSurfaceVariant, scheme.surface),
      'onSurface/surfaceContainerHighest':
          (scheme.onSurface, scheme.surfaceContainerHighest),
      'onSurfaceVariant/surfaceContainerHighest':
          (scheme.onSurfaceVariant, scheme.surfaceContainerHighest),
      'onPrimary/primary': (scheme.onPrimary, scheme.primary),
      'primary/surface': (scheme.primary, scheme.surface),
      'onPrimaryContainer/primaryContainer':
          (scheme.onPrimaryContainer, scheme.primaryContainer),
      'onSecondaryContainer/secondaryContainer':
          (scheme.onSecondaryContainer, scheme.secondaryContainer),
      'onSurface/surfaceContainer': (scheme.onSurface, scheme.surfaceContainer),
      'onSurface/surfaceContainerHigh':
          (scheme.onSurface, scheme.surfaceContainerHigh),
      'onSecondary/secondary': (scheme.onSecondary, scheme.secondary),
      'onTertiary/tertiary': (scheme.onTertiary, scheme.tertiary),
      'onSurfaceVariant/surfaceContainerHigh':
          (scheme.onSurfaceVariant, scheme.surfaceContainerHigh),
      'error/surface': (scheme.error, scheme.surface),
      'onError/error': (scheme.onError, scheme.error),
      'onErrorContainer/errorContainer':
          (scheme.onErrorContainer, scheme.errorContainer),
    };
    pairs.forEach((name, pair) {
      expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: name);
    });
  });

  test('outline is visible against the background (3:1 for UI parts)', () {
    expect(contrast(scheme.outline, scheme.surface), greaterThanOrEqualTo(3));
  });

  test('selected chips stand out from unselected ones', () {
    expect(appTheme.chipTheme.side?.color, scheme.outline);
    expect(contrast(scheme.secondaryContainer, scheme.surface), greaterThan(2.5));
  });

  test('text on glass cards stays readable over the gold glow (AA)', () {
    for (final ground in [BrandColors.black, BrandColors.glow]) {
      final card = Color.alphaBlend(BrandColors.glass, ground);
      expect(contrast(scheme.onSurface, card), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.onSurfaceVariant, card), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.primary, card), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.error, card), greaterThanOrEqualTo(4.5));
    }
  });

  test('home summary colors stay readable on their tinted backgrounds, for every accent', () {
    for (final accent in [null, ...schoolAccentPresets]) {
      final colors = buildTheme(accent).colorScheme;
      for (final ground in [BrandColors.black, BrandColors.glow]) {
        final card = Color.alphaBlend(BrandColors.glass, ground);
        for (final color in [colors.error, colors.primary]) {
          final tinted = Color.alphaBlend(color.withValues(alpha: 0.3), card);
          expect(contrast(colors.onSurface, tinted), greaterThanOrEqualTo(4.5), reason: 'pill text on $color, $accent');
        }
        final banner = Color.alphaBlend(colors.primary.withValues(alpha: 0.16), card);
        expect(contrast(colors.onSurface, banner), greaterThanOrEqualTo(4.5), reason: 'banner text, $accent');
        for (final color in [colors.error, colors.primary]) {
          final tinted = Color.alphaBlend(color.withValues(alpha: 0.18), card);
          expect(contrast(color, tinted), greaterThanOrEqualTo(3), reason: 'icon $color, $accent');
        }
      }
    }
  });

  testWidgets('every page is drawn on the glow background', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('segunda')))),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    expect(find.byType(GlowBackground), findsOneWidget);
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(
      find.ancestor(of: find.text('segunda'), matching: find.byType(GlowBackground)),
      findsOneWidget,
    );
  });

  test('page transitions keep the platform timing', () {
    final defaults = const PageTransitionsTheme().builders;
    appTheme.pageTransitionsTheme.builders.forEach((platform, builder) {
      expect(builder, isA<GlowTransitionsBuilder>());
      expect(builder.transitionDuration, defaults[platform]!.transitionDuration);
      expect(builder.reverseTransitionDuration, defaults[platform]!.reverseTransitionDuration);
    });
  });

  testWidgets('login screen shows the school logo', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: appTheme, home: const LoginScreen()));
    expect(find.bySemanticsLabel('Educação Musical'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('pages keep buttons clear of the system bars, glow still fills the screen',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: appTheme,
      home: Scaffold(
        appBar: AppBar(title: const Text('Tela')),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: FilledButton(onPressed: () {}, child: const Text('Salvar')),
        ),
      ),
    ));

    expect(tester.getRect(find.byType(GlowBackground)), const Rect.fromLTWH(0, 0, 400, 800));
    expect(tester.getRect(find.byType(FilledButton)).bottom, lessThanOrEqualTo(800 - 48));
    expect(tester.getRect(find.byType(AppBar)).top, greaterThanOrEqualTo(24));
  });
}
