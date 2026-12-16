import 'dart:math';

import '../checkout/checkout_calculator.dart';
import '../models/rules.dart';
import '../x01/x01_match.dart';

/// Erzeugt plausible Aufnahmen für Testturniere (Simulation ohne echte Würfe).
///
/// [skill] 0..1 verschiebt den Durchschnitt (ca. 40 bis 70 Punkte je Aufnahme)
/// und die Checkout-Quote. Es werden nur gültige Gesamtpunktzahlen erzeugt.
class VisitSimulator {
  final Random rng;
  const VisitSimulator(this.rng);

  /// Unmögliche Drei-Dart-Summen.
  static const _impossible = {163, 166, 169, 172, 173, 175, 176, 178, 179};

  /// Stabile Spielstärke je Spieler (aus der ID), damit Tabellen nicht zufällig wirken.
  static double skillOf(String playerId) {
    var h = 0;
    for (final c in playerId.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return (h % 1000) / 1000;
  }

  X01Match next(X01Match m) {
    final s = m.state;
    final p = s.currentPlayer;
    final rem = s.remaining[p];
    final skill = skillOf(m.playerIds[p]);
    final calc = CheckoutCalculator(outMode: m.rules.outMode);

    final route = calc.standardRoute(rem);
    if (route != null) {
      final base = rem <= 40 ? 0.35 : (rem <= 100 ? 0.18 : 0.07);
      if (rng.nextDouble() < base + skill * 0.15) {
        return m.submitTotal(rem, dartsUsed: route.darts.length, checkoutAttempts: 1);
      }
      if (rem <= 60) {
        // Verpasst: wenig oder gar nichts treffen, nie überwerfen.
        final miss = rng.nextInt(max(1, min(rem - 1, 20)));
        final total = rem - miss < 2 ? 0 : miss;
        return m.submitTotal(total, dartsUsed: 3, checkoutAttempts: rem <= 50 ? 1 + rng.nextInt(3) : 0);
      }
    }
    var score = _typicalScore(skill);
    final maxSafe = m.rules.outMode == OutMode.single ? rem - 1 : rem - 2;
    if (score > maxSafe) score = max(0, maxSafe - rng.nextInt(20));
    while (_impossible.contains(score) || score < 0) {
      score--;
    }
    return m.submitTotal(score, dartsUsed: 3);
  }

  int _typicalScore(double skill) {
    final roll = rng.nextDouble();
    if (roll < 0.01 + skill * 0.03) return 180;
    if (roll < 0.05 + skill * 0.08) return 100 + rng.nextInt(41); // 100..140
    // Grob normalverteilt um 40..70
    final mean = 40 + skill * 30;
    final g = (rng.nextDouble() + rng.nextDouble() + rng.nextDouble() - 1.5) * 30;
    return (mean + g).round().clamp(0, 99);
  }
}
