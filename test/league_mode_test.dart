import 'dart:math';

import 'package:darts_tournament_manager/core/auth/permissions.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/data/local_repository.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:flutter_test/flutter_test.dart';

List<Participant> ps(int n) => [for (var i = 1; i <= n; i++) Participant(id: 'p$i', name: 'S$i')];

/// Kleinere Nummer gewinnt jedes Spiel mit 3:0 (bzw. 0:3).
void playPhase(TournamentPlan plan, PlanPhase phase) {
  var guard = 0;
  while (plan.phase == phase && guard++ < 500) {
    final m = plan.playable.first;
    final ids = [...m.playerIds]..sort((a, b) => int.parse(a.substring(1)).compareTo(int.parse(b.substring(1))));
    final aWins = ids.first == m.aId;
    plan.reportResult(m.id, ids.first, legsA: aWins ? 3 : 0, legsB: aWins ? 0 : 3);
  }
}

void main() {
  group('Modus Liga + K.-o. (alle kommen weiter)', () {
    test('Format-Eigenschaften', () {
      expect(TournamentFormat.leagueKnockout.hasGroupStage, isTrue);
      expect(TournamentFormat.groupsKnockout.hasGroupStage, isTrue);
      expect(TournamentFormat.roundRobin.hasGroupStage, isFalse);
      expect(TournamentFormat.leagueKnockout.label, contains('alle kommen weiter'));
    });

    test('Auslosung: eine Gruppe, jeder gegen jeden, Optionen werden festgelegt', () {
      // Selbst abweichende Optionen ändern nichts: immer eine Gruppe, alle weiter.
      final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps(8),
          options: const PlanOptions(groupSize: 4, advancePerGroup: 2), rng: Random(1));
      expect(plan.groups.length, 1);
      expect(plan.groups.single.playerIds.length, 8);
      expect(plan.fixtures.length, 28);
      expect(plan.options.advancePerGroup, 0);
      expect(plan.options.groupSize, 0);
      expect(plan.phase, PlanPhase.groups);
      expect(plan.playable.first.label, startsWith('Liga · Runde'));
      expect(plan.isGroupMatch(plan.playable.first.id), isTrue);
    });

    test('nach der Liga: alle im Baum, 1. gegen Letzten, Freilose für die Besten', () {
      final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps(6), rng: Random(2));
      playPhase(plan, PlanPhase.groups);
      expect(plan.phase, PlanPhase.knockout);
      expect(plan.bracket!.matches.expand((m) => m.playerIds).toSet().length, 6);
      final byes = plan.bracket!.matches.where((m) => m.isBye).map((m) => m.winnerId).toSet();
      expect(byes, {'p1', 'p2'});
      final real = plan.bracket!.roundMatches('W', 1).where((m) => !m.isBye).map((m) => {m.a.playerId, m.b.playerId}).toList();
      expect(real, containsAll([{'p3', 'p6'}, {'p4', 'p5'}]));
      expect(plan.isGroupMatch(plan.playable.first.id), isFalse, reason: 'K.-o.-Spiele zählen nicht zur Liga');
      playPhase(plan, PlanPhase.knockout);
      expect(plan.isComplete, isTrue);
      expect(plan.championId, 'p1');
    });

    test('Tabelle: Punkte (Sieg = 2) und Leg-Differenz', () {
      final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps(4), rng: Random(3));
      playPhase(plan, PlanPhase.groups);
      final t = plan.tables().single;
      expect(t.map((r) => r.playerId), ['p1', 'p2', 'p3', 'p4']);
      expect(t.map((r) => r.points), [6, 4, 2, 0]);
      expect(t.first.legDiff, 9);
    });

    test('Speichern und Laden mitten in der Liga', () {
      final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps(4), rng: Random(4));
      final m = plan.playable.first;
      plan.reportResult(m.id, m.aId, legsA: 2, legsB: 1);
      final copy = TournamentPlan.fromJson(plan.toJson());
      expect(copy.format, TournamentFormat.leagueKnockout);
      expect(copy.fixtures.where((f) => f.isPlayed).length, 1);
      expect(copy.options.advancePerGroup, 0);
    });

    test('2 Spieler: Liga mit einem Spiel, dann Finale', () {
      final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps(2), rng: Random(5));
      expect(plan.fixtures.length, 1);
      playPhase(plan, PlanPhase.groups);
      expect(plan.phase, PlanPhase.knockout);
      playPhase(plan, PlanPhase.knockout);
      expect(plan.isComplete, isTrue);
    });
  });

  group('Modus im Turnier-Ablauf', () {
    late LocalRepository repo;
    late TournamentService svc;
    final admin = AppUser(uid: 'admin', displayName: 'admin', role: Role.admin);

    setUp(() {
      repo = LocalRepository();
      svc = TournamentService(repo);
    });

    test('Ligaspiele mit fester Legs-Anzahl, K.-o. mit Best of 5', () async {
      var t = await svc.create(admin,
          name: 'Liga-Cup',
          format: TournamentFormat.leagueKnockout,
          gameType: GameType.x301,
          rules: X01Rules(format: MatchFormat.bestOfLegs(5)),
          groupFormat: MatchFormat.fixedLegs(3));
      expect(t.groupFormat!.totalLegs, 3);
      for (var i = 1; i <= 4; i++) {
        t = await svc.addParticipant(admin, t, Participant(id: 'p$i', name: 'S$i'));
      }
      t = await svc.draw(admin, t, rng: Random(1));
      t = await svc.publish(admin, t);
      final gm = await svc.startMatch(admin, t, t.plan!.playable.first);
      expect(gm.x01!.rules.format.totalLegs, 3);

      // Liga abschließen, dann K.-o.
      t = (await repo.watchTournament(t.id).first)!;
      final plan = TournamentPlan.fromJson(t.plan!.toJson());
      playPhase(plan, PlanPhase.groups);
      t = await repo.saveTournament(t.copyWith(plan: plan));
      final km = await svc.startMatch(admin, t, t.plan!.playable.first);
      expect(km.x01!.rules.format.totalLegs, isNull);
      expect(km.x01!.rules.format.legsToWinSet, 3, reason: 'Best of 5');
    });

    test('Legs ändern vor der Veröffentlichung', () async {
      var t = await svc.create(admin,
          name: 'Liga',
          format: TournamentFormat.leagueKnockout,
          gameType: GameType.x501,
          rules: const X01Rules(),
          groupFormat: MatchFormat.fixedLegs(3));
      t = await svc.updateFormats(admin, t,
          format: MatchFormat.bestOfLegs(7), groupFormat: MatchFormat.fixedLegs(5));
      expect(t.groupFormat!.totalLegs, 5);
      expect(t.rules.format.legsToWinSet, 4);
    });
  });
}
