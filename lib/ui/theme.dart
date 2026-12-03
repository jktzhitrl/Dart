import 'package:flutter/material.dart';

import 'app_settings.dart';

/// Farben der App. Die Werte hängen von Farbthema und Hell/Dunkel ab und werden
/// über [apply] gesetzt (siehe `DartsApp`), damit auch Widgets ohne
/// `BuildContext`-Zugriff die aktuellen Farben verwenden.
class AppColors {
  static AppPalette _palette = AppPalette.green;
  static Brightness _brightness = Brightness.dark;

  static void apply(AppPalette palette, Brightness brightness) {
    _palette = palette;
    _brightness = brightness;
  }

  static bool get isDark => _brightness == Brightness.dark;

  static Color get background => isDark ? const Color(0xFF0A0E0B) : const Color(0xFFF2F6F3);
  static Color get surface => isDark ? const Color(0xFF121915) : const Color(0xFFFFFFFF);
  static Color get surfaceHigh => isDark ? const Color(0xFF1A241E) : const Color(0xFFE6EEE8);
  static Color get border => isDark ? const Color(0xFF22302A) : const Color(0xFFCCD8D0);
  static Color get text => isDark ? const Color(0xFFFFFFFF) : const Color(0xFF101A14);
  static Color get textDim => isDark ? const Color(0xFF9DB0A3) : const Color(0xFF5A6B60);
  static Color get accent => isDark ? _palette.accent : Color.lerp(_palette.accent, Colors.black, 0.28)!;
  static Color get accentDim => _palette.accentDim;
  static Color get warning => isDark ? const Color(0xFFF5B041) : const Color(0xFFB9770E);
  static Color get danger => isDark ? const Color(0xFFE74C3C) : const Color(0xFFC0392B);
}

/// Ermittelt aus Einstellung und Systemhelligkeit die tatsächliche Helligkeit.
Brightness resolveBrightness(ThemeMode mode, Brightness platform) => switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platform,
    };

/// Baut das Theme passend zu den (zuvor mit [AppColors.apply] gesetzten) Farben.
ThemeData buildTheme() {
  final brightness = AppColors.isDark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: brightness,
  ).copyWith(
    primary: AppColors.accent,
    onPrimary: AppColors.isDark ? Colors.black : Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    error: AppColors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.border),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.accentDim.withValues(alpha: AppColors.isDark ? 1 : 0.35),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.accentDim.withValues(alpha: AppColors.isDark ? 1 : 0.35),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    dividerColor: AppColors.border,
  );
}

/// Große, gut lesbare Ziffern mit festen Ziffernbreiten.
const TextStyle bigNumber = TextStyle(
  fontWeight: FontWeight.w800,
  fontFeatures: [FontFeature.tabularFigures()],
  height: 1.0,
);
