import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/sim/visit_simulator.dart';
import 'models.dart';
import 'repository.dart';
import 'services.dart';

/// Spielt in einem Testturnier alle laufenden Begegnungen automatisch durch:
/// eine Aufnahme pro Spiel und Takt, am Ende wird das Ergebnis bestätigt,
/// wodurch die Boards (bei aktiver Board-Automatik) die nächsten Spiele erhalten.
///
/// Spiele, in die jemand anderes eingibt (z. B. ein Board-Tablet), werden
/// erkannt und ab dann nicht mehr angefasst – so kann man einzelne Boards
/// selbst spielen, während der Rest simuliert wird.
class TournamentSimulator extends ChangeNotifier {
  static final _instances = <String, TournamentSimulator>{};
  static TournamentSimulator of(String tournamentId) =>
      _instances.putIfAbsent(tournamentId, () => TournamentSimulator._(tournamentId));

  final String tournamentId;
  TournamentSimulator._(this.tournamentId);

  static const speeds = {
    'Langsam': Duration(seconds: 4),
    'Normal': Duration(milliseconds: 1500),
    'Schnell': Duration(milliseconds: 400),
  };

  bool get running => _timer != null;
  String speed = 'Normal';
  int visits = 0;
  int confirmed = 0;
  String? lastError;
  final _mine = <String, int>{}; // matchId -> Version nach eigener Eingabe
  final manual = <String>{};
  final _sim = VisitSimulator(Random());
  Timer? _timer;
  bool _busy = false;
  AppRepository? _repo;
  TournamentService? _svc;
  AppUser? _by;

  void start(AppRepository repo, TournamentService svc, AppUser by) {
    _repo = repo;
    _svc = svc;
    _by = by;
    lastError = null;
    _timer?.cancel();
    _timer = Timer.periodic(speeds[speed]!, (_) => tick());
    notifyListeners();
    tick();
  }

  void setSpeed(String s) {
    speed = s;
    if (running) start(_repo!, _svc!, _by!);
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  /// Ein Takt: je laufendem (nicht manuellem) Spiel eine Aufnahme.
  @visibleForTesting
  Future<void> tick() async {
    if (_busy || _repo == null) return;
    _busy = true;
    try {
      final repo = _repo!, svc = _svc!, by = _by!;
      final t = await repo.watchTournament(tournamentId).first;
      if (t == null || t.status == TournamentStatus.finished || t.trash != null) {
        stop();
        return;
      }
      final matches = await repo.watchMatches(tournamentId: tournamentId).first;
      final active = matches.where((m) =>
          m.x01 != null &&
          (m.status == MatchStatus.live || m.status == MatchStatus.awaitingConfirmation) &&
          !manual.contains(m.id));
      var any = false;
      for (final m in active) {
        any = true;
        final known = _mine[m.id];
        if ((known == null && m.x01!.visits.isNotEmpty) ||
            (known != null && known != m.version)) {
          manual.add(m.id);
          continue;
        }
        try {
          var saved = m;
          if (!m.isFinished) {
            saved = await repo.updateMatch(m.id, (c) => c.copyWith(x01: _sim.next(c.x01!)),
                expectedVersion: m.version);
            _mine[m.id] = saved.version;
            visits++;
          }
          if (saved.isFinished) {
            await svc.confirmResult(by, saved);
            _mine.remove(m.id);
            confirmed++;
          }
        } on VersionConflict {
          manual.add(m.id);
        }
      }
      if (!any && t.autoBoards && t.boards.any((b) => b.currentMatchId == null)) {
        await svc.fillBoards(by, t);
      }
    } on Object catch (e) {
      lastError = '$e';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
