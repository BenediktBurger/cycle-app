import 'package:material_ui/material_ui.dart';

/// INER logo colors; the tokens to update when INER confirms its palette.
const Color inerBrandBlue = Color(0xFF2F529F);
const Color inerBrandRed = Color(0xFFBF0D0D);

ThemeData buildAppTheme(Brightness brightness) => ThemeData(
  colorScheme: _colorScheme(brightness),
  // Slimmer than Material's default to leave more room for content.
  appBarTheme: const AppBarTheme(toolbarHeight: 48),
  // Below the finger by default would hide long-press tooltips.
  tooltipTheme: const TooltipThemeData(preferBelow: false),
);

ColorScheme _colorScheme(Brightness brightness) {
  final base = ColorScheme.fromSeed(
    seedColor: inerBrandBlue,
    brightness: brightness,
  );
  if (brightness == Brightness.light) {
    return base.copyWith(
      primary: inerBrandBlue,
      onPrimary: Colors.white,
      secondary: inerBrandRed,
      onSecondary: Colors.white,
      error: inerBrandRed,
      onError: Colors.white,
    );
  }
  final accent = ColorScheme.fromSeed(
    seedColor: inerBrandRed,
    brightness: Brightness.dark,
  );
  final accentColor = accent.primary;
  final onAccentColor = accent.onPrimary;
  return base.copyWith(
    secondary: accentColor,
    onSecondary: onAccentColor,
    error: accentColor,
    onError: onAccentColor,
  );
}
