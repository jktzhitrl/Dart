import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:darts_tournament_manager/ui/app_settings.dart';
import 'package:darts_tournament_manager/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_flow_test.dart' as flow;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.resetForTests();
    AppColors.apply(AppPalette.green, Brightness.dark);
  });

  Future<void> pick(WidgetTester t, Key dropdown, String item) async {
    await t.ensureVisible(find.byKey(dropdown));
    await t.tap(find.byKey(dropdown));
    await flow.settle(t);
    await t.tap(find.text(item).last);
    await flow.settle(t);
  }

  testWidgets('Gruppenphase-Legs nur bei Gruppen + K.-o. wählbar und im Turnier sichtbar', (t) async {
    final (_, repo) = await flow.startApp(t, size: const Size(900, 1600));
    await flow.login(t, 'Alice');
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('newTournament')));
    await flow.settle(t);
    expect(find.byKey(const Key('groupLegs')), findsNothing, reason: 'K.-o. hat keine Gruppenphase');

    await pick(t, const Key('format'), TournamentFormat.groupsKnockout.label);
    expect(find.byKey(const Key('groupLegs')), findsOneWidget);
    expect(find.text('Legs K.-o.-Phase'), findsOneWidget);

    await pick(t, const Key('groupLegs'), 'Best of 1 (1 Leg)');
    await t.enterText(find.byKey(const Key('tournamentName')), 'Sommer-Cup');
    await t.ensureVisible(find.byKey(const Key('createTournament')));
    await t.tap(find.byKey(const Key('createTournament')));
    await flow.settle(t);

    final created = (await t.runAsync(() => repo.watchTournaments().first))!.single;
    expect(created.groupFormat!.legsToWinSet, 1);
    expect(created.rules.format.legsToWinSet, 2);
    expect(find.byKey(const Key('formatSummary')), findsOneWidget);
    expect(find.textContaining('Gruppenphase: First to 1 Legs'), findsOneWidget);
  });

  testWidgets('Legs vor der Veröffentlichung ändern', (t) async {
    final (_, repo) = await flow.startApp(t, size: const Size(900, 1600));
    await flow.login(t, 'Alice');
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('newTournament')));
    await flow.settle(t);
    await pick(t, const Key('format'), TournamentFormat.groupsKnockout.label);
    await t.enterText(find.byKey(const Key('tournamentName')), 'Winter-Cup');
    await t.ensureVisible(find.byKey(const Key('createTournament')));
    await t.tap(find.byKey(const Key('createTournament')));
    await flow.settle(t);
    expect(find.byKey(const Key('formatSummary')), findsNothing, reason: 'kein eigenes Gruppenformat');

    await t.ensureVisible(find.byKey(const Key('editFormats')));
    await t.tap(find.byKey(const Key('editFormats')));
    await flow.settle(t);
    await pick(t, const Key('groupLegs'), 'First to 2 (Best of 3)');
    await pick(t, const Key('mainLegs'), 'First to 4 (Best of 7)');
    await t.tap(find.byKey(const Key('saveFormats')));
    await flow.settle(t);

    final saved = (await t.runAsync(() => repo.watchTournaments().first))!.single;
    expect(saved.groupFormat!.legsToWinSet, 2);
    expect(saved.rules.format.legsToWinSet, 4);
    expect(find.textContaining('Gruppenphase: First to 2 Legs · K.-o.-Phase: First to 4 Legs'), findsOneWidget);
  });

  testWidgets('Gruppenphase: Immer 3 Legs spielen auswählbar', (t) async {
    final (_, repo) = await flow.startApp(t, size: const Size(900, 1600));
    await flow.login(t, 'Alice');
    await t.tap(find.text('Turniere'));
    await flow.settle(t);
    await t.tap(find.byKey(const Key('newTournament')));
    await flow.settle(t);
    await pick(t, const Key('format'), TournamentFormat.groupsKnockout.label);
    await pick(t, const Key('groupLegs'), 'Immer 3 Legs spielen (Sieger nach Legs)');
    await t.enterText(find.byKey(const Key('tournamentName')), 'Fix-Cup');
    await t.ensureVisible(find.byKey(const Key('createTournament')));
    await t.tap(find.byKey(const Key('createTournament')));
    await flow.settle(t);
    final saved = (await t.runAsync(() => repo.watchTournaments().first))!.single;
    expect(saved.groupFormat!.totalLegs, 3);
    expect(find.textContaining('Gruppenphase: Genau 3 Legs'), findsOneWidget);
  });
}
