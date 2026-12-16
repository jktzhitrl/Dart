import 'package:flutter/material.dart';

import 'app_settings.dart';

/// Farben der App. Die Werte hängen von Farbthema und Hell/Dunkel ab und werden
/// über [apply] gesetzt (siehe `DartsApp`), damit auch Widgets ohne
/// `BuildContext`-Zugriff die aktuellen Farben verwenden.
class AppColors {
  static AppPalette _palette = AppPalette.green;
  static Brightness _brightness = Brightness.dark;
  static bool _glass = false;
  static bool _club = false;

  static void apply(AppPalette palette, Brightness brightness, {bool glass = false, bool club = false}) {
    _palette = palette;
    _brightness = brightness;
    _club = club;
    _glass = glass && !club;
  }

  static bool get isDark => _brightness == Brightness.dark;

  /// Glas-Stil aktiv: Flächen sind durchscheinend (siehe `widgets/glass.dart`).
  static bool get isGlass => _glass;

  /// Vereinsdesign der HSG Wolfen 2000 aktiv (Navy/Gelb, Oswald).
  static bool get isClub => _club;

  // Vereinsfarben wie auf der Webseite (CSS-Variablen --navy, --gelb …).
  static const navy = Color(0xFF0B1D4D);
  static const navy2 = Color(0xFF102A6B);
  static const navy3 = Color(0xFF1B3A8A);
  static const nacht = Color(0xFF06112E);
  static const gelb = Color(0xFFF7C600);
  static const grau = Color(0xFFB9C3DD);

  /// Schrift für Überschriften und große Ziffern im Vereinsdesign.
  static String? get headingFont => _club ? 'Oswald' : null;

  static Color get background => _club
      ? (isDark ? navy : const Color(0xFFEEF1F8))
      : isDark ? const Color(0xFF0A0E0B) : const Color(0xFFF2F6F3);
  static Color get surface => _club
      ? (isDark ? navy2 : Colors.white)
      : _glass
      ? (isDark ? Color.alphaBlend(Colors.white.withValues(alpha: 0.08), Colors.black.withValues(alpha: 0.3)) : Colors.white.withValues(alpha: 0.6))
      : (isDark ? const Color(0xFF121915) : const Color(0xFFFFFFFF));
  static Color get surfaceHigh => _club
      ? (isDark ? navy3 : const Color(0xFFE2E8F5))
      : _glass
      ? (isDark ? Color.alphaBlend(Colors.white.withValues(alpha: 0.14), Colors.black.withValues(alpha: 0.3)) : Colors.white.withValues(alpha: 0.78))
      : (isDark ? const Color(0xFF1A241E) : const Color(0xFFE6EEE8));
  static Color get border => _club
      ? (isDark ? const Color(0xFF26468F) : const Color(0xFFC5CFE6))
      : _glass
      ? Colors.white.withValues(alpha: isDark ? 0.24 : 0.9)
      : (isDark ? const Color(0xFF22302A) : const Color(0xFFCCD8D0));

  /// Deckende Variante der Flächenfarbe für Overlays (Dialoge, Menüs), die auch im
  /// Glas-Stil gut lesbar sein müssen.
  static Color get overlaySurface => _club
      ? (isDark ? navy2 : Colors.white)
      : isDark
      ? (_glass ? const Color(0xF2182420) : const Color(0xFF121915))
      : (_glass ? const Color(0xF2F6FAF7) : const Color(0xFFFFFFFF));
  static Color get text => isDark ? const Color(0xFFFFFFFF) : (_club ? navy : const Color(0xFF101A14));
  static Color get textDim => _club
      ? (isDark ? grau : const Color(0xFF46557D))
      : isDark
      ? (_glass ? const Color(0xFFC3D2C8) : const Color(0xFF9DB0A3))
      : (_glass ? const Color(0xFF3E4E45) : const Color(0xFF5A6B60));
  static Color get accent => _club
      ? (isDark ? gelb : navy2)
      : isDark ? _palette.accent : Color.lerp(_palette.accent, Colors.black, 0.28)!;
  static Color get accentDim => _club ? (isDark ? const Color(0xFF8A6F00) : gelb) : _palette.accentDim;

  /// Textfarbe auf [accent]-Flächen.
  static Color get onAccent => _club ? (isDark ? navy : Colors.white) : (isDark ? Colors.black : Colors.white);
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
  if (AppColors.isClub) return _clubTheme();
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

/// Vereinsdesign der HSG Wolfen 2000: Navy-Flächen, gelbe Akzente, Oswald für
/// Überschriften, Inter für Fließtext, kantige Ecken wie auf der Webseite.
ThemeData _clubTheme() {
  final dark = AppColors.isDark;
  final brightness = dark ? Brightness.dark : Brightness.light;
  const navy = AppColors.navy, gelb = AppColors.gelb;
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.navy2, brightness: brightness).copyWith(
    primary: AppColors.accent,
    onPrimary: AppColors.onAccent,
    secondary: gelb,
    onSecondary: navy,
    secondaryContainer: dark ? AppColors.navy3 : const Color(0xFFFFF1B3),
    onSecondaryContainer: dark ? Colors.white : navy,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textDim,
    surfaceContainerHighest: AppColors.surfaceHigh,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainer: AppColors.surface,
    outline: AppColors.border,
    outlineVariant: AppColors.border,
    error: AppColors.danger,
  );
  final base = ThemeData(useMaterial3: true, brightness: brightness, fontFamily: 'Inter');
  TextStyle? h(TextStyle? s, {double spacing = 0.6}) =>
      s?.copyWith(fontFamily: 'Oswald', fontWeight: FontWeight.w700, letterSpacing: spacing, color: AppColors.text);
  final text = base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text).copyWith(
        displayLarge: h(base.textTheme.displayLarge),
        displayMedium: h(base.textTheme.displayMedium),
        displaySmall: h(base.textTheme.displaySmall),
        headlineLarge: h(base.textTheme.headlineLarge),
        headlineMedium: h(base.textTheme.headlineMedium),
        headlineSmall: h(base.textTheme.headlineSmall),
        titleLarge: h(base.textTheme.titleLarge),
        titleMedium: h(base.textTheme.titleMedium, spacing: 0.8)?.copyWith(fontWeight: FontWeight.w600),
      );
  const corner = BorderRadius.all(Radius.circular(6));
  const buttonCorner = BorderRadius.all(Radius.circular(4));
  const label = TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, letterSpacing: 0.8);
  final navLabel = WidgetStateProperty.resolveWith<TextStyle>((s) => TextStyle(
        fontFamily: 'Oswald',
        fontSize: 12.5,
        letterSpacing: 0.6,
        fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        color: s.contains(WidgetState.selected) ? gelb : AppColors.grau,
      ));
  return base.copyWith(
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: AppColors.overlaySurface,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: corner, side: BorderSide(color: AppColors.border)),
    ),
    // Kopfzeile wie auf der Webseite: Navy mit gelber Linie unten.
    appBarTheme: const AppBarTheme(
      backgroundColor: navy,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: gelb, width: 3)),
      titleTextStyle: TextStyle(
          fontFamily: 'Oswald', fontWeight: FontWeight.w700, fontSize: 22, letterSpacing: 0.8, color: Colors.white),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: gelb,
      unselectedLabelColor: AppColors.grau,
      indicatorColor: gelb,
      dividerColor: Colors.transparent,
      labelStyle: TextStyle(fontFamily: 'Oswald', fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0.8),
      unselectedLabelStyle: TextStyle(fontFamily: 'Oswald', fontWeight: FontWeight.w500, fontSize: 15, letterSpacing: 0.8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.nacht,
      indicatorColor: gelb,
      indicatorShape: const RoundedRectangleBorder(borderRadius: buttonCorner),
      labelTextStyle: navLabel,
      iconTheme: WidgetStateProperty.resolveWith((s) =>
          IconThemeData(color: s.contains(WidgetState.selected) ? navy : AppColors.grau)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: AppColors.nacht,
      indicatorColor: gelb,
      indicatorShape: const RoundedRectangleBorder(borderRadius: buttonCorner),
      selectedIconTheme: const IconThemeData(color: navy),
      unselectedIconTheme: const IconThemeData(color: AppColors.grau),
      selectedLabelTextStyle: const TextStyle(fontFamily: 'Oswald', fontWeight: FontWeight.w700, color: gelb, letterSpacing: 0.6),
      unselectedLabelTextStyle: const TextStyle(fontFamily: 'Oswald', fontWeight: FontWeight.w500, color: AppColors.grau, letterSpacing: 0.6),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.overlaySurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: corner, side: BorderSide(color: AppColors.border)),
      titleTextStyle: TextStyle(fontFamily: 'Oswald', fontWeight: FontWeight.w700, fontSize: 22, color: AppColors.text),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.overlaySurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: corner, side: BorderSide(color: AppColors.border)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.overlaySurface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(8))),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: gelb,
      contentTextStyle: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: navy),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: buttonCorner),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? gelb : AppColors.navy2,
        foregroundColor: dark ? navy : Colors.white,
        minimumSize: const Size(64, 52),
        shape: const RoundedRectangleBorder(borderRadius: buttonCorner),
        textStyle: label.copyWith(fontSize: 17),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: const RoundedRectangleBorder(borderRadius: buttonCorner),
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: const Size(64, 52),
        side: BorderSide(color: AppColors.text.withValues(alpha: 0.85), width: 2),
        shape: const RoundedRectangleBorder(borderRadius: buttonCorner),
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.accent, textStyle: label),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: gelb,
        selectedForegroundColor: navy,
        foregroundColor: AppColors.text,
        side: BorderSide(color: AppColors.border),
        shape: const RoundedRectangleBorder(borderRadius: buttonCorner),
        textStyle: label.copyWith(fontSize: 13),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const RoundedRectangleBorder(borderRadius: buttonCorner),
      side: BorderSide(color: AppColors.border),
      selectedColor: gelb,
      checkmarkColor: navy,
      labelStyle: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: AppColors.text),
      secondaryLabelStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, color: navy),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? navy : AppColors.grau),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? gelb : AppColors.surfaceHigh),
      trackOutlineColor: WidgetStateProperty.all(AppColors.border),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: gelb),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: gelb,
      foregroundColor: navy,
      shape: RoundedRectangleBorder(borderRadius: buttonCorner),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      border: const OutlineInputBorder(borderRadius: buttonCorner, borderSide: BorderSide.none),
      focusedBorder: const OutlineInputBorder(borderRadius: buttonCorner, borderSide: BorderSide(color: gelb, width: 2)),
    ),
    listTileTheme: ListTileThemeData(iconColor: AppColors.textDim),
    dividerColor: AppColors.border,
    dividerTheme: DividerThemeData(color: AppColors.border),
  );
}

/// Große, gut lesbare Ziffern mit festen Ziffernbreiten.
const TextStyle bigNumber = TextStyle(
  fontWeight: FontWeight.w800,
  fontFeatures: [FontFeature.tabularFigures()],
  height: 1.0,
);
