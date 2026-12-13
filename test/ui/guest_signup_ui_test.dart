import 'package:darts_tournament_manager/core/auth/permissions.dart';
import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/data/models.dart';
import 'package:darts_tournament_manager/data/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_flow_test.dart' as flow;

void main() {
  testWidgets('Zuschauer trägt sich ohne Konto ein und sieht die Bestätigung', (t) async {
    final (services, repo) = await flow.startApp(t, size: const Size(420, 900));
    const admin = AppUser(uid: 'admin', displayName: 'Admin', role: Role.admin);
    final svc = TournamentService(repo);
    final created = (await t.runAsync(() => svc.create(admin,
        name: 'Kneipen-Cup',
        format: TournamentFormat.singleElimination,
        gameType: GameType.x501,
        rules: const X01Rules(),
        openSignup: true)))!;

    await t.runAsync(() => services.auth.signInDemo('Zuschauer', Role.spectator));
    await flow.settle(t);
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.text('Kneipen-Cup'));
    await flow.settle(t);

    await t.tap(find.byKey(const Key('guestSignup')));
    await flow.settle(t);
    await t.enterText(find.byKey(const Key('guestName')), 'Gustav');
    await t.tap(find.byKey(const Key('guestConfirm')));
    await flow.settle(t);

    final saved = (await t.runAsync(() => repo.watchTournament(created.id).first))!;
    expect(saved.registrations.map((p) => p.name), ['Gustav']);
    expect(saved.guestIds.single, startsWith('guest_'));
    await flow.settle(t);
    expect(find.byKey(const Key('guestRegistered')), findsOneWidget);
    expect(find.byKey(const Key('guestSignup')), findsNothing);
  });

  testWidgets('ohne Freigabe gibt es keinen Gast-Knopf', (t) async {
    final (services, repo) = await flow.startApp(t, size: const Size(420, 900));
    const admin = AppUser(uid: 'admin', displayName: 'Admin', role: Role.admin);
    await t.runAsync(() => TournamentService(repo).create(admin,
        name: 'Geschlossen',
        format: TournamentFormat.singleElimination,
        gameType: GameType.x501,
        rules: const X01Rules()));
    await t.runAsync(() => services.auth.signInDemo('Zuschauer', Role.spectator));
    await flow.settle(t);
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.text('Geschlossen'));
    await flow.settle(t);
    expect(find.byKey(const Key('guestSignup')), findsNothing);
  });
}
