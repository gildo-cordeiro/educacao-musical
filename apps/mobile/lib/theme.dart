import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'domain/accent.dart';

/// Brand colors taken from the school's logo ("Educação Musical").
abstract final class BrandColors {
  static const gold = Color(0xFFF5B21B);
  static const goldLight = Color(0xFFFCD74B);
  static const goldDark = Color(0xFF7A5400);
  static const black = Color(0xFF0A0A0A);
  static const surface = Color(0xFF151515);
  static const surfaceHigh = Color(0xFF242424);
  static const outline = Color(0xFF6E6E6E);
  static const white = Color(0xFFF5F5F5);
  static const silver = Color(0xFFC4C4C4);

  /// Warm light at the top of every page (ADR 0016).
  static const glow = Color(0xFF3A2A05);

  /// Frosted-glass fill and border for cards, list rows and fields.
  static const glass = Color(0x0FFFFFFF);
  static const glassBorder = Color(0x1FFFFFFF);
}

/// Accent colors a school can pick in its settings. Any color is accepted: the theme
/// lightens one that doesn't read on the dark background (AA).
const schoolAccentPresets = <Color>[
  BrandColors.gold,
  Color(0xFFEF5350),
  Color(0xFFFF8A65),
  Color(0xFFEC407A),
  Color(0xFFBA68C8),
  Color(0xFF7986CB),
  Color(0xFF42A5F5),
  Color(0xFF26C6DA),
  Color(0xFF26A69A),
  Color(0xFF66BB6A),
  Color(0xFFAED581),
  Color(0xFFBDBDBD),
];

class SchoolGlow extends ThemeExtension<SchoolGlow> {
  const SchoolGlow(this.color);
  final Color color;

  @override
  SchoolGlow copyWith({Color? color}) => SchoolGlow(color ?? this.color);

  @override
  SchoolGlow lerp(SchoolGlow? other, double t) =>
      other == null ? this : SchoolGlow(Color.lerp(color, other.color, t)!);
}

class _Accent {
  const _Accent({
    required this.primary,
    required this.onPrimary,
    required this.container,
    required this.tertiary,
    required this.onTertiary,
    required this.glow,
  });

  final Color primary;
  final Color onPrimary;
  final Color container;
  final Color tertiary;
  final Color onTertiary;
  final Color glow;
}

const _goldAccent = _Accent(
  primary: BrandColors.gold,
  onPrimary: BrandColors.black,
  container: BrandColors.goldDark,
  tertiary: BrandColors.goldLight,
  onTertiary: BrandColors.black,
  glow: BrandColors.glow,
);

_Accent _accentFor(Color? chosen) {
  if (chosen == null || chosen == BrandColors.gold) return _goldAccent;
  final primary = readableAccent(chosen, black: BrandColors.black, glass: BrandColors.glass);
  final tertiary = Color.lerp(primary, BrandColors.white, 0.3)!;
  return _Accent(
    primary: primary,
    onPrimary: mostReadableOn(primary, BrandColors.black, BrandColors.white),
    container: containerOf(primary, onColor: BrandColors.white),
    tertiary: tertiary,
    onTertiary: mostReadableOn(tertiary, BrandColors.black, BrandColors.white),
    glow: glowOf(primary, BrandColors.black),
  );
}

ColorScheme _schemeFor(_Accent accent) => ColorScheme(
  brightness: Brightness.dark,
  primary: accent.primary,
  onPrimary: accent.onPrimary,
  primaryContainer: accent.container,
  onPrimaryContainer: BrandColors.white,
  secondary: BrandColors.silver,
  onSecondary: BrandColors.black,
  secondaryContainer: accent.primary,
  onSecondaryContainer: accent.onPrimary,
  tertiary: accent.tertiary,
  onTertiary: accent.onTertiary,
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: BrandColors.black,
  onSurface: BrandColors.white,
  onSurfaceVariant: BrandColors.silver,
  surfaceContainerLowest: BrandColors.black,
  surfaceContainerLow: Color(0xFF111111),
  surfaceContainer: BrandColors.surface,
  surfaceContainerHigh: Color(0xFF1C1C1C),
  surfaceContainerHighest: BrandColors.surfaceHigh,
  outline: BrandColors.outline,
  outlineVariant: Color(0xFF3A3A3A),
  inverseSurface: BrandColors.white,
  onInverseSurface: BrandColors.black,
  inversePrimary: accent.container,
);

const _fieldRadius = BorderRadius.all(Radius.circular(14));
const _cardRadius = BorderRadius.all(Radius.circular(16));
const _glassSide = BorderSide(color: BrandColors.glassBorder);
const _roundedButton = RoundedRectangleBorder(borderRadius: _fieldRadius);

/// Black page with a soft gold light coming from the top right.
class GlowBackground extends StatelessWidget {
  const GlowBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glow = Theme.of(context).extension<SchoolGlow>()?.color ?? BrandColors.glow;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.8, -1.1),
          radius: 1.3,
          colors: [glow, BrandColors.black],
          stops: const [0, 0.6],
        ),
      ),
      child: child,
    );
  }
}

/// Puts [GlowBackground] behind every page. Doing it per route, instead of once
/// under the Navigator, keeps pages opaque so they don't show through each other
/// during transitions.
///
/// The page sits inside a [SafeArea] so nothing is drawn under the status bar or
/// the phone's navigation bar (Android 15+ draws apps edge to edge), while the
/// glow still fills the whole screen behind those bars.
class GlowTransitionsBuilder extends PageTransitionsBuilder {
  const GlowTransitionsBuilder(this.inner);
  final PageTransitionsBuilder inner;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return inner.buildTransitions(
        route, context, animation, secondaryAnimation, GlowBackground(child: SafeArea(child: child)));
  }
}

/// Transparent system bars with light icons, so the glow shows behind them.
const appSystemUiStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

final ThemeData appTheme = buildTheme(null);

ThemeData buildTheme(Color? accentColor) {
  final accent = _accentFor(accentColor);
  return ThemeData(
    useMaterial3: true,
    colorScheme: _schemeFor(accent),
    extensions: [SchoolGlow(accent.glow)],
    fontFamily: 'Outfit',
    scaffoldBackgroundColor: Colors.transparent,
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final e in const PageTransitionsTheme().builders.entries)
        e.key: GlowTransitionsBuilder(e.value),
    }),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: BrandColors.white,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: 'Outfit', fontSize: 22, fontWeight: FontWeight.w600, color: BrandColors.white),
    ),
    cardTheme: const CardThemeData(
      color: BrandColors.glass,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: _cardRadius, side: _glassSide),
    ),
    listTileTheme: ListTileThemeData(iconColor: accent.primary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: BrandColors.glass,
      border: const OutlineInputBorder(borderRadius: _fieldRadius, borderSide: _glassSide),
      enabledBorder: const OutlineInputBorder(borderRadius: _fieldRadius, borderSide: _glassSide),
      focusedBorder: OutlineInputBorder(
        borderRadius: _fieldRadius,
        borderSide: BorderSide(color: accent.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: _roundedButton,
        textStyle: const TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), shape: _roundedButton),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: _roundedButton)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent.primary,
      foregroundColor: accent.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: _cardRadius),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: BrandColors.surfaceHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: BrandColors.surfaceHigh),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: BrandColors.surfaceHigh,
      contentTextStyle: const TextStyle(color: BrandColors.white),
      actionTextColor: accent.primary,
    ),
    chipTheme: const ChipThemeData(
      shape: StadiumBorder(),
      side: BorderSide(color: BrandColors.outline),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFF3A3A3A)),
  );
}
