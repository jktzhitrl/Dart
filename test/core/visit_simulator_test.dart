import 'dart:math';

import 'package:darts_tournament_manager/core/models/rules.dart';
import 'package:darts_tournament_manager/core/sim/visit_simulator.dart';
import 'package:darts_tournament_manager/core/x01/x01_match.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Simulation spielt komplette Matches regelkonform zu Ende', () {
    for (var seed = 0; seed < 40; seed++) {
      final sim = VisitSimulator(Random(seed));
      var m = X01Match(
        rules: X01Rules(format: seed.isEven ? MatchFormat.fixedLegs(3) : MatchFormat.bestOfLegs(7)),
        playerIds: ['p$seed', 'q$seed'],
      );
      var guard = 0;
      while (m.state.winnerIndex == null && guard++ < 2000) {
        m = sim.next(m);
        final v = m.lastVisit!;
        expect(v.points, inInclusiveRange(0, 180));
        expect(v.dartsThrown, inInclusiveRange(1, 3));
      }
      expect(m.state.winnerIndex, isNotNull, reason: 'Seed $seed endet');
      final legs = m.state.totalLegsWon;
      if (seed.isEven) {
        expect(legs[0] + legs[1], 3);
      } else {
        expect(legs.reduce(max), 4);
      }
    }
  });

  test('Spielstärke ist je Spieler stabil', () {
    expect(VisitSimulator.skillOf('abc'), VisitSimulator.skillOf('abc'));
    expect(VisitSimulator.skillOf('abc'), inInclusiveRange(0, 1));
  });
}
