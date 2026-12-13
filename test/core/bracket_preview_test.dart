import 'package:darts_tournament_manager/core/tournament/bracket_preview.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<Participant> ps(int n) => [for (var i = 1; i <= n; i++) Participant(id: 'p$i', name: 'P$i')];

  test('Liga + K.-o.: Vorschau mit allen Teilnehmern, 1. gegen Letzten', () {
    final plan = TournamentPlan.draw(TournamentFormat.leagueKnockout, ps(4));
    final prev = BracketPreview.of(plan)!;
    final first = prev.bracket.roundMatches('W', 1);
    expect(first.length, 2);
    expect(prev.names[first.first.a.playerId], 'Platz 1');
    expect(prev.names[first.first.b.playerId], 'Platz 4');
  });

  test('reines K.-o. hat keine Vorschau', () {
    final plan = TournamentPlan.draw(TournamentFormat.singleElimination, ps(4));
    expect(BracketPreview.of(plan), isNull);
  });
}
