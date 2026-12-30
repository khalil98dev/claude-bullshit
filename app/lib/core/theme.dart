import 'package:flutter/material.dart';

/// DIN-style lettering, as on calendars and timetables. Ships with Windows.
const displayFont = 'Bahnschrift';

const _light = ColorScheme.light(
  primary: Color(0xFF0E6670),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFCBE5E6),
  onPrimaryContainer: Color(0xFF07363C),
  secondary: Color(0xFF44606A),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFCBE5E6),
  onSecondaryContainer: Color(0xFF07363C),
  tertiary: Color(0xFFD08A0B),
  onTertiary: Colors.white,
  error: Color(0xFFC2364B),
  onError: Colors.white,
  surface: Colors.white,
  onSurface: Color(0xFF172A32),
  onSurfaceVariant: Color(0xFF53666F),
  surfaceContainerLow: Color(0xFFEDF3F4),
  surfaceContainer: Color(0xFFE4ECEE),
  surfaceContainerHigh: Color(0xFFF6F9FA),
  surfaceContainerHighest: Color(0xFFDCE6E9),
  outline: Color(0xFF82969F),
  outlineVariant: Color(0xFFD3DEE2),
);

const _dark = ColorScheme.dark(
  primary: Color(0xFF74C7CF),
  onPrimary: Color(0xFF00363C),
  primaryContainer: Color(0xFF1C4F57),
  onPrimaryContainer: Color(0xFFD0EFF1),
  secondary: Color(0xFFAFC6CF),
  onSecondary: Color(0xFF1A3039),
  secondaryContainer: Color(0xFF1C4F57),
  onSecondaryContainer: Color(0xFFD0EFF1),
  tertiary: Color(0xFFF0B548),
  onTertiary: Color(0xFF3F2A00),
  error: Color(0xFFFF8E9B),
  onError: Color(0xFF5A0A18),
  surface: Color(0xFF1B2A32),
  onSurface: Color(0xFFE5EDF0),
  onSurfaceVariant: Color(0xFFA9BAC2),
  surfaceContainerLow: Color(0xFF132027),
  surfaceContainer: Color(0xFF22343D),
  surfaceContainerHigh: Color(0xFF22343D),
  surfaceContainerHighest: Color(0xFF2D414B),
  outline: Color(0xFF7D919A),
  outlineVariant: Color(0xFF344953),
);

final lightTheme = _build(_light);
final darkTheme = _build(_dark);

ThemeData _build(ColorScheme colors) {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  final base = ThemeData(
    colorScheme: colors,
    fontFamily: 'Segoe UI Variable',
    fontFamilyFallback: const ['Segoe UI'],
    visualDensity: VisualDensity.standard,
  );
  TextStyle? display(TextStyle? style, double size) =>
      style?.copyWith(fontFamily: displayFont, fontSize: size, height: 1.2);
  return base.copyWith(
    scaffoldBackgroundColor: colors.surfaceContainerLow,
    textTheme: base.textTheme.copyWith(
      headlineMedium: display(base.textTheme.headlineMedium, 30),
      titleLarge: display(base.textTheme.titleLarge, 22),
      titleSmall: display(base.textTheme.titleSmall, 15),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(64, 44),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(64, 44),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: shape,
        minimumSize: const Size(64, 44),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      width: 440,
    ),
  );
}
