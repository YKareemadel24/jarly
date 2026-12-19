/// Theme palette for the redesign: warm paper in light mode, Night shelf in
/// dark mode. Each token is a light/dark pair; jar accents stay recognizable
/// in both.
library;

import 'package:flutter/material.dart';

class Palette {
  const Palette({
    required this.primary,
    required this.background,
    required this.surface,
    required this.foreground,
    required this.muted,
    required this.border,
    required this.success,
    required this.warning,
    required this.error,
  });

  final Color primary;
  final Color background;
  final Color surface;
  final Color foreground;
  final Color muted;
  final Color border;
  final Color success;
  final Color warning;
  final Color error;

  static const Palette light = Palette(
    primary: Color(0xFF22302B),
    background: Color(0xFFF6F0E4),
    surface: Color(0xFFFFFDF7),
    foreground: Color(0xFF22302B),
    muted: Color(0xFF626657),
    border: Color(0xFFE3DDD0),
    success: Color(0xFF0E7A62),
    warning: Color(0xFF9A5B00),
    error: Color(0xFFB3403B),
  );

  static const Palette dark = Palette(
    primary: Color(0xFF108068),
    background: Color(0xFF101A24),
    surface: Color(0xFF182635),
    foreground: Color(0xFFEEF2EC),
    muted: Color(0xFF93A3AD),
    border: Color(0xFF2A3A4A),
    success: Color(0xFF3FD3AE),
    warning: Color(0xFFF5B942),
    error: Color(0xFFE98C85),
  );

  static Palette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}
