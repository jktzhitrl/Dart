import 'dart:math';

import 'package:darts_tournament_manager/core/auth/permissions.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/data/local_repository.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:darts_tournament_manager/data/tournament_simulator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const admin = AppUser(uid: 'admin', displayName: 'Admin', role: Role.admin);

  test('Testturnier: 16 Spieler, Liga in 2 Gruppen, Boards sofort belegt (Gruppe A → Board 1)', () async {
    final repo = LocalRepository();
    final svc = TournamentService(repo);
    final t = await svc.createTestTournament(admin, rng: Random(1));
    expect(t.isTest, isTrue);
    expect(t.autoBoards, isTrue);
    expect(t.published, isTrue);
    expect(t.plan!.groups.length, 2);
    expect(t.registrations.length, 16);
    expect(t.boards.every((b) => b.currentMatchId != null), isTrue);
    final matches = await repo.watchMatches(tournamentId: t.id).first;
    expect(matches.length, 2);
    for (final m in matches) {
      final g = t.plan!.groupOfMatch(m.planMatchId!)!;
      expect(m.boardId, t.boardsForGroup(g).single.id);
      expect(m.x01!.rules.format.totalLegs, 3, reason: 'Gruppenphase: genau 3 Legs');
    }
  });

  test('Bestätigtes Ergebnis belegt das Board automatisch mit dem nächsten Spiel', () async {
    final repo = LocalRepository();
    final svc = TournamentService(repo);
    var t = await svc.createTestTournament(admin, players: 8, rng: Random(2));
    final board1 = t.boards.first;
    final m = (await repo.watchMatches(tournamentId: t.id).first).firstWhere((x) => x.id == board1.currentMatchId);
    // Ergebnis direkt eintragen (2:1)
    final done = await repo.updateMatch(m.id, (c) {
      var x = c.x01!;
      for (final w in [0, 1, 0]) {
        while (x.state.legsWon.reduce((a, b) => a + b) == x.state.legsWon.reduce((a, b) => a + b) &&
            x.state.winnerIndex == null) {
          final before = x.state.legNo;
          x = x.state.currentPlayer == w ? x.submitTotal(x.state.remaining[w] <= 170 ? x.state.remaining[w] : 180, dartsUsed: 3) : x.submitTotal(0);
          if (x.state.legNo != before || x.state.winnerIndex != null) break;
        }
      }
      return c.copyWith(x01: x);
    });
    expect(done.isFinished, isTrue);
    t = (await svc.confirmResult(admin, done))!;
    final next = t.boards.firstWhere((b) => b.id == board1.id).currentMatchId;
    expect(next, isNotNull);
    expect(next, isNot(m.id));
    final nm = (await repo.watchMatches(tournamentId: t.id).first).firstWhere((x) => x.id == next);
    expect(t.plan!.groupOfMatch(nm.planMatchId!), t.plan!.groupOfMatch(m.planMatchId!),
        reason: 'gleiche Gruppe, gleiches Board');
  });

  test('Simulation spielt das ganze Turnier bis zum Sieger durch', () async {
    final repo = LocalRepository();
    final svc = TournamentService(repo);
    final t = await svc.createTestTournament(admin, players: 8, rng: Random(3));
    final sim = TournamentSimulator.of(t.id);
    sim.start(repo, svc, admin);
    sim.stop(); // Takte manuell auslösen
    for (var i = 0; i < 3000; i++) {
      await sim.tick();
      final cur = await repo.watchTournament(t.id).first;
      if (cur!.status == TournamentStatus.finished) break;
    }
    final end = (await repo.watchTournament(t.id).first)!;
    expect(sim.lastError, isNull);
    expect(end.status, TournamentStatus.finished);
    expect(end.plan!.championId, isNotNull);
    expect(end.plan!.phase, PlanPhase.finished);
    expect(sim.confirmed, 12 + 7, reason: '2×6 Gruppenspiele + 7 K.-o.-Spiele');
    final ms = await repo.watchMatches(tournamentId: t.id).first;
    expect(ms.every((m) => m.status == MatchStatus.confirmed), isTrue);
  });
}
