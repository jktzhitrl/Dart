import 'bracket.dart';
import 'participant.dart';
import 'seeding.dart';
import 'tournament_plan.dart';

/// Vorschau des K.-o.-Baums während der Gruppen-/Liga-Phase. Die Plätze sind
/// Platzhalter ("Gruppe A · Platz 1"); die endgültige Setzung ergibt sich
/// erst aus den Tabellen.
class BracketPreview {
  final Bracket bracket;
  final Map<String, String> names;
  const BracketPreview(this.bracket, this.names);

  /// `null`, wenn das Format keine Gruppenphase hat oder zu wenige Qualifikanten.
  static BracketPreview? of(TournamentPlan plan) {
    if (!plan.format.hasGroupStage || plan.groups.isEmpty) return null;
    final adv = plan.options.advancePerGroup;
    final slots = <(String id, String label)>[];
    final single = plan.groups.length == 1;
    if (adv <= 0) {
      // Alle kommen weiter: Setzung nach Tabellenplatz in der Liga.
      final n = plan.groups.fold<int>(0, (s, g) => s + g.playerIds.length);
      // Mehrere Gruppen: erst alle Gruppensieger, dann alle Zweiten …;
      // innerhalb eines Platzes entscheiden Punkte und Legs.
      final g = plan.groups.length;
      for (var i = 1; i <= n; i++) {
        slots.add(('ph:$i', single ? 'Platz $i' : '${(i - 1) ~/ g + 1}. Platz · Nr. $i'));
      }
    } else {
      for (var r = 1; r <= adv; r++) {
        for (final g in plan.groups) {
          slots.add(('ph:${g.name}:$r', single ? 'Platz $r' : '${g.name} · Platz $r'));
        }
      }
    }
    if (slots.length < 2) return null;
    final size = nextPowerOfTwo(slots.length);
    final order = seedOrder(size);
    final pos = [for (final s in order) s <= slots.length ? slots[s - 1].$1 : null];
    final b = Bracket.singleElimination([
      for (final p in pos) p == null ? null : Participant(id: p, name: p),
    ]);
    return BracketPreview(b, {for (final s in slots) s.$1: s.$2});
  }
}
