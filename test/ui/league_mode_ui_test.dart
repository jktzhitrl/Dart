import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_flow_test.dart' as flow;

void main() {
  Future<void> pick(WidgetTester t, Key dropdown, String item) async {
    await t.ensureVisible(find.byKey(dropdown));
    await t.tap(find.byKey(dropdown));
    await flow.settle(t);
    await t.tap(find.text(item).last);
    await flow.settle(t);
  }

  testWidgets('Liga + K.-o. anlegen, auslosen, veröffentlichen', (t) async {
    final (_, repo) = await flow.startApp(t, size: const Size(900, 1800));
    await flow.login(t, 'Alice');
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('newTournament')));
    await flow.settle(t);

    await pick(t, const Key('format'), TournamentFormat.leagueKnockout.label);
    expect(find.byKey(const Key('leagueInfo')), findsOneWidget);
    // Standard: genau 3 Legs pro Liga-Spiel
    expect(find.text('Immer 3 Legs spielen (Sieger nach Legs)'), findsWidgets);
    await t.enterText(find.byKey(const Key('tournamentName')), 'Liga-Cup');
    await t.ensureVisible(find.byKey(const Key('createTournament')));
    await t.tap(find.byKey(const Key('createTournament')));
    await flow.settle(t);

    final created = (await t.runAsync(() => repo.watchTournaments().first))!.single;
    expect(created.format, TournamentFormat.leagueKnockout);
    expect(created.groupFormat!.totalLegs, 3);
    expect(find.textContaining('Gruppenphase: Genau 3 Legs'), findsOneWidget);

    for (final n in ['Anna', 'Ben', 'Cem', 'Dora']) {
      await t.tap(find.byKey(const Key('addParticipant')));
      await flow.settle(t);
      await t.enterText(find.byKey(const Key('participantName')), n);
      await t.tap(find.byKey(const Key('participantAdd')));
      await flow.settle(t);
    }
    await t.ensureVisible(find.byKey(const Key('drawButton')));
    await t.tap(find.byKey(const Key('drawButton')));
    await flow.settle(t);
    expect(find.byKey(const Key('leagueDrawInfo')), findsOneWidget);
    expect(find.byKey(const Key('groupSize')), findsNothing, reason: 'keine Gruppen-Optionen im Liga-Modus');
    await t.tap(find.byKey(const Key('drawConfirm')));
    await flow.settle(t);
    expect(find.textContaining('danach K.-o.-Baum mit allen'), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('publishButton')));
    await t.tap(find.byKey(const Key('publishButton')));
    await flow.settle(t);
    final saved = (await t.runAsync(() => repo.watchTournaments().first))!.single;
    expect(saved.plan!.groups.length, 1);
    expect(saved.plan!.fixtures.length, 6);

    await t.tap(find.text('Spielplan'));
    await flow.settle(t);
    expect(find.textContaining('Runde 1'), findsWidgets);
    await t.tap(find.text('Tabelle'));
    await flow.settle(t);
    expect(find.text('Tabelle (Liga)'), findsOneWidget);
  });
}
