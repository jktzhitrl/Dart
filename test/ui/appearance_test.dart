import 'package:darts_tournament_manager/core/models/dart_throw.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:darts_tournament_manager/ui/app_settings.dart';
import 'package:darts_tournament_manager/ui/theme.dart';
import 'package:darts_tournament_manager/ui/widgets/scoreboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_flow_test.dart' as flow;

MatchRecord matchWith(List<List<String>> visits) {
  var m = MatchFactory.create(
    gameType: GameType.x501,
    players: const [MatchPlayer('a', 'Anna Beispiel'), MatchPlayer('b', 'Ben')],
  );
  var x = m.x01!;
  for (final v in visits) {
    x = x.submitDarts(v.map(DartThrow.parse).toList());
  }
  m = m.copyWith(x01: x);
  return m;
}

Future<void> pumpBoard(WidgetTester t, MatchRecord m, {ScoreLayout? layout}) async {
  t.view.physicalSize = const Size(1000, 1400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: buildTheme(),
    home: Scaffold(body: SingleChildScrollView(child: ScoreboardView(match: m, layoutOverride: layout))),
  ));
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.resetForTests();
    AppColors.apply(AppPalette.green, Brightness.dark);
  });

  group('Einstellungen', () {
    test('werden gespeichert und wieder geladen', () async {
      final s = AppSettings.instance;
      await s.setPalette(AppPalette.gold);
      await s.setThemeMode(ThemeMode.light);
      await s.setLayout(ScoreLayout.compact);
      await s.setAnimations(false);
      await s.setLiveGrid(true);
      AppSettings.resetForTests();
      expect(s.palette, AppPalette.green);
      await s.load();
      expect(s.palette, AppPalette.gold);
      expect(s.themeMode, ThemeMode.light);
      expect(s.layout, ScoreLayout.compact);
      expect(s.animations, isFalse);
      expect(s.liveGrid, isTrue);
      expect(s.duration(500), Duration.zero);
    });

    test('unbekannte gespeicherte Werte fallen auf Standard zurück', () async {
      SharedPreferences.setMockInitialValues({'ui_palette': 'lila', 'ui_layout': '???'});
      AppSettings.resetForTests();
      await AppSettings.instance.load();
      expect(AppSettings.instance.palette, AppPalette.green);
      expect(AppSettings.instance.layout, ScoreLayout.classic);
    });
  });

  group('Farben', () {
    test('Palette und Helligkeit bestimmen die Farben', () {
      AppColors.apply(AppPalette.blue, Brightness.dark);
      expect(AppColors.accent, AppPalette.blue.accent);
      expect(AppColors.isDark, isTrue);
      final darkBg = AppColors.background;
      AppColors.apply(AppPalette.blue, Brightness.light);
      expect(AppColors.isDark, isFalse);
      expect(AppColors.background, isNot(darkBg));
      expect(AppColors.text, isNot(const Color(0xFFFFFFFF)));
    });

    test('Hell/Dunkel: ausreichender Kontrast zwischen Text und Fläche', () {
      double contrast(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
      }
      for (final p in AppPalette.values) {
        for (final b in Brightness.values) {
          AppColors.apply(p, b);
          expect(contrast(AppColors.text, AppColors.surface), greaterThan(7), reason: '$p $b Text');
          expect(contrast(AppColors.textDim, AppColors.surface), greaterThan(3.5), reason: '$p $b dim');
          expect(contrast(AppColors.accent, AppColors.surface), greaterThan(3), reason: '$p $b accent');
        }
      }
    });

    test('Systemmodus folgt der Plattform', () {
      expect(resolveBrightness(ThemeMode.system, Brightness.light), Brightness.light);
      expect(resolveBrightness(ThemeMode.system, Brightness.dark), Brightness.dark);
      expect(resolveBrightness(ThemeMode.light, Brightness.dark), Brightness.light);
    });

    test('Avatarfarbe ist pro Name stabil', () {
      expect(avatarColor('Anna'), avatarColor('anna'));
      expect(avatarColor('Anna'), isNot(avatarColor('Ben')));
    });
  });

  group('Scoreboard-Layouts', () {
    testWidgets('Klassisch zeigt Karten mit Match-Durchschnitt', (tester) async {
      await pumpBoard(tester, matchWith([]), layout: ScoreLayout.classic);
      expect(find.byKey(const Key('player-card-0')), findsOneWidget);
      expect(find.byKey(const Key('player-card-1')), findsOneWidget);
      expect(find.textContaining('Ø Match', findRichText: true), findsWidgets);
    });

    testWidgets('Kompakt zeigt Zeilen mit Restpunkten beider Spieler', (tester) async {
      await pumpBoard(tester, matchWith([]), layout: ScoreLayout.compact);
      expect(find.byKey(const Key('player-card-0')), findsOneWidget);
      expect(find.text('501'), findsNWidgets(2));
      expect(find.textContaining('Ø Match', findRichText: true), findsNothing);
      // Checkout-Hilfe erscheint erst im Checkout-Bereich
      expect(find.text('Standard'), findsNothing);
    });

    testWidgets('Layout folgt der globalen Einstellung', (tester) async {
      await AppSettings.instance.setLayout(ScoreLayout.compact);
      await pumpBoard(tester, matchWith([]));
      expect(find.textContaining('Ø Match', findRichText: true), findsNothing);
      await AppSettings.instance.setLayout(ScoreLayout.classic);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ø Match', findRichText: true), findsWidgets);
    });

    testWidgets('Restpunkte zählen animiert zum neuen Wert', (tester) async {
      await pumpBoard(tester, matchWith([]), layout: ScoreLayout.classic);
      expect(find.text('501'), findsNWidgets(2));
      final m = matchWith([['T20', 'T20', 'T20']]);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: SingleChildScrollView(child: ScoreboardView(match: m, layoutOverride: ScoreLayout.classic))),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      // mitten in der Animation: weder alter noch neuer Wert
      expect(find.text('321'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('321'), findsOneWidget);
    });

    testWidgets('ohne Animationen sofort der Endwert', (tester) async {
      await AppSettings.instance.setAnimations(false);
      await pumpBoard(tester, matchWith([]), layout: ScoreLayout.classic);
      final m = matchWith([['T20', 'T20', 'T20']]);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: SingleChildScrollView(child: ScoreboardView(match: m, layoutOverride: ScoreLayout.classic))),
      ));
      await tester.pump();
      expect(find.text('321'), findsOneWidget);
    });

    testWidgets('180 und Bust erzeugen Effekt-Plaketten', (tester) async {
      await pumpBoard(tester, matchWith([['T20', 'T20', 'T20']]), layout: ScoreLayout.classic);
      expect(find.text('180!'), findsOneWidget);
      // nach dem Wurf des Gegners verschwindet die Plakette von Anna
      await pumpBoard(tester, matchWith([['T20', 'T20', 'T20'], ['S1', 'S1', 'S1']]), layout: ScoreLayout.classic);
      expect(find.text('180!'), findsNothing);
    });

    testWidgets('Checkout-Vorschläge erscheinen in allen Layouts', (tester) async {
      var m = MatchFactory.create(
        gameType: GameType.x301,
        players: const [MatchPlayer('a', 'A'), MatchPlayer('b', 'B')],
      );
      m = m.copyWith(x01: m.x01!.submitTotal(180).submitTotal(0).submitTotal(41).submitTotal(0));
      for (final l in ScoreLayout.values) {
        await pumpBoard(tester, m, layout: l);
        if (l == ScoreLayout.arena) {
          expect(find.byKey(const Key('arenaCheckout')), findsOneWidget, reason: '$l');
        } else {
          expect(find.text('Standard'), findsOneWidget, reason: '$l');
        }
      }
    });
  });

  group('App', () {
    testWidgets('Farbthema, Helligkeit und Layout in den Einstellungen', (tester) async {
      await flow.startApp(tester);
      await flow.login(tester, 'Alice');
      await tester.tap(find.text('Einstellungen'));
      await flow.settle(tester);
      expect(find.text('Darstellung'), findsOneWidget);

      await tester.tap(find.byKey(const Key('palette-blue')));
      await flow.settle(tester);
      expect(AppSettings.instance.palette, AppPalette.blue);
      expect(AppColors.accent, AppPalette.blue.accent);
      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).colorScheme.primary, AppPalette.blue.accent);

      await tester.tap(find.text('Hell'));
      await flow.settle(tester);
      expect(AppColors.isDark, isFalse);
      expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness, Brightness.light);
      expect(Theme.of(tester.element(find.byType(Scaffold).first)).scaffoldBackgroundColor, AppColors.background);

      await tester.tap(find.text('Kompakt'));
      await flow.settle(tester);
      expect(AppSettings.instance.layout, ScoreLayout.compact);
    });

    testWidgets('Live-Übersicht: Liste und Raster', (tester) async {
      final (services, repo) = await flow.startApp(tester, size: const Size(1400, 2000));
      await flow.login(tester, 'Alice');
      for (final names in [
        ['Ann', 'Ben'],
        ['Cem', 'Dora']
      ]) {
        await tester.runAsync(() => repo.createMatch(MatchFactory.create(
              gameType: GameType.x501,
              players: [MatchPlayer('${names[0]}x', names[0]), MatchPlayer('${names[1]}x', names[1])],
            )));
      }
      expect(services.isRemote, isFalse);
      await tester.tap(find.text('Live'));
      await flow.settle(tester);
      expect(find.byType(ScoreboardView), findsNothing, reason: 'Liste zeigt Kacheln ohne Scoreboard');
      await tester.tap(find.byIcon(Icons.grid_view));
      await flow.settle(tester);
      expect(AppSettings.instance.liveGrid, isTrue);
      expect(find.byType(ScoreboardView), findsNWidgets(2));
    });
  });
}
