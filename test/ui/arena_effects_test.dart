import 'package:darts_tournament_manager/core/models/dart_throw.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:darts_tournament_manager/ui/app_settings.dart';
import 'package:darts_tournament_manager/ui/theme.dart';
import 'package:darts_tournament_manager/ui/widgets/score_effects.dart';
import 'package:darts_tournament_manager/ui/widgets/scoreboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_flow_test.dart' as flow;

MatchRecord newMatch({GameType type = GameType.x501, int legs = 2}) => MatchFactory.create(
      gameType: type,
      players: const [MatchPlayer('a', 'Anna Beispiel'), MatchPlayer('b', 'Ben')],
      rules: X01Rules(format: MatchFormat(legsToWinSet: legs)),
    );

DartThrow d(String s) => DartThrow.parse(s);

MatchRecord withX01(MatchRecord m, dynamic x, {List<DartThrow> draft = const []}) =>
    m.copyWith(x01: x, draft: draft);

Widget host(MatchRecord m, {ScoreLayout layout = ScoreLayout.arena, bool tv = false}) => MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ScoreboardView(match: m, layoutOverride: layout, tv: tv),
        ),
      ),
    );

Future<void> show(WidgetTester t, MatchRecord m, {ScoreLayout layout = ScoreLayout.arena}) async {
  t.view.physicalSize = const Size(1100, 1500);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(host(m, layout: layout));
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.resetForTests();
    AppColors.apply(AppPalette.green, Brightness.dark);
  });

  group('Arena-Layout', () {
    testWidgets('zeigt Zeilen mit Legs-Kästchen, Restpunkten und Dart-Feldern', (t) async {
      final base = newMatch();
      final x = base.x01!.submitTotal(60);
      await show(t, withX01(base, x, draft: [d('T20'), d('D5')]).copyWith());
      expect(find.byKey(const Key('player-card-0')), findsOneWidget);
      expect(find.byKey(const Key('player-card-1')), findsOneWidget);
      expect(find.text('LEGS'), findsNWidgets(2));
      // Ben ist dran: seine laufende Aufnahme in den Dart-Feldern
      expect(find.text('AM WURF'), findsOneWidget);
      expect(find.text('LETZTE AUFNAHME'), findsOneWidget);
      expect(find.text('431'), findsOneWidget, reason: 'Ben: 501 - T20 - D5 (Vorschau)');
      expect(find.text('441'), findsOneWidget);
    });

    testWidgets('aktiver Spieler: laufende Aufnahme; inaktiver: letzte Einzeldarts oder Summe', (t) async {
      final base = newMatch();
      // Anna wirft T20 T20 T20 (Einzeldarts), Ben ist dran und hat T19 geworfen
      var x = base.x01!.submitDarts([d('T20'), d('T20'), d('T20')]);
      await show(t, base.copyWith(x01: x, draft: [d('T19')]));
      expect(find.text('T20'), findsNWidgets(3), reason: 'Annas letzte Aufnahme');
      expect(find.text('T19'), findsOneWidget, reason: 'Bens laufende Aufnahme');
      expect(find.text('Σ 180'), findsNothing);

      // Summen-Eingabe: keine erfundenen Darts, stattdessen die Summe
      final b2 = newMatch();
      final x2 = b2.x01!.submitTotal(85);
      await show(t, b2.copyWith(x01: x2));
      expect(find.text('Σ 85'), findsOneWidget);
    });

    testWidgets('Checkout-Leiste nur beim aktiven Spieler im Checkout-Bereich', (t) async {
      var m = newMatch(type: GameType.x301);
      var x = m.x01!.submitTotal(180).submitTotal(0).submitTotal(41).submitTotal(0); // Anna: 80
      await show(t, m.copyWith(x01: x));
      expect(find.byKey(const Key('arenaCheckout')), findsOneWidget);
      expect(find.text('CHECKOUT'), findsOneWidget);
      expect(find.text('T20'), findsWidgets);
      // früh im Leg: keine Leiste
      await show(t, newMatch());
      expect(find.byKey(const Key('arenaCheckout')), findsNothing);
    });

    testWidgets('Sätze werden zusätzlich angezeigt', (t) async {
      final m = MatchFactory.create(
        gameType: GameType.x501,
        players: const [MatchPlayer('a', 'A'), MatchPlayer('b', 'B')],
        rules: const X01Rules(format: MatchFormat(legsToWinSet: 2, setsToWin: 2)),
      );
      await show(t, m);
      expect(find.text('SETS'), findsNWidgets(2));
    });

    testWidgets('TV-Skalierung läuft ohne Layoutfehler', (t) async {
      t.view.physicalSize = const Size(1400, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(host(newMatch(), tv: true));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('501'), findsNWidgets(2));
    });
  });

  group('Effekte bei neuer Aufnahme', () {
    Future<void> next(WidgetTester t, MatchRecord m) async {
      await t.pumpWidget(host(m));
      await t.pump(const Duration(milliseconds: 150));
    }

    testWidgets('180 zeigt ein Banner, das wieder verschwindet', (t) async {
      final base = newMatch();
      await show(t, base);
      expect(find.byKey(const Key('scoreEffect')), findsNothing);
      await next(t, base.copyWith(x01: base.x01!.submitDarts([d('T20'), d('T20'), d('T20')])));
      expect(find.byKey(const Key('scoreEffectTitle')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('scoreEffectTitle'))).data, '180');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('scoreEffect')), findsNothing);
    });

    testWidgets('Bust zeigt rotes Banner', (t) async {
      var base = newMatch(type: GameType.x301);
      var x = base.x01!.submitTotal(180).submitTotal(0);
      await show(t, base.copyWith(x01: x));
      await next(t, base.copyWith(x01: x.submitTotal(140))); // 121 - 140 -> Bust
      expect(t.widget<Text>(find.byKey(const Key('scoreEffectTitle'))).data, 'BUST');
      await t.pumpAndSettle();
    });

    testWidgets('Leg-Gewinn und Matchsieg mit Konfetti', (t) async {
      final base = newMatch(type: GameType.x301, legs: 2);
      var x = base.x01!.submitTotal(180).submitTotal(0);
      await show(t, base.copyWith(x01: x));
      final leg = x.submitTotal(121, dartsUsed: 3);
      await next(t, base.copyWith(x01: leg));
      expect(t.widget<Text>(find.byKey(const Key('scoreEffectTitle'))).data, 'LEG');
      expect(find.byType(CustomPaint), findsWidgets);
      await t.pumpAndSettle();

      final win = newMatch(type: GameType.x301, legs: 1);
      var wx = win.x01!.submitTotal(180).submitTotal(0);
      await show(t, win.copyWith(x01: wx));
      await next(t, win.copyWith(x01: wx.submitTotal(121, dartsUsed: 3)));
      expect(t.widget<Text>(find.byKey(const Key('scoreEffectTitle'))).data, 'SIEG');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('scoreEffect')), findsNothing);
    });

    testWidgets('kein Effekt beim ersten Aufbau und bei Rückgängig', (t) async {
      final base = newMatch();
      final x = base.x01!.submitDarts([d('T20'), d('T20'), d('T20')]);
      await t.pumpWidget(host(base.copyWith(x01: x)));
      await t.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const Key('scoreEffect')), findsNothing, reason: 'Spiel nur geöffnet');
      await next(t, base.copyWith(x01: x.undo()));
      expect(find.byKey(const Key('scoreEffect')), findsNothing, reason: 'Undo');
      await t.pumpAndSettle();
    });

    testWidgets('normale Aufnahmen lösen keinen Effekt aus', (t) async {
      final base = newMatch();
      await show(t, base);
      await next(t, base.copyWith(x01: base.x01!.submitTotal(100)));
      expect(find.byKey(const Key('scoreEffect')), findsNothing);
    });

    testWidgets('ohne Animationen keine Effekte', (t) async {
      await AppSettings.instance.setAnimations(false);
      final base = newMatch();
      await show(t, base);
      await next(t, base.copyWith(x01: base.x01!.submitDarts([d('T20'), d('T20'), d('T20')])));
      expect(find.byKey(const Key('scoreEffect')), findsNothing);
    });

    testWidgets('Effekte laufen in allen Layouts', (t) async {
      for (final l in ScoreLayout.values) {
        final base = newMatch();
        await show(t, base, layout: l);
        await t.pumpWidget(host(base.copyWith(x01: base.x01!.submitDarts([d('T20'), d('T20'), d('T20')])), layout: l));
        await t.pump(const Duration(milliseconds: 150));
        expect(find.byKey(const Key('scoreEffectTitle')), findsOneWidget, reason: '$l');
        await t.pumpAndSettle();
      }
    });
  });

  group('Bausteine', () {
    testWidgets('ShakeOnTrigger wackelt nur bei neuem Auslöser', (t) async {
      const key = Key('box');
      Widget build(Object? trigger) => MaterialApp(
            home: Center(child: ShakeOnTrigger(trigger: trigger, child: const SizedBox(key: key, width: 50, height: 50))),
          );
      await t.pumpWidget(build(null));
      final base = t.getTopLeft(find.byKey(key));
      await t.pumpWidget(build('b1'));
      await t.pump(const Duration(milliseconds: 60));
      expect(t.getTopLeft(find.byKey(key)), isNot(base), reason: 'wackelt');
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.byKey(key)), base, reason: 'steht danach wieder');
      // gleicher Auslöser: keine neue Bewegung
      await t.pumpWidget(build('b1'));
      await t.pump(const Duration(milliseconds: 60));
      expect(t.getTopLeft(find.byKey(key)), base);
    });

    testWidgets('FlashOnChange blendet bei Änderung kurz eine Farbe ein', (t) async {
      Widget build(int v) => MaterialApp(
            home: FlashOnChange(value: v, color: Colors.green, child: const SizedBox(width: 50, height: 50)),
          );
      Color? bg(WidgetTester t) {
        final box = t.widgetList<DecoratedBox>(find.byType(DecoratedBox)).map((b) => b.decoration).whereType<BoxDecoration>().firstWhere((x) => x.color != null && x.borderRadius != null, orElse: () => const BoxDecoration());
        return box.color;
      }
      await t.pumpWidget(build(1));
      expect(bg(t)?.a ?? 0, 0);
      await t.pumpWidget(build(2));
      await t.pump(const Duration(milliseconds: 100));
      expect(bg(t)!.a, greaterThan(0.1));
      await t.pumpAndSettle();
      expect(bg(t)?.a ?? 0, 0);
    });

    test('Konfetti ist deterministisch und zeichnet über den ganzen Ablauf', () {
      for (final tt in [0.0, 0.2, 0.5, 0.9, 1.0]) {
        final p = ConfettiPainter(tt, seed: 3);
        expect(p.shouldRepaint(ConfettiPainter(tt, seed: 3)), isFalse);
        expect(p.shouldRepaint(ConfettiPainter(tt + 0.1, seed: 3)), isTrue);
      }
    });
  });

  group('Einstellungen', () {
    testWidgets('Arena ist in den Einstellungen wählbar', (t) async {
      await flow.startApp(t, size: const Size(390, 844));
      await flow.login(t, 'Alice');
      await t.tap(find.text('Einstellungen'));
      await flow.settle(t);
      await t.ensureVisible(find.byKey(const Key('layout-arena')));
      await t.tap(find.byKey(const Key('layout-arena')));
      await flow.settle(t);
      expect(AppSettings.instance.layout, ScoreLayout.arena);
      expect(t.takeException(), isNull, reason: 'vier Auswahlfelder passen auf ein schmales Handy');
    });
  });
}
