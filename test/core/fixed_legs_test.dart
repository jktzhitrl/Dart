import 'dart:math';

import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/core/x01/x01_match.dart';
import 'package:flutter_test/flutter_test.dart';

X01Match fixed(int n, {int start = 40}) => X01Match(
      rules: X01Rules(startScore: start, format: MatchFormat.fixedLegs(n)),
      playerIds: const ['a', 'b'],
    );

/// Spieler [winner] gewinnt das nächste Leg (der andere wirft 0).
X01Match winLeg(X01Match m, int winner) {
  var x = m;
  final leg = x.state.legNo;
  var guard = 0;
  while (x.state.legNo == leg && !x.isFinished && guard++ < 10) {
    x = x.state.currentPlayer == winner ? x.submitTotal(40, dartsUsed: 1) : x.submitTotal(0);
  }
  return x;
}

void main() {
  group('Feste Anzahl Legs', () {
    test('Format: Beschriftung, JSON, bestOfLegsCount', () {
      final f = MatchFormat.fixedLegs(3);
      expect(f.label, 'Genau 3 Legs');
      expect(f.isFixedLegs, isTrue);
      expect(f.bestOfLegsCount, 3);
      final copy = MatchFormat.fromJson(f.toJson());
      expect(copy.totalLegs, 3);
      expect(MatchFormat.bestOfLegs(3).isFixedLegs, isFalse);
      expect(MatchFormat.fromJson(MatchFormat.bestOfLegs(3).toJson()).totalLegs, isNull);
      expect(() => MatchFormat.fixedLegs(0), throwsArgumentError);
    });

    test('bei 2:0 wird das dritte Leg trotzdem gespielt; Sieger nach Legs', () {
      var m = fixed(3);
      m = winLeg(m, 0);
      m = winLeg(m, 0);
      expect(m.isFinished, isFalse, reason: '2:0 beendet das Match nicht');
      expect(m.state.totalLegsWon, [2, 0]);
      m = winLeg(m, 1);
      expect(m.isFinished, isTrue);
      expect(m.state.totalLegsWon, [2, 1]);
      expect(m.state.winnerIndex, 0);
      expect(m.state.legResults.length, 3);
    });

    test('2:1 für den Gegner: er gewinnt, auch wenn er zuerst hinten lag', () {
      var m = fixed(3);
      m = winLeg(m, 0);
      m = winLeg(m, 1);
      expect(m.isFinished, isFalse);
      m = winLeg(m, 1);
      expect(m.state.winnerIndex, 1);
      expect(m.state.totalLegsWon, [1, 2]);
    });

    test('3:0 endet nach genau drei Legs', () {
      var m = fixed(3);
      for (var i = 0; i < 3; i++) {
        m = winLeg(m, 0);
      }
      expect(m.state.winnerIndex, 0);
      expect(m.state.legResults.length, 3);
      expect(() => m.submitTotal(10), throwsA(isA<MatchStateError>()));
    });

    test('gerade Anzahl mit Gleichstand: Entscheidungsleg', () {
      var m = fixed(2);
      m = winLeg(m, 0);
      m = winLeg(m, 1);
      expect(m.isFinished, isFalse, reason: '1:1 nach 2 Legs');
      m = winLeg(m, 1);
      expect(m.state.winnerIndex, 1);
      expect(m.state.legResults.length, 3);
    });

    test('Undo des letzten Legs öffnet das Match wieder; Bull-Off nicht nötig', () {
      var m = fixed(3);
      m = winLeg(m, 0);
      m = winLeg(m, 0);
      m = winLeg(m, 1);
      expect(m.isFinished, isTrue);
      m = m.undo();
      expect(m.isFinished, isFalse);
      expect(m.isDeciderLeg, isFalse);
    });

    test('JSON-Roundtrip erhält Format und Spielstand', () {
      var m = fixed(3);
      m = winLeg(m, 0);
      final copy = X01Match.fromJson(m.toJson());
      expect(copy.rules.format.totalLegs, 3);
      expect(copy.state.totalLegsWon, [1, 0]);
    });

    test('Standard-Format bleibt unverändert (First to)', () {
      var m = X01Match(
        rules: const X01Rules(startScore: 40, format: MatchFormat(legsToWinSet: 2)),
        playerIds: const ['a', 'b'],
      );
      m = winLeg(m, 0);
      m = winLeg(m, 0);
      expect(m.state.winnerIndex, 0);
      expect(m.state.legResults.length, 2);
    });
  });

  group('Gruppenphase: alle kommen weiter, Setzung nach Tabelle', () {
    List<Participant> ps(int n) => [for (var i = 1; i <= n; i++) Participant(id: 'p$i', name: 'S$i')];

    /// Kleinere Nummer gewinnt jedes Spiel (3:0).
    void playGroups(TournamentPlan plan) {
      var guard = 0;
      while (plan.phase == PlanPhase.groups && guard++ < 200) {
        final m = plan.playable.first;
        final ids = [...m.playerIds]..sort((a, b) => int.parse(a.substring(1)).compareTo(int.parse(b.substring(1))));
        plan.reportResult(m.id, ids.first, legsA: m.aId == ids.first ? 3 : 0, legsB: m.aId == ids.first ? 0 : 3);
      }
    }

    test('eine Gruppe, alle weiter: 1. gegen Letzten, 2. gegen Vorletzten', () {
      final plan = TournamentPlan.draw(TournamentFormat.groupsKnockout, ps(8),
          options: const PlanOptions(groupSize: 0, advancePerGroup: 0), rng: Random(1));
      expect(plan.groups.length, 1);
      expect(plan.groups.single.playerIds.length, 8);
      expect(plan.fixtures.length, 28, reason: 'jeder gegen jeden');
      playGroups(plan);
      expect(plan.phase, PlanPhase.knockout);
      final r1 = plan.bracket!.roundMatches('W', 1);
      expect(r1.length, 4);
      final pairs = [for (final m in r1) {m.a.playerId, m.b.playerId}];
      expect(pairs, containsAll([
        {'p1', 'p8'},
        {'p4', 'p5'},
        {'p2', 'p7'},
        {'p3', 'p6'},
      ]));
      // Setzplätze 1 und 2 treffen sich erst im Finale
      playAll(plan);
      expect(plan.isComplete, isTrue);
      expect(plan.championId, 'p1');
    });

    test('sechs Spieler, eine Gruppe: die besten zwei haben ein Freilos', () {
      final plan = TournamentPlan.draw(TournamentFormat.groupsKnockout, ps(6),
          options: const PlanOptions(groupSize: 0, advancePerGroup: 0), rng: Random(2));
      playGroups(plan);
      final byes = plan.bracket!.matches.where((m) => m.isBye).map((m) => m.winnerId).toSet();
      expect(byes, {'p1', 'p2'});
      final real = plan.bracket!.roundMatches('W', 1).where((m) => !m.isBye).map((m) => {m.a.playerId, m.b.playerId}).toList();
      expect(real, containsAll([{'p3', 'p6'}, {'p4', 'p5'}]));
    });

    test('zwei Gruppen, alle weiter: alle 6 im Baum, gruppenübergreifend nach Ergebnis gesetzt', () {
      final plan = TournamentPlan.draw(TournamentFormat.groupsKnockout, ps(6),
          options: const PlanOptions(groupCount: 2, groupSize: null, advancePerGroup: 0), rng: Random(3));
      expect(plan.groups.length, 2);
      playGroups(plan);
      final inBracket = plan.bracket!.matches.expand((m) => m.playerIds).toSet();
      expect(inBracket.length, 6);
      expect(plan.bracket!.roundMatches('W', 1).where((m) => m.a.dead || m.b.dead).length, 2, reason: 'zwei Freilose');
      playAll(plan);
      expect(plan.isComplete, isTrue);
    });

    test('Qualifikation weiterhin möglich (2 je Gruppe)', () {
      final plan = TournamentPlan.draw(TournamentFormat.groupsKnockout, ps(8),
          options: const PlanOptions(groupCount: 2, groupSize: null, advancePerGroup: 2), rng: Random(4));
      playGroups(plan);
      expect(plan.bracket!.matches.expand((m) => m.playerIds).toSet().length, 4);
    });

    test('JSON-Roundtrip der Optionen (alle weiter, eine Gruppe)', () {
      final plan = TournamentPlan.draw(TournamentFormat.groupsKnockout, ps(4),
          options: const PlanOptions(groupSize: 0, advancePerGroup: 0), rng: Random(5));
      final copy = TournamentPlan.fromJson(plan.toJson());
      expect(copy.options.advancePerGroup, 0);
      expect(copy.options.groupSize, 0);
      expect(copy.groups.length, 1);
    });
  });
}

void playAll(TournamentPlan plan) {
  var guard = 0;
  while (!plan.isComplete && guard++ < 500) {
    final next = plan.playable;
    if (next.isEmpty) break;
    final m = next.first;
    final ids = [...m.playerIds]..sort((a, b) => int.parse(a.substring(1)).compareTo(int.parse(b.substring(1))));
    plan.reportResult(m.id, ids.first);
  }
}
