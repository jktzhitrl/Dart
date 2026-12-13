import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/core/x01/x01_match.dart';
import 'package:flutter_test/flutter_test.dart';

/// Spielt ein komplettes Match: [legsOfA] gibt an, ob a das jeweilige Leg gewinnt.
X01Match play(MatchFormat f, List<bool> legsOfA) {
  var m = X01Match(rules: X01Rules(startScore: 40, format: f), playerIds: const ['a', 'b']);
  for (final aWins in legsOfA) {
    if (m.isFinished) break;
    final leg = m.state.legNo;
    var guard = 0;
    while (m.state.legNo == leg && !m.isFinished && guard++ < 10) {
      final winner = aWins ? 0 : 1;
      m = m.state.currentPlayer == winner ? m.submitTotal(40, dartsUsed: 1) : m.submitTotal(0);
    }
  }
  return m;
}

void main() {
  test('Gruppenphase: genau 3 Legs, 1:2 → wer 2 Legs hat, gewinnt', () {
    final m = play(MatchFormat.fixedLegs(3), [true, false, false]);
    expect(m.isFinished, isTrue);
    expect(m.state.totalLegsWon, [1, 2]);
    expect(m.state.winnerIndex, 1);
  });

  test('K.-o.: First to 4 (Best of 7) und First to 5 (Best of 9)', () {
    final m4 = play(MatchFormat.bestOfLegs(7), [true, false, true, false, true, true, false]);
    expect(m4.isFinished, isTrue);
    expect(m4.state.totalLegsWon, [4, 2]);
    final m5 = play(MatchFormat.bestOfLegs(9), [false, false, false, false, true, true, true, true, true]);
    expect(m5.isFinished, isTrue);
    expect(m5.state.totalLegsWon, [5, 4]);
    expect(m5.state.winnerIndex, 0);
  });

  test('Kompletter Ablauf: Liga → Tabelle → 1. gegen Letzten → K.-o. bis zum Finale', () {
    final ps = [for (var i = 1; i <= 8; i++) Participant(id: 'p$i', name: 'S$i')];
    final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps);
    expect(plan.phase, PlanPhase.groups);
    expect(plan.fixtures.length, 28, reason: 'jeder gegen jeden');

    // Liga: der Spieler mit der kleineren Nummer gewinnt 2:1 (genau 3 Legs).
    while (plan.phase == PlanPhase.groups) {
      final m = plan.playable.first;
      final aBetter = int.parse(m.aId.substring(1)) < int.parse(m.bId.substring(1));
      plan.reportResult(m.id, aBetter ? m.aId : m.bId, legsA: aBetter ? 2 : 1, legsB: aBetter ? 1 : 2);
    }
    final table = plan.tables().single;
    expect(table.map((r) => r.playerId), ['p1', 'p2', 'p3', 'p4', 'p5', 'p6', 'p7', 'p8']);
    expect(table.first.points, 14, reason: '7 Siege × 2 Punkte');

    // K.-o.: 1-8, 4-5, 2-7, 3-6 (Viertelfinale)
    expect(plan.phase, PlanPhase.knockout);
    final qf = plan.bracket!.roundMatches('W', 1).map((m) => {m.a.playerId, m.b.playerId}).toList();
    expect(qf, containsAll([{'p1', 'p8'}, {'p2', 'p7'}, {'p3', 'p6'}, {'p4', 'p5'}]));

    // K.-o. bis zum Finale; Verlierer scheiden aus.
    var rounds = 0;
    while (plan.phase == PlanPhase.knockout) {
      final current = plan.playable;
      for (final m in current) {
        final aBetter = int.parse(m.aId.substring(1)) < int.parse(m.bId.substring(1));
        plan.reportResult(m.id, aBetter ? m.aId : m.bId, legsA: aBetter ? 4 : 2, legsB: aBetter ? 2 : 4);
      }
      rounds++;
    }
    expect(rounds, 3, reason: 'Viertelfinale, Halbfinale, Finale');
    expect(plan.isComplete, isTrue);
    expect(plan.championId, 'p1');
  });
}
