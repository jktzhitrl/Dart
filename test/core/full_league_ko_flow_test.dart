import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/bracket_preview.dart';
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

  test('Liga in 2 Gruppen: jeder gegen jeden in der Gruppe, alle weiter, Gruppensieger gegen Gruppenletzte', () {
    final ps = [for (var i = 1; i <= 8; i++) Participant(id: 'p$i', name: 'S$i')];
    final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps,
        options: const PlanOptions(groupCount: 2, groupSize: null));
    expect(plan.groups.length, 2);
    expect(plan.hasMultipleGroups, isTrue);
    expect(plan.fixtures.length, 12, reason: '2 × (4 Spieler jeder gegen jeden) = 2 × 6');
    expect(plan.options.advancePerGroup, 0);
    expect(plan.playable.first.label, startsWith('Gruppe '));
    // Kein Spiel zwischen den Gruppen
    for (final f in plan.fixtures) {
      expect(plan.groups[f.group!].playerIds, containsAll([f.homeId, f.awayId]));
    }
    while (plan.phase == PlanPhase.groups) {
      final m = plan.playable.first;
      final aBetter = int.parse(m.aId.substring(1)) < int.parse(m.bId.substring(1));
      plan.reportResult(m.id, aBetter ? m.aId : m.bId, legsA: aBetter ? 2 : 1, legsB: aBetter ? 1 : 2);
    }
    expect(plan.tables().length, 2);
    expect(plan.phase, PlanPhase.knockout);
    // Alle 8 im Baum; jeder Gruppensieger spielt gegen einen Gruppenletzten
    final ids = plan.bracket!.matches.expand((m) => m.playerIds).toSet();
    expect(ids.length, 8);
    final firsts = {for (final t in plan.tables()) t.first.playerId};
    final lasts = {for (final t in plan.tables()) t.last.playerId};
    for (final m in plan.bracket!.roundMatches('W', 1)) {
      final pair = {m.a.playerId, m.b.playerId};
      if (pair.any(firsts.contains)) expect(pair.any(lasts.contains), isTrue, reason: '$pair');
    }
    // Speichern/Laden behält die Gruppen
    final copy = TournamentPlan.fromJson(plan.toJson());
    expect(copy.groups.length, 2);
  });

  test('Liga ohne Gruppenwahl bleibt eine Liga', () {
    final ps = [for (var i = 1; i <= 6; i++) Participant(id: 'p$i', name: 'S$i')];
    final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps,
        options: const PlanOptions(groupSize: 4, advancePerGroup: 2));
    expect(plan.groups.length, 1);
    expect(plan.playable.first.label, startsWith('Liga · '));
  });

  for (final format in [TournamentFormat.leagueKnockout, TournamentFormat.groupsKnockout]) {
    test('7 Teams in 4er- und 3er-Gruppe: Sieger der 4er-Gruppe bekommt das Freilos (${format.name})', () {
      final ps = [for (var i = 1; i <= 7; i++) Participant(id: 'p$i', name: 'Team $i')];
      final plan = TournamentPlan.draw(format, ps,
          options: const PlanOptions(groupCount: 2, groupSize: null, advancePerGroup: 0));
      final sizes = plan.groups.map((g) => g.playerIds.length).toList()..sort();
      expect(sizes, [3, 4]);
      final big = plan.groups.firstWhere((g) => g.playerIds.length == 4).playerIds;
      final small = plan.groups.firstWhere((g) => g.playerIds.length == 3).playerIds;
      // Vorschau: Freilos für den Sieger der 4er-Gruppe
      final prev = BracketPreview.of(plan)!;
      final byeSlot = prev.bracket.roundMatches('W', 1).firstWhere((m) => m.isBye);
      final byeLabel = prev.names[byeSlot.a.playerId ?? byeSlot.b.playerId];
      final bigName = plan.groups.firstWhere((g) => g.playerIds.length == 4).name;
      expect(byeLabel, '$bigName · Platz 1');

      // 4er-Gruppe knapp: a schlägt b und c, verliert gegen d (Sieger mit 4 Punkten, alles 2:1).
      final a = big[0], b = big[1], c = big[2], d = big[3];
      final bigWins = {('$a$b'): a, ('$a$c'): a, ('$a$d'): d, ('$b$c'): b, ('$b$d'): b, ('$c$d'): c};
      // 3er-Gruppe deutlich: Sieger gewinnt beide Spiele 3:0 (ebenfalls 4 Punkte, bessere Leg-Differenz).
      while (plan.phase == PlanPhase.groups) {
        final m = plan.playable.first;
        String winner;
        int la, lb;
        if (big.contains(m.aId)) {
          winner = bigWins['${m.aId}${m.bId}'] ?? bigWins['${m.bId}${m.aId}']!;
          la = winner == m.aId ? 2 : 1;
          lb = 3 - la;
        } else {
          winner = small.indexOf(m.aId) < small.indexOf(m.bId) ? m.aId : m.bId;
          la = winner == m.aId ? 3 : 0;
          lb = 3 - la;
        }
        plan.reportResult(m.id, winner, legsA: la, legsB: lb);
      }
      final tBig = plan.tables().firstWhere((t) => t.length == 4);
      final tSmall = plan.tables().firstWhere((t) => t.length == 3);
      expect(tBig.first.playerId, a);
      expect(tBig.first.points, tSmall.first.points, reason: 'gleich viele Punkte');
      expect(tSmall.first.legDiff, greaterThan(tBig.first.legDiff));

      expect(plan.phase, PlanPhase.knockout);
      final r1 = plan.bracket!.roundMatches('W', 1).toList();
      final bye = r1.where((m) => m.isBye).single;
      expect({bye.a.playerId, bye.b.playerId}..remove(null), {a}, reason: 'Freilos für den Sieger der 4er-Gruppe');
      // Die übrigen 6 spielen das Viertelfinale
      final playing = r1.where((m) => !m.isBye).expand((m) => [m.a.playerId, m.b.playerId]).toSet();
      expect(playing.length, 6);
      expect(playing, isNot(contains(a)));
      // Sieger der 3er-Gruppe gegen Letzten der 4er-Gruppe
      final m2 = r1.firstWhere((m) => m.a.playerId == tSmall.first.playerId || m.b.playerId == tSmall.first.playerId);
      expect({m2.a.playerId, m2.b.playerId}, {tSmall.first.playerId, tBig.last.playerId});
    });
  }
}
