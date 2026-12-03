import 'package:darts_tournament_manager/core/models/dart_throw.dart';
import 'package:darts_tournament_manager/ui/app_settings.dart';
import 'package:darts_tournament_manager/ui/theme.dart';
import 'package:darts_tournament_manager/ui/widgets/dartboard.dart';
import 'package:darts_tournament_manager/ui/widgets/visit_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_flow_test.dart' as flow;

const _phonePortrait = Size(390, 844);
const _phoneLandscape = Size(844, 390);
const _tabletLandscape = Size(1180, 820);
const _tabletPortrait = Size(820, 1180);

Future<Size> openScoring(WidgetTester t, Size size) async {
  await flow.startApp(t, size: size);
  await flow.login(t, 'Alice');
  await flow.newMatch(t);
  return size;
}

void expectOnScreen(WidgetTester t, Finder f, Size screen, {String? reason}) {
  expect(f, findsOneWidget, reason: reason);
  final r = t.getRect(f);
  expect(r.left >= -0.5 && r.top >= -0.5 && r.right <= screen.width + 0.5 && r.bottom <= screen.height + 0.5, isTrue,
      reason: '${reason ?? f} liegt außerhalb des Bildschirms: $r in $screen');
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.resetForTests();
    AppColors.apply(AppPalette.green, Brightness.dark);
  });

  group('Scheibe: Marker-Geometrie', () {
    test('centerOf ist die Umkehrung von hit für alle 62 Felder', () {
      for (final size in const [Size(300, 300), Size(560, 560), Size(400, 520)]) {
        for (final d in DartThrow.allScoring) {
          final p = DartboardGeometry.centerOf(d, size)!;
          expect(DartboardGeometry.hit(p, size), d, reason: '$d in $size');
        }
      }
      expect(DartboardGeometry.centerOf(DartThrow.miss, const Size(300, 300)), isNull);
    });
  });

  group('Aufnahme-Leiste', () {
    testWidgets('zeigt Darts, Summe und Rest', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: VisitBar(darts: [DartThrow.parse('T20'), DartThrow.parse('D5')], remaining: 431),
        ),
      ));
      expect(find.text('T20'), findsOneWidget);
      expect(find.text('D5'), findsOneWidget);
      expect(find.text('3'), findsOneWidget, reason: 'dritter Platz noch leer');
      expect(find.text('= 70'), findsOneWidget);
      expect(find.text('Rest 431'), findsOneWidget);
    });

    testWidgets('Bust und Checkout werden hervorgehoben', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: VisitBar(darts: [DartThrow.parse('T20')], remaining: 40, bust: true)),
      ));
      expect(find.text('BUST'), findsOneWidget);
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: VisitBar(darts: [DartThrow.parse('D20')], remaining: 0, checkout: true)),
      ));
      expect(find.text('CHECKOUT'), findsOneWidget);
    });
  });

  group('Alles auf einem Bildschirm', () {
    for (final (name, size) in [
      ('Handy hochkant', _phonePortrait),
      ('Tablet quer', _tabletLandscape),
      ('Tablet hochkant', _tabletPortrait),
    ]) {
      testWidgets('$name: Scoreboard, Scheibe und Tasten ohne Scrollen sichtbar', (t) async {
        await openScoring(t, size);
        expectOnScreen(t, find.byKey(const Key('dartboard')), size, reason: 'Dartscheibe');
        expectOnScreen(t, find.byKey(const Key('visitBar')), size, reason: 'Aufnahme-Leiste');
        expectOnScreen(t, find.byKey(const Key('missButton')), size, reason: 'Miss');
        expectOnScreen(t, find.byKey(const Key('boardBull')), size, reason: 'Bull');
        expectOnScreen(t, find.byKey(const Key('undo')), size, reason: 'Rückgängig');
        expectOnScreen(t, find.byKey(const Key('player-card-0')), size, reason: 'Scoreboard');
        expectOnScreen(t, find.byKey(const Key('player-card-1')), size, reason: 'Scoreboard');
        // Die Scheibe ist groß genug zum Treffen (mind. 240 px).
        expect(t.getSize(find.byKey(const Key('dartboard'))).shortestSide, greaterThan(240), reason: '$size');
      });

      testWidgets('$name: Summen-Tastatur passt auf den Bildschirm und funktioniert', (t) async {
        await openScoring(t, size);
        await t.tap(find.text('Summe'));
        await flow.settle(t);
        expectOnScreen(t, find.byKey(const Key('key-ok')), size, reason: 'OK');
        expectOnScreen(t, find.byKey(const Key('key-7')), size, reason: '7');
        expectOnScreen(t, find.byKey(const Key('key-bust')), size, reason: 'Bust');
        expectOnScreen(t, find.byKey(const Key('quick-180')), size, reason: '180');
        await t.tap(find.byKey(const Key('quick-100')));
        await t.pump();
        await t.tap(find.byKey(const Key('key-ok')));
        await flow.settle(t);
        expect(find.text('401'), findsOneWidget);
        // Tasten sind groß genug für Finger
        expect(t.getSize(find.byKey(const Key('key-5'))).height, greaterThanOrEqualTo(44));
      });

      testWidgets('$name: Dart-Tasten passen auf den Bildschirm', (t) async {
        await openScoring(t, size);
        await t.tap(find.text('Darts'));
        await flow.settle(t);
        expectOnScreen(t, find.byKey(const Key('dart-20')), size, reason: '20');
        expectOnScreen(t, find.byKey(const Key('dart-1')), size, reason: '1');
        expectOnScreen(t, find.byKey(const Key('dart-bull')), size, reason: 'Bull');
        expectOnScreen(t, find.byKey(const Key('dart-miss')), size, reason: 'Miss');
      });
    }

    testWidgets('Handy quer: scrollbare Ansicht ohne Layout-Fehler', (t) async {
      await openScoring(t, _phoneLandscape);
      expect(find.byKey(const Key('dartboard')), findsOneWidget);
      expect(find.byKey(const Key('undo')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Zwischenstand der Aufnahme', () {
    testWidgets('Tipp auf die Scheibe zeigt Dart in der Leiste und Marker', (t) async {
      await openScoring(t, _phonePortrait);
      final board = find.byKey(const Key('dartboard'));
      final rect = t.getRect(board);
      final size = rect.size;
      Offset at(DartThrow d) => rect.topLeft + DartboardGeometry.centerOf(d, size)!;

      await t.tapAt(at(DartThrow.parse('T20')));
      await flow.settle(t);
      expect(find.byKey(const Key('slot-0')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('slot-0'))).data, 'T20');
      expect(t.widget<Text>(find.byKey(const Key('visitSum'))).data, '= 60');
      await t.tapAt(at(DartThrow.parse('D5')));
      await flow.settle(t);
      expect(t.widget<Text>(find.byKey(const Key('slot-1'))).data, 'D5');
      expect(t.widget<Text>(find.byKey(const Key('visitSum'))).data, '= 70');
      // Dritter Dart schließt die Aufnahme ab, die Leiste wird für den nächsten Spieler leer.
      await t.tap(find.byKey(const Key('missButton')));
      await flow.settle(t);
      expect(t.widget<Text>(find.byKey(const Key('slot-0'))).data, '1');
      expect(find.text('431'), findsOneWidget);
    });

    testWidgets('Bull- und 25-Taste unter der Scheibe', (t) async {
      await openScoring(t, _phonePortrait);
      await t.tap(find.byKey(const Key('boardBull')));
      await flow.settle(t);
      expect(t.widget<Text>(find.byKey(const Key('slot-0'))).data, 'Bull');
      await t.tap(find.byKey(const Key('board25')));
      await flow.settle(t);
      expect(t.widget<Text>(find.byKey(const Key('slot-1'))).data, '25');
      expect(t.widget<Text>(find.byKey(const Key('visitSum'))).data, '= 75');
    });

    testWidgets('Rückgängig nimmt den letzten Dart zurück', (t) async {
      await openScoring(t, _phonePortrait);
      await t.tap(find.byKey(const Key('boardBull')));
      await flow.settle(t);
      await t.tap(find.byKey(const Key('undo')));
      await flow.settle(t);
      expect(t.widget<Text>(find.byKey(const Key('slot-0'))).data, '1');
      expect(t.widget<Text>(find.byKey(const Key('visitSum'))).data, '= 0');
    });
  });

  group('Layout folgt der Auswahl', () {
    testWidgets('Handy: kompaktes Scoreboard', (t) async {
      await openScoring(t, _phonePortrait);
      expect(find.textContaining('Ø Match', findRichText: true), findsNothing);
    });

    testWidgets('Tablet: gewähltes Layout (Karten)', (t) async {
      await openScoring(t, _tabletLandscape);
      expect(find.textContaining('Ø Match', findRichText: true), findsWidgets);
    });

    testWidgets('Handy mit gewähltem Klassisch-Layout bleibt kompakt, mit Breitbild nicht', (t) async {
      await openScoring(t, _phonePortrait);
      await AppSettings.instance.setLayout(ScoreLayout.wide);
      await flow.settle(t);
      expect(find.textContaining('Ø Match', findRichText: true), findsWidgets);
    });
  });
}
