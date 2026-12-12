import 'dart:math';

import 'package:darts_tournament_manager/core/auth/permissions.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/data/local_repository.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:flutter_test/flutter_test.dart';

AppUser user(String uid, Role role) => AppUser(uid: uid, displayName: uid, role: role);

void main() {
  late LocalRepository repo;
  late TournamentService svc;
  final admin = user('admin', Role.admin);
  final player = user('pl', Role.player);

  setUp(() {
    repo = LocalRepository();
    svc = TournamentService(repo);
  });

  Future<TournamentRecord> groupsTournament({MatchFormat? groupFormat, int n = 8}) async {
    var t = await svc.create(admin,
        name: 'Gruppen',
        format: TournamentFormat.groupsKnockout,
        gameType: GameType.x301,
        rules: X01Rules(format: MatchFormat.bestOfLegs(5)),
        groupFormat: groupFormat);
    for (var i = 1; i <= n; i++) {
      t = await svc.addParticipant(admin, t, Participant(id: 'p$i', name: 'S$i'));
    }
    return t;
  }

  Future<TournamentRecord> published(TournamentRecord t) async {
    t = await svc.draw(admin, t,
        options: const PlanOptions(groupCount: 2, groupSize: null, advancePerGroup: 2), rng: Random(1));
    return svc.publish(admin, t);
  }

  test('Gruppenphase mit weniger Legs, K.-o.-Phase mit Best of 5', () async {
    var t = await published(await groupsTournament(groupFormat: MatchFormat.bestOfLegs(3)));
    expect(t.rulesFor(groupPhase: true).format.legsToWinSet, 2);
    expect(t.rulesFor(groupPhase: false).format.legsToWinSet, 3);

    // Gruppenspiel: Best of 3 = 2 Legs zum Sieg
    final gm = await svc.startMatch(admin, t, t.plan!.playable.first);
    expect(t.plan!.isGroupMatch(t.plan!.playable.first.id), isTrue);
    expect(gm.x01!.rules.format.legsToWinSet, 2);
    expect(gm.x01!.rules.format.setsToWin, 1);

    // Gruppenphase beenden (Ergebnisse direkt im Plan), danach K.-o.
    t = (await repo.watchTournament(t.id).first)!;
    final plan = TournamentPlan.fromJson(t.plan!.toJson());
    for (final f in List.of(plan.fixtures)) {
      if (!f.isPlayed) plan.reportResult(f.id, f.homeId, legsA: 2, legsB: 0);
    }
    expect(plan.phase, PlanPhase.knockout);
    t = await repo.saveTournament(t.copyWith(plan: plan));
    final ko = t.plan!.playable.first;
    expect(t.plan!.isGroupMatch(ko.id), isFalse);
    final km = await svc.startMatch(admin, t, ko);
    expect(km.x01!.rules.format.legsToWinSet, 3, reason: 'K.-o. = Best of 5');
  });

  test('ohne eigenes Gruppenformat gilt überall dasselbe', () async {
    final t = await published(await groupsTournament());
    expect(t.groupFormat, isNull);
    final m = await svc.startMatch(admin, t, t.plan!.playable.first);
    expect(m.x01!.rules.format.legsToWinSet, 3);
  });

  test('Gruppenformat wird nur bei Gruppen + K.-o. übernommen und gespeichert', () async {
    final other = await svc.create(admin,
        name: 'KO',
        format: TournamentFormat.singleElimination,
        gameType: GameType.x501,
        rules: const X01Rules(),
        groupFormat: MatchFormat.bestOfLegs(1));
    expect(other.groupFormat, isNull);
    final t = await groupsTournament(groupFormat: MatchFormat.bestOfLegs(1));
    final copy = TournamentRecord.fromJson(t.toJson());
    expect(copy.groupFormat!.legsToWinSet, 1);
    expect(TournamentRecord.fromJson({...t.toJson()}..remove('groupFormat')).groupFormat, isNull);
  });

  test('Format ändern: nur Leitung und nur vor der Veröffentlichung', () async {
    var t = await groupsTournament();
    expect(() => svc.updateFormats(player, t, format: MatchFormat.bestOfLegs(3)),
        throwsA(isA<Exception>()));
    t = await svc.updateFormats(admin, t,
        format: MatchFormat.bestOfLegs(7), groupFormat: MatchFormat.bestOfLegs(3));
    expect(t.rules.format.legsToWinSet, 4);
    expect(t.groupFormat!.legsToWinSet, 2);
    // zurück auf "wie K.-o."
    t = await svc.updateFormats(admin, t, format: MatchFormat.bestOfLegs(7));
    expect(t.groupFormat, isNull);
    t = await published(t);
    await expectLater(svc.updateFormats(admin, t, format: MatchFormat.bestOfLegs(1)), throwsStateError);
  });

  test('Plan erkennt Gruppenspiele nur bei Gruppen + K.-o.', () {
    final ps = [for (var i = 1; i <= 4; i++) Participant(id: 'p$i', name: 'S$i')];
    final rr = TournamentPlan.draw(TournamentFormat.roundRobin, ps, rng: Random(1));
    expect(rr.isGroupMatch(rr.playable.first.id), isFalse);
    final g = TournamentPlan.draw(TournamentFormat.groupsKnockout, ps,
        options: const PlanOptions(groupCount: 2, groupSize: null), rng: Random(1));
    expect(g.isGroupMatch(g.playable.first.id), isTrue);
    expect(g.isGroupMatch('gibt-es-nicht'), isFalse);
  });

  test('Gruppenspiele mit fester Legs-Anzahl und alle kommen weiter', () async {
    var t = await groupsTournament(groupFormat: MatchFormat.fixedLegs(3), n: 6);
    t = await svc.draw(admin, t,
        options: const PlanOptions(groupSize: 0, advancePerGroup: 0), rng: Random(1));
    t = await svc.publish(admin, t);
    expect(t.plan!.groups.length, 1);
    final m = await svc.startMatch(admin, t, t.plan!.playable.first);
    expect(m.x01!.rules.format.totalLegs, 3);
    expect(m.x01!.rules.format.isFixedLegs, isTrue);
    // K.-o.-Format bleibt unberührt
    expect(t.rulesFor(groupPhase: false).format.totalLegs, isNull);
    final copy = TournamentRecord.fromJson(t.toJson());
    expect(copy.groupFormat!.totalLegs, 3);
  });
}
