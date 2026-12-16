import 'package:darts_tournament_manager/ui/app_settings.dart';
import 'package:darts_tournament_manager/ui/theme.dart';
import 'package:darts_tournament_manager/ui/widgets/club.dart';
import 'package:darts_tournament_manager/ui/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_flow_test.dart' as flow;

double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

/// Legt [top] mit seiner Deckkraft über [bottom].
Color over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.resetForTests();
    AppColors.apply(AppPalette.green, Brightness.dark);
  });

  group('Glas-Farben', () {
    test('Flächen sind durchscheinend, Overlays nahezu deckend', () {
      AppColors.apply(AppPalette.green, Brightness.dark, glass: true);
      expect(AppColors.isGlass, isTrue);
      expect(AppColors.surface.a, lessThan(0.6));
      expect(AppColors.surfaceHigh.a, lessThan(0.9));
      expect(AppColors.overlaySurface.a, greaterThan(0.9), reason: 'Dialoge müssen lesbar bleiben');
      AppColors.apply(AppPalette.green, Brightness.dark);
      expect(AppColors.isGlass, isFalse);
      expect(AppColors.surface.a, 1);
    });

    test('Text bleibt auf Glas über dem Hintergrund gut lesbar (alle Farbthemen, Hell/Dunkel)', () {
      final darkBase = const Color(0xFF0C1714);
      final lightBase = const Color(0xFFEAF5EF);
      for (final p in AppPalette.values) {
        for (final b in Brightness.values) {
          AppColors.apply(p, b, glass: true);
          // Ungünstigster Fall: Fläche über einem hellen Farbfleck der Palette
          final base = b == Brightness.dark ? over(p.accent.withValues(alpha: 0.45), darkBase) : over(p.accent.withValues(alpha: 0.38), lightBase);
          final card = over(AppColors.surface, base);
          expect(contrast(AppColors.text, card), greaterThan(b == Brightness.dark ? 4.5 : 7), reason: '$p $b text');
          expect(contrast(AppColors.textDim, card), greaterThan(3), reason: '$p $b dim');
          final dialog = over(AppColors.overlaySurface, base);
          expect(contrast(AppColors.text, dialog), greaterThan(10), reason: '$p $b dialog');
        }
      }
    });

    test('Glas-Einstellung wird gespeichert', () async {
      await AppSettings.instance.setGlass(true);
      AppSettings.resetForTests();
      expect(AppSettings.instance.glass, isFalse);
      await AppSettings.instance.load();
      expect(AppSettings.instance.glass, isTrue);
    });

    test('Theme im Glas-Stil: transparenter Hintergrund, rundere Flächen', () {
      AppColors.apply(AppPalette.blue, Brightness.dark, glass: true);
      final t = buildTheme();
      expect(t.scaffoldBackgroundColor, Colors.transparent);
      expect(t.appBarTheme.backgroundColor, Colors.transparent);
      expect(t.colorScheme.secondaryContainer.a, lessThan(0.5));
      AppColors.apply(AppPalette.blue, Brightness.dark);
      expect(buildTheme().scaffoldBackgroundColor, AppColors.background);
    });
  });

  group('Vereinsdesign als Standard', () {
    test('Gerät ohne gespeicherte Auswahl startet im Vereinsdesign', () async {
      expect(AppSettings.defaultStyle, AppStyle.club);
      AppSettings.resetToDefaults();
      SharedPreferences.setMockInitialValues({});
      await AppSettings.instance.load();
      expect(AppSettings.instance.club, isTrue);
      expect(AppSettings.instance.glass, isFalse);
    });

    test('alte Glas-Auswahl wechselt ins Vereinsdesign, neue Auswahl bleibt erhalten', () async {
      SharedPreferences.setMockInitialValues({'ui_glass': true});
      AppSettings.resetToDefaults();
      await AppSettings.instance.load();
      expect(AppSettings.instance.club, isTrue);
      SharedPreferences.setMockInitialValues({'ui_style': 'glass'});
      AppSettings.resetToDefaults();
      await AppSettings.instance.load();
      expect(AppSettings.instance.glass, isTrue);
    });

    test('Vereinsfarben: Navy/Gelb, gut lesbar, Oswald für Überschriften', () {
      for (final b in Brightness.values) {
        AppColors.apply(AppPalette.green, b, club: true, glass: true);
        expect(AppColors.isGlass, isFalse);
        final t = buildTheme();
        expect(t.appBarTheme.backgroundColor, AppColors.navy);
        expect(t.textTheme.titleLarge?.fontFamily, 'Oswald');
        expect(contrast(AppColors.text, AppColors.surface), greaterThan(7), reason: '$b text');
        expect(contrast(AppColors.textDim, AppColors.surface), greaterThan(4.5), reason: '$b dim');
        expect(contrast(AppColors.onAccent, AppColors.accent), greaterThan(4.5), reason: '$b accent');
      }
      AppColors.apply(AppPalette.green, Brightness.dark);
    });

    testWidgets('App startet ohne Speicher im Vereinsdesign mit Wappen', (t) async {
      AppSettings.resetToDefaults();
      await flow.startApp(t, size: const Size(390, 844));
      expect(AppColors.isClub, isTrue);
      expect(find.byType(ClubBackground), findsOneWidget);
      expect(find.byType(ClubLogo), findsWidgets);
      await flow.login(t, 'Alice');
      expect(find.byType(ClubBrand), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Glas-Widgets', () {
    testWidgets('GlassCard ist im Standardstil eine normale Karte', (t) async {
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const Scaffold(body: GlassCard(child: Text('Hallo')))));
      expect(find.byType(Card), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('GlassCard im Glas-Stil: unscharf, Taps in ListTile funktionieren', (t) async {
      AppColors.apply(AppPalette.green, Brightness.dark, glass: true);
      var taps = 0;
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Stack(children: [
            const Positioned.fill(child: GlassBackground()),
            Center(child: GlassCard(child: ListTile(title: const Text('Tippen'), onTap: () => taps++))),
          ]),
        ),
      ));
      await t.pumpAndSettle();
      expect(find.byType(Card), findsNothing);
      expect(find.byType(BackdropFilter), findsWidgets);
      await t.tap(find.text('Tippen'));
      expect(taps, 1);
      expect(t.takeException(), isNull);
    });

    testWidgets('GlassCard mit Farbe (Hervorhebung) zeigt Inhalt', (t) async {
      AppColors.apply(AppPalette.green, Brightness.light, glass: true);
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: GlassCard(color: AppColors.accentDim, child: const Text('Sieger'))),
      ));
      expect(find.text('Sieger'), findsOneWidget);
    });
  });

  group('App im Glas-Stil', () {
    testWidgets('Umschalten in den Einstellungen: Hintergrund, Karten, Navigation', (t) async {
      await flow.startApp(t, size: const Size(390, 844));
      await flow.login(t, 'Alice');
      expect(find.byType(GlassBackground), findsNothing);
      await t.tap(find.text('Einstellungen'));
      await flow.settle(t);
      await t.ensureVisible(find.byKey(const Key('style-glass')));
      await t.tap(find.byKey(const Key('style-glass')));
      await flow.settle(t);
      expect(AppSettings.instance.glass, isTrue);
      expect(AppColors.isGlass, isTrue);
      expect(find.byType(GlassBackground), findsOneWidget);
      expect(find.byType(BackdropFilter), findsWidgets);
      // Navigation funktioniert weiter
      await t.tap(find.text('Turniere'));
      await flow.settle(t);
      expect(find.byKey(const Key('joinByCode')), findsOneWidget);
      // zurück zum Standardstil
      await t.tap(find.text('Einstellungen'));
      await flow.settle(t);
      await t.ensureVisible(find.byKey(const Key('style-standard')));
      await t.tap(find.byKey(const Key('style-standard')));
      await flow.settle(t);
      expect(find.byType(GlassBackground), findsNothing);
      expect(t.takeException(), isNull);
    });

    for (final l in ScoreLayout.values) {
      testWidgets('Spielansicht im Glas-Stil, Layout ${l.label}: ohne Fehler', (t) async {
        await AppSettings.instance.setGlass(true);
        await AppSettings.instance.setLayout(l);
        await flow.startApp(t, size: const Size(1100, 900));
        await flow.login(t, 'Alice');
        await flow.newMatch(t);
        expect(find.byKey(const Key('player-card-0')), findsOneWidget);
        expect(find.byType(BackdropFilter), findsWidgets);
        expect(t.takeException(), isNull);
      });
    }
  });
}
