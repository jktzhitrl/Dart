import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Farbthemen (Akzentfarben).
enum AppPalette {
  green('Grün', Color(0xFF2ECC71), Color(0xFF1E8449)),
  blue('Blau', Color(0xFF3FA9F5), Color(0xFF1F6FB0)),
  red('Rot', Color(0xFFFF5C5C), Color(0xFFB03A3A)),
  gold('Gold', Color(0xFFF5C542), Color(0xFFA9831B));

  final String label;
  final Color accent;
  final Color accentDim;
  const AppPalette(this.label, this.accent, this.accentDim);
}

/// Darstellung des Scoreboards.
enum ScoreLayout {
  /// Große Karten je Spieler (Standard).
  classic('Klassisch', Icons.view_agenda_outlined),

  /// Kompakte Zeilen – passt auch bei vielen Spielern oder kleinen Bildschirmen.
  compact('Kompakt', Icons.table_rows_outlined),

  /// Breitbild mit sehr großen Ziffern (Fernseher/Beamer).
  wide('Breitbild', Icons.tv),

  /// Arena: breite Spielerzeilen mit großen Restpunkten, Dart-Feldern der Aufnahme,
  /// Leg-Anzeige und Checkout-Leiste (angelehnt an Turnier-Scoreboards im Stil von Autodarts).
  arena('Arena', Icons.sports_score);

  final String label;
  final IconData icon;
  const ScoreLayout(this.label, this.icon);
}

/// Persönliche Darstellungs-Einstellungen (pro Gerät gespeichert).
///
/// Bewusst ein Singleton: Das Scoreboard und die Farben müssen ohne
/// Provider-Kontext darauf zugreifen können.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  /// Standardwerte für Geräte ohne gespeicherte Auswahl: Der Glas-Stil ist an.
  static const bool defaultGlass = true;

  /// Setzt auf die Standardwerte der App zurück (Glas an).
  static void resetToDefaults() {
    resetForTests();
    instance._glass = defaultGlass;
  }

  /// Für Tests: schlichte Basiswerte (Standard-Stil, damit Widget-Tests ohne Unschärfe laufen).
  static void resetForTests() {
    final s = instance;
    s._palette = AppPalette.green;
    s._themeMode = ThemeMode.dark;
    s._layout = ScoreLayout.classic;
    s._animations = true;
    s._liveGrid = false;
    s._glass = false;
  }

  AppPalette _palette = AppPalette.green;
  ThemeMode _themeMode = ThemeMode.dark;
  ScoreLayout _layout = ScoreLayout.classic;
  bool _animations = true;
  bool _liveGrid = false;
  bool _glass = defaultGlass;

  AppPalette get palette => _palette;
  ThemeMode get themeMode => _themeMode;
  ScoreLayout get layout => _layout;
  bool get animations => _animations;

  /// Glas-Stil: durchscheinende, unscharfe Flächen auf farbigem Hintergrund.
  bool get glass => _glass;

  /// Live-Übersicht als Raster (mehrere Spiele nebeneinander).
  bool get liveGrid => _liveGrid;

  /// Dauer für Animationen; ohne Animationen sofort.
  Duration duration([int ms = 400]) => _animations ? Duration(milliseconds: ms) : Duration.zero;

  static const _kPalette = 'ui_palette';
  static const _kMode = 'ui_mode';
  static const _kLayout = 'ui_layout';
  static const _kAnim = 'ui_anim';
  static const _kGrid = 'ui_live_grid';
  static const _kGlass = 'ui_glass';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _palette = AppPalette.values.asNameMap()[p.getString(_kPalette)] ?? _palette;
      _themeMode = ThemeMode.values.asNameMap()[p.getString(_kMode)] ?? _themeMode;
      _layout = ScoreLayout.values.asNameMap()[p.getString(_kLayout)] ?? _layout;
      _animations = p.getBool(_kAnim) ?? _animations;
      _liveGrid = p.getBool(_kGrid) ?? _liveGrid;
      _glass = p.getBool(_kGlass) ?? _glass;
      notifyListeners();
    } catch (_) {
      // Ohne Speicher gelten die Standardwerte.
    }
  }

  Future<void> _save(Future<void> Function(SharedPreferences p) write) async {
    notifyListeners();
    try {
      await write(await SharedPreferences.getInstance());
    } catch (_) {}
  }

  Future<void> setPalette(AppPalette v) {
    _palette = v;
    return _save((p) => p.setString(_kPalette, v.name));
  }

  Future<void> setThemeMode(ThemeMode v) {
    _themeMode = v;
    return _save((p) => p.setString(_kMode, v.name));
  }

  Future<void> setLayout(ScoreLayout v) {
    _layout = v;
    return _save((p) => p.setString(_kLayout, v.name));
  }

  Future<void> setAnimations(bool v) {
    _animations = v;
    return _save((p) => p.setBool(_kAnim, v));
  }

  Future<void> setLiveGrid(bool v) {
    _liveGrid = v;
    return _save((p) => p.setBool(_kGrid, v));
  }

  Future<void> setGlass(bool v) {
    _glass = v;
    return _save((p) => p.setBool(_kGlass, v));
  }
}
