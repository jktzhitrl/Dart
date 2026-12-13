import 'package:flutter/material.dart';

import 'app_settings.dart';

/// Farben der App. Die Werte hängen von Farbthema und Hell/Dunkel ab und werden
/// über [apply] gesetzt (siehe `DartsApp`), damit auch Widgets ohne
/// `BuildContext`-Zugriff die aktuellen Farben verwenden.
class AppColors {
  static AppPalette _palette = AppPalette.green;
  static Brightness _brightness = Brightness.dark;
  static bool _glass = false;

  static void apply(AppPalette palette, Brightness brightness, {bool glass = false}) {
    _palette = palette;
    _brightness = brightness;
    _glass = glass;
  }

  static bool get isDark => _brightness == Brightness.dark;

  /// Glas-Stil aktiv: Flächen sind durchscheinend (siehe `widgets/glass.dart`).
  static bool get isGlass => _glass;

  static Color get background => isDark ? const Color(0xFF0A0E0B) : const Color(0xFFF2F6F3);
  static Color get surface => _glass
      ? (isDark ? Color.alphaBlend(Colors.white.withValues(alpha: 0.08), Colors.black.withValues(alpha: 0.3)) : Colors.white.withValues(alpha: 0.6))
      : (isDark ? const Color(0xFF121915) : const Color(0xFFFFFFFF));
  static Color get surfaceHigh => _glass
      ? (isDark ? Color.alphaBlend(Colors.white.withValues(alpha: 0.14), Colors.black.withValues(alpha: 0.3)) : Colors.white.withValues(alpha: 0.78))
      : (isDark ? const Color(0xFF1A241E) : const Color(0xFFE6EEE8));
  static Color get border => _glass
      ? Colors.white.withValues(alpha: isDark ? 0.24 : 0.9)
      : (isDark ? const Color(0xFF22302A) : const Color(0xFFCCD8D0));

  /// Deckende Variante der Flächenfarbe für Overlays (Dialoge, Menüs), die auch im
  /// Glas-Stil gut lesbar sein müssen.
  static Color get overlaySurface => isDark
      ? (_glass ? const Color(0xF2182420) : const Color(0xFF121915))
      : (_glass ? const Color(0xF2F6FAF7) : const Color(0xFFFFFFFF));
  static Color get text => isDark ? const Color(0xFFFFFFFF) : const Color(0xFF101A14);
  static Color get textDim => isDark
      ? (_glass ? const Color(0xFFC3D2C8) : const Color(0xFF9DB0A3))
      : (_glass ? const Color(0xFF3E4E45) : const Color(0xFF5A6B60));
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
    secondaryContainer: AppColors.isGlass ? Colors.white.withValues(alpha: AppColors.isDark ? 0.16 : 0.7) : null,
    onSecondaryContainer: AppColors.isGlass ? AppColors.text : null,
    surfaceContainerHighest: AppColors.isGlass ? Colors.white.withValues(alpha: AppColors.isDark ? 0.14 : 0.8) : null,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.isGlass ? Colors.transparent : AppColors.background,
    canvasColor: AppColors.isGlass ? AppColors.overlaySurface : null,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppColors.isGlass ? 24 : 18),
        side: BorderSide(color: AppColors.border),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.isGlass ? Colors.transparent : AppColors.background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.isGlass ? Colors.transparent : AppColors.surface,
      indicatorColor: AppColors.isGlass
          ? AppColors.accent.withValues(alpha: 0.3)
          : AppColors.accentDim.withValues(alpha: AppColors.isDark ? 1 : 0.35),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: AppColors.isGlass ? Colors.transparent : AppColors.surface,
      indicatorColor: AppColors.isGlass
          ? AppColors.accent.withValues(alpha: 0.3)
          : AppColors.accentDim.withValues(alpha: AppColors.isDark ? 1 : 0.35),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.overlaySurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppColors.isGlass ? 28 : 24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.overlaySurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.overlaySurface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppColors.isGlass ? 18 : 14)),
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
