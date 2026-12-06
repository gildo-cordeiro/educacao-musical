import 'package:material_ui/material_ui.dart';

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
}

const _scheme = ColorScheme(
  brightness: Brightness.dark,
  primary: BrandColors.gold,
  onPrimary: BrandColors.black,
  primaryContainer: BrandColors.goldDark,
  onPrimaryContainer: BrandColors.white,
  secondary: BrandColors.silver,
  onSecondary: BrandColors.black,
  secondaryContainer: BrandColors.goldDark,
  onSecondaryContainer: BrandColors.white,
  tertiary: BrandColors.goldLight,
  onTertiary: BrandColors.black,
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
  inversePrimary: BrandColors.goldDark,
);

final ThemeData appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: _scheme,
  scaffoldBackgroundColor: _scheme.surface,
  appBarTheme: const AppBarTheme(
    backgroundColor: BrandColors.black,
    foregroundColor: BrandColors.white,
    surfaceTintColor: Colors.transparent,
    centerTitle: false,
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
    focusedBorder: OutlineInputBorder(
      borderSide: BorderSide(color: BrandColors.gold, width: 2),
    ),
  ),
  floatingActionButtonTheme: const FloatingActionButtonThemeData(
    backgroundColor: BrandColors.gold,
    foregroundColor: BrandColors.black,
  ),
  snackBarTheme: const SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: BrandColors.surfaceHigh,
    contentTextStyle: TextStyle(color: BrandColors.white),
    actionTextColor: BrandColors.gold,
  ),
  chipTheme: const ChipThemeData(
    side: BorderSide(color: BrandColors.outline),
  ),
  dividerTheme: const DividerThemeData(color: Color(0xFF3A3A3A)),
);
