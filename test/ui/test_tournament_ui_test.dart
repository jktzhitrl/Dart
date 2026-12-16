import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/tournament_simulator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_flow_test.dart' as flow;

void main() {
  testWidgets('Admin legt Testturnier an; Simulation spielt und belegt Boards neu', (t) async {
    final (_, repo) = await flow.startApp(t, size: const Size(420, 900));
    await flow.login(t, 'Alice');
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('adminMenu')));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('testTournament')));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('testCreate')));
    await flow.settle(t);

    final list = (await t.runAsync(() => repo.watchTournaments().first))!;
    final tt = list.single;
    expect(tt.isTest, isTrue);
    expect(tt.registrations.length, 16);
    expect(tt.boards.every((b) => b.currentMatchId != null), isTrue);
    expect(find.byKey(const Key('simulatorCard')), findsOneWidget);

    // Simulation: Takte direkt auslösen (kein echter Timer im Test)
    await t.tap(find.byKey(const Key('simToggle')));
    await flow.settle(t);
    final sim = TournamentSimulator.of(tt.id);
    sim.stop();
    for (var i = 0; i < 80; i++) {
      await t.runAsync(() => sim.tick());
    }
    await flow.settle(t);
    expect(sim.confirmed, greaterThan(0));
    final now = (await t.runAsync(() => repo.watchTournament(tt.id).first))!;
    expect(now.boards.every((b) => b.currentMatchId != null), isTrue, reason: 'Boards wurden neu belegt');
    expect(now.status, TournamentStatus.running);
    expect(find.byKey(const Key('simStats')), findsOneWidget);
  });
}
