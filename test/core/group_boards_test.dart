import 'package:darts_tournament_manager/core/tournament/board_scheduler.dart';
import 'package:darts_tournament_manager/core/tournament/participant.dart';
import 'package:darts_tournament_manager/core/tournament/tournament_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Boards je Gruppe', () {
    test('2 Gruppen, 2 Boards: Gruppe 1 → Board 1, Gruppe 2 → Board 2', () {
      expect(BoardScheduler.boardIndicesForGroup(0, 2, 2), [0]);
      expect(BoardScheduler.boardIndicesForGroup(1, 2, 2), [1]);
    });
    test('mehr Boards als Gruppen werden reihum verteilt', () {
      expect(BoardScheduler.boardIndicesForGroup(0, 2, 4), [0, 2]);
      expect(BoardScheduler.boardIndicesForGroup(1, 2, 4), [1, 3]);
    });
    test('weniger Boards als Gruppen: Gruppen teilen sich Boards', () {
      expect(BoardScheduler.boardIndicesForGroup(2, 3, 2), [0]);
      expect(BoardScheduler.boardIndicesForGroup(0, 2, 0), isEmpty);
    });
  });

  test('Scheduler setzt Gruppenspiele nur auf das eigene Board', () {
    final out = const BoardScheduler().assign(
      ready: const [
        PendingMatch('g2a', 1, ['c', 'd'], allowedBoardIds: {'b2'}),
        PendingMatch('g2b', 1, ['e', 'f'], allowedBoardIds: {'b2'}),
        PendingMatch('g1a', 1, ['a', 'b'], allowedBoardIds: {'b1'}),
      ],
      boards: const [Board(id: 'b1', name: 'Board 1'), Board(id: 'b2', name: 'Board 2')],
    );
    expect({for (final a in out) a.matchId: a.boardId}, {'g2a': 'b2', 'g1a': 'b1'});
  });

  test('Plan kennt die Gruppe einer Begegnung', () {
    final plan = TournamentPlan.draw(
      TournamentFormat.groupsKnockout,
      [for (var i = 1; i <= 8; i++) Participant(id: 'p$i', name: 'P$i')],
      options: const PlanOptions(groupCount: 2, advancePerGroup: 2),
    );
    expect(plan.hasMultipleGroups, isTrue);
    for (final f in plan.fixtures) {
      expect(plan.groupOfMatch(f.id), f.group);
      expect(plan.groups[f.group!].playerIds, containsAll([f.homeId, f.awayId]));
    }
  });
}
