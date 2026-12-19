/// MaterialApp themes built from the redesign token palette with offline
/// bundled Instrument Sans (body) and Bricolage Grotesque (display) fonts.
library;

import 'package:flutter/material.dart';

import '../core/theme/palette.dart';

const String _displayFont = 'Bricolage Grotesque';
const String _bodyFont = 'Instrument Sans';

ThemeData buildAppTheme(Palette p, Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.primary,
    onPrimary: p.background,
    secondary: p.primary,
    onSecondary: p.background,
    surface: p.surface,
    onSurface: p.foreground,
    error: p.error,
    onError: p.background,
    outline: p.border,
    surfaceContainerHighest: p.surface,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    splashFactory: InkSparkle.splashFactory,
    fontFamily: _bodyFont,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.background : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.success : p.border,
      ),
      trackOutlineColor: WidgetStateProperty.all(Color(0x00000000)),
    ),
    textTheme: TextTheme(
      displaySmall: TextStyle(
        fontFamily: _displayFont,
        fontWeight: FontWeight.w800,
        color: p.foreground,
      ),
      headlineMedium: TextStyle(
        fontFamily: _displayFont,
        fontWeight: FontWeight.w800,
        color: p.foreground,
      ),
      headlineSmall: TextStyle(
        fontFamily: _displayFont,
        fontWeight: FontWeight.w800,
        color: p.foreground,
      ),
      titleLarge: TextStyle(
        fontFamily: _displayFont,
        fontWeight: FontWeight.w700,
        color: p.foreground,
        fontSize: 20,
      ),
      bodyMedium: TextStyle(color: p.foreground, fontSize: 14),
      bodySmall: TextStyle(color: p.muted, fontSize: 12),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: isDark ? p.surface : p.foreground,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(
        color: isDark ? p.foreground : p.background,
        fontSize: 12,
      ),
    ),
  );
}
