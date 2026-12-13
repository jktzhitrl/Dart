import 'round_robin.dart';

/// Ein Dartboard (Spielfeld) mit aktuell zugewiesener Begegnung.
class Board {
  final String id;
  final String name;
  final String? currentMatchId;
  const Board({required this.id, required this.name, this.currentMatchId});
  bool get isFree => currentMatchId == null;
}

class BoardAssignment {
  final String matchId;
  final String boardId;
  const BoardAssignment(this.matchId, this.boardId);
}

/// Eine zuweisbare Begegnung.
class PendingMatch {
  final String id;
  final int round;
  final List<String> playerIds;

  /// Boards, auf denen die Begegnung gespielt werden darf (z. B. das Board der
  /// eigenen Gruppe). `null` = jedes Board.
  final Set<String>? allowedBoardIds;
  const PendingMatch(this.id, this.round, this.playerIds, {this.allowedBoardIds});

  factory PendingMatch.fromFixture(Fixture f) => PendingMatch(f.id, f.round, f.playerIds);
}

/// Weist freie Boards den nächsten spielbaren Begegnungen zu.
///
/// Regeln: Es werden nur Begegnungen vergeben, deren Spieler gerade nicht
/// spielen und mindestens [minRest] Pause hatten. Frühere Runden haben Vorrang.
class BoardScheduler {
  final Duration minRest;
  const BoardScheduler({this.minRest = const Duration(minutes: 5)});

  /// [playingNow]: Spieler in laufenden Begegnungen. [lastFinished]: Zeitpunkt
  /// des letzten Spielendes je Spieler.
  List<BoardAssignment> assign({
    required List<PendingMatch> ready,
    required List<Board> boards,
    Set<String> playingNow = const {},
    Map<String, DateTime> lastFinished = const {},
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final free = boards.where((b) => b.isFree).toList();
    final busy = {...playingNow};
    final queue = [...ready]..sort((a, b) => a.round.compareTo(b.round));
    final out = <BoardAssignment>[];
    for (final m in queue) {
      if (free.isEmpty) break;
      if (m.playerIds.any(busy.contains)) continue;
      final rested = m.playerIds.every((p) {
        final last = lastFinished[p];
        return last == null || t.difference(last) >= minRest;
      });
      if (!rested) continue;
      final idx = m.allowedBoardIds == null
          ? 0
          : free.indexWhere((b) => m.allowedBoardIds!.contains(b.id));
      if (idx < 0) continue;
      final board = free.removeAt(idx);
      out.add(BoardAssignment(m.id, board.id));
      busy.addAll(m.playerIds);
    }
    return out;
  }

  /// Board-Indizes (0-basiert), die zu Gruppe [group] gehören: Board j gehört
  /// zu Gruppe j % [groupCount]. Gruppe 1 spielt also an Board 1, Gruppe 2 an
  /// Board 2 usw.; überzählige Boards werden reihum verteilt. Bei weniger
  /// Boards als Gruppen teilen sich Gruppen ein Board.
  static List<int> boardIndicesForGroup(int group, int groupCount, int boardCount) {
    if (boardCount <= 0 || groupCount <= 0) return const [];
    if (boardCount < groupCount) return [group % boardCount];
    return [for (var j = 0; j < boardCount; j++) if (j % groupCount == group) j];
  }

  /// Spieler, die noch in der Ruhepause sind (für die Anzeige "Pause bis ...").
  Map<String, Duration> restingPlayers(Map<String, DateTime> lastFinished, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final out = <String, Duration>{};
    lastFinished.forEach((p, last) {
      final left = minRest - t.difference(last);
      if (left > Duration.zero) out[p] = left;
    });
    return out;
  }
}
