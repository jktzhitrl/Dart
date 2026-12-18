import 'dart:math';

import 'package:darts_tournament_manager/core/auth/permissions.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/data/local_repository.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const admin = AppUser(uid: 'admin', displayName: 'Admin', role: Role.admin);
  const player = AppUser(uid: 'p', displayName: 'P', role: Role.player);

  Future<MatchRecord> finish(LocalRepository repo, String id) => repo.updateMatch(id, (c) {
        var x = c.x01!;
        var guard = 0;
        while (x.state.winnerIndex == null && guard++ < 300) {
          final p = x.state.currentPlayer;
          final rem = x.state.remaining[p];
          x = p == 0 ? x.submitTotal(rem <= 40 ? rem : 60, dartsUsed: 3) : x.submitTotal(0);
        }
        return c.copyWith(x01: x);
      });

  test('K.-o.-Distanz nach der Gruppenphase ändern: laufende K.-o.-Spiele werden angepasst', () async {
    final repo = LocalRepository();
    final svc = TournamentService(repo);
    // 4 Spieler, eine Liga, alle weiter → K.-o. mit Halbfinale
    var t = await svc.createTestTournament(admin, players: 4, groups: 1, boards: 2, rng: Random(5));
    expect(t.rules.format.legsToWinSet, 3);
    while (t.plan!.phase == PlanPhase.groups) {
      final open = (await repo.watchMatches(tournamentId: t.id).first)
          .where((m) => m.status != MatchStatus.confirmed).toList();
      expect(open, isNotEmpty);
      final done = await finish(repo, open.first.id);
      t = (await svc.confirmResult(admin, done))!;
    }
    expect(t.plan!.phase, PlanPhase.knockout);
    final ko = (await repo.watchMatches(tournamentId: t.id).first)
        .where((m) => m.status == MatchStatus.live && !t.plan!.isGroupMatch(m.planMatchId!)).toList();
    expect(ko, isNotEmpty, reason: 'K.-o.-Spiele wurden automatisch gestartet');
    expect(ko.first.x01!.rules.format.legsToWinSet, 3);

    // Nicht berechtigt
    await expectLater(svc.changeKnockoutFormat(player, t, MatchFormat.bestOfLegs(9)), throwsA(anything));

    final (saved, changed) = await svc.changeKnockoutFormat(admin, t, MatchFormat.bestOfLegs(9));
    expect(saved.rules.format.legsToWinSet, 5);
    expect(changed, ko.length);
    final after = await repo.watchMatch(ko.first.id).first;
    expect(after!.x01!.rules.format.legsToWinSet, 5);
    expect(after.x01!.rules.format.totalLegs, isNull);
    // Gruppenspiele bleiben bei genau 3 Legs
    final group = (await repo.watchMatches(tournamentId: t.id).first)
        .firstWhere((m) => t.plan!.isGroupMatch(m.planMatchId!));
    expect(group.x01!.rules.format.totalLegs, 3);
    // Ein angepasstes Spiel endet erst bei 5 Legs
    final done = await finish(repo, ko.first.id);
    expect(done.x01!.state.totalLegsWon.reduce(max), 5);
  });

  test('Laufendes Spiel wird nicht verkürzt, wenn schon jemand die neue Leg-Zahl hat', () async {
    final repo = LocalRepository();
    final svc = TournamentService(repo);
    var t = await svc.createTestTournament(admin, players: 4, groups: 1, boards: 2,
        format: TournamentFormat.singleElimination, rng: Random(6));
    final m = (await repo.watchMatches(tournamentId: t.id).first).first;
    // Ein Leg gewinnen (Spieler 1)
    await repo.updateMatch(m.id, (c) {
      var x = c.x01!;
      final leg = x.state.legNo;
      while (x.state.legNo == leg) {
        final p = x.state.currentPlayer;
        final rem = x.state.remaining[p];
        x = p == 0 ? x.submitTotal(rem <= 40 ? rem : 60, dartsUsed: 3) : x.submitTotal(0);
      }
      return c.copyWith(x01: x);
    });
    final (_, changed) = await svc.changeKnockoutFormat(admin, t, MatchFormat.bestOfLegs(1));
    final after = await repo.watchMatch(m.id).first;
    expect(after!.isFinished, isFalse, reason: 'nicht nachträglich entschieden');
    expect(after.x01!.rules.format.legsToWinSet, 3);
    expect(changed, 1, reason: 'nur das noch nicht begonnene zweite Spiel');
  });
}
