import 'dart:math';

import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_flow_test.dart' as flow;

/// Spielt ein X01-Match direkt zu Ende (erster Spieler gewinnt jedes Leg).
Future<MatchRecord> finishMatch(AppRepository repo, String id) => repo.updateMatch(id, (c) {
      var x = c.x01!;
      var guard = 0;
      while (x.state.winnerIndex == null && guard++ < 200) {
        final p = x.state.currentPlayer;
        final rem = x.state.remaining[p];
        x = p == 0 ? x.submitTotal(rem <= 170 && rem != 169 && rem != 168 && rem != 166 && rem != 165 && rem != 163 && rem != 162 && rem != 159 ? rem : 60, dartsUsed: 3) : x.submitTotal(0);
      }
      return c.copyWith(x01: x);
    });

void main() {
  for (final size in [const Size(390, 844), const Size(1280, 900)]) {
    testWidgets('Turnierleitung (${size.width.toInt()} px): bestätigen belegt das Board neu', (t) async {
      final (services, repo) = await flow.startApp(t, size: size);
      await flow.login(t, 'Alice');
      final user = services.auth.currentUser!;
      final tt = (await t.runAsync(() => services.tournaments.createTestTournament(user, players: 8, rng: Random(3))))!;
      final board1 = tt.boards.first;
      final first = board1.currentMatchId!;
      await t.runAsync(() => finishMatch(repo, first));
      await flow.settle(t);

      // Dashboard zeigt die Turnierleitung mit 1 offenen Ergebnis
      expect(find.byKey(Key('directorTile-${tt.id}')), findsOneWidget);
      expect(find.text('1 laufen · 1 zu bestätigen'), findsOneWidget);
      await t.tap(find.byKey(Key('directorTile-${tt.id}')));
      await flow.settle(t);

      expect(find.text('Turnierleitung'), findsOneWidget);
      expect(find.byKey(const Key('koDistance')), findsOneWidget);
      await t.dragUntilVisible(find.byKey(Key('toConfirm-$first')), find.byType(Scrollable).last, const Offset(0, -200));
      expect(find.byKey(Key('toConfirm-$first')), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(Key('board-${board1.id}')), 200, scrollable: find.byType(Scrollable).last);
      await t.scrollUntilVisible(find.textContaining('Als Nächstes'), 200, scrollable: find.byType(Scrollable).last);
      await t.dragUntilVisible(find.byKey(Key('toConfirm-$first')), find.byType(Scrollable).last, const Offset(0, 300));
      expect(t.takeException(), isNull);

      final confirm = find.byKey(Key('confirm-$first'));
      await t.ensureVisible(confirm);
      await t.tap(confirm);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await flow.settle(t);

      final now = (await t.runAsync(() => repo.watchTournament(tt.id).first))!;
      final next = now.boards.firstWhere((b) => b.id == board1.id).currentMatchId;
      expect(next, isNotNull);
      expect(next, isNot(first));
      expect(find.byKey(Key('toConfirm-$first')), findsNothing);
      final m = (await t.runAsync(() => repo.watchMatch(first).first))!;
      expect(m.status, MatchStatus.confirmed);
      expect(t.takeException(), isNull);
    });
  }
}
