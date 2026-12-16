import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/permissions.dart';
import '../../core/tournament/tournament_plan.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../data/services.dart';
import '../../data/tournament_simulator.dart';
import '../theme.dart';
import 'glass.dart';

/// Dialog „Testturnier anlegen“ (nur Admin). Gibt das neue Turnier zurück.
Future<TournamentRecord?> showCreateTestTournament(BuildContext context) async {
  var players = 16;
  var mode = 'liga2';
  var boards = 2;
  final svc = context.read<TournamentService>();
  final user = context.read<AppUser>();
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('Testturnier anlegen'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Legt ein öffentliches Turnier mit Testspielern an, lost aus, veröffentlicht und '
                'belegt die Boards automatisch. Danach kannst du die Spiele simulieren oder selbst eingeben.',
                style: TextStyle(color: AppColors.textDim)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('testMode'),
              isExpanded: true,
              value: mode,
              decoration: const InputDecoration(labelText: 'Modus'),
              items: const [
                DropdownMenuItem(value: 'liga2', child: Text('Liga in 2 Gruppen + K.-o.')),
                DropdownMenuItem(value: 'liga1', child: Text('Eine Liga + K.-o.')),
                DropdownMenuItem(value: 'gruppen', child: Text('Gruppenphase + K.-o.')),
                DropdownMenuItem(value: 'ko', child: Text('K.-o.-System')),
              ],
              onChanged: (v) => set(() => mode = v ?? mode),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: const Key('testPlayers'),
              isExpanded: true,
              value: players,
              decoration: const InputDecoration(labelText: 'Spieler'),
              items: [for (final n in [6, 8, 12, 16, 24, 32]) DropdownMenuItem(value: n, child: Text('$n Spieler'))],
              onChanged: (v) => set(() => players = v ?? players),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: const Key('testBoards'),
              isExpanded: true,
              value: boards,
              decoration: const InputDecoration(labelText: 'Dartboards'),
              items: [for (var n = 1; n <= 6; n++) DropdownMenuItem(value: n, child: Text('$n Board${n == 1 ? '' : 's'}'))],
              onChanged: (v) => set(() => boards = v ?? boards),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(key: const Key('testCreate'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Anlegen')),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  try {
    return await svc.createTestTournament(
      user,
      players: players,
      format: switch (mode) {
        'gruppen' => TournamentFormat.groupsKnockout,
        'ko' => TournamentFormat.singleElimination,
        _ => TournamentFormat.leagueKnockout,
      },
      groups: switch (mode) { 'liga2' || 'gruppen' => 2, _ => 1 },
      boards: boards,
    );
  } on Object catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Testturnier konnte nicht angelegt werden: $e')));
    return null;
  }
}

/// Steuerung der Simulation in Testturnieren (nur Turnierleitung).
class SimulatorCard extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  const SimulatorCard({super.key, required this.t, required this.role});

  @override
  Widget build(BuildContext context) {
    if (!t.isTest || !can(role, Permission.confirmResult)) return const SizedBox.shrink();
    final sim = TournamentSimulator.of(t.id);
    return ListenableBuilder(
      listenable: sim,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GlassCard(
          key: const Key('simulatorCard'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.science, color: AppColors.warning),
                const SizedBox(width: 8),
                const Expanded(
                    child: Text('Testturnier – Simulation',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              ]),
              const SizedBox(height: 4),
              Text(
                  'Spielt alle laufenden Spiele automatisch Aufnahme für Aufnahme und bestätigt die Ergebnisse. '
                  'Gibst du an einem Board (oder Tablet) selbst ein, wird dieses Spiel nicht mehr simuliert – '
                  'das bestätigst du dann selbst. Die App muss dafür geöffnet bleiben.',
                  style: TextStyle(color: AppColors.textDim, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                FilledButton.icon(
                  key: const Key('simToggle'),
                  icon: Icon(sim.running ? Icons.stop : Icons.play_arrow),
                  label: Text(sim.running ? 'Stoppen' : 'Simulation starten'),
                  onPressed: t.status == TournamentStatus.finished
                      ? null
                      : () => sim.running
                          ? sim.stop()
                          : sim.start(context.read<AppRepository>(), context.read<TournamentService>(),
                              context.read<AppUser>()),
                ),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    for (final s in TournamentSimulator.speeds.keys) ButtonSegment(value: s, label: Text(s)),
                  ],
                  selected: {sim.speed},
                  onSelectionChanged: (v) => sim.setSpeed(v.first),
                ),
              ]),
              const SizedBox(height: 8),
              Text(
                  '${sim.visits} Aufnahmen · ${sim.confirmed} Ergebnisse bestätigt'
                  '${sim.manual.isEmpty ? '' : ' · ${sim.manual.length} Spiel(e) manuell'}'
                  '${t.status == TournamentStatus.finished ? ' · Turnier beendet' : ''}',
                  key: const Key('simStats')),
              if (sim.lastError != null)
                Text(sim.lastError!, style: TextStyle(color: AppColors.danger, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Schalter „Boards automatisch belegen“ + „Freie Boards jetzt belegen“.
class AutoBoardsControls extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  const AutoBoardsControls({super.key, required this.t, required this.role});

  @override
  Widget build(BuildContext context) {
    if (!can(role, Permission.assignMatches) || t.boards.isEmpty) return const SizedBox.shrink();
    final svc = context.read<TournamentService>();
    final user = context.read<AppUser>();
    final messenger = ScaffoldMessenger.of(context);
    Future<void> run(Future<Object?> Function() f) async {
      try {
        await f();
      } on Object catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('$e')));
      }
    }

    final free = t.boards.where((b) => b.currentMatchId == null).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SwitchListTile(
        key: const Key('autoBoardsToggle'),
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.autorenew),
        title: const Text('Boards automatisch belegen'),
        subtitle: const Text('Nach jedem bestätigten Ergebnis startet am Board das nächste Spiel'),
        value: t.autoBoards,
        onChanged: (v) => run(() => svc.setAutoBoards(user, t, v)),
      ),
      if (t.published && free > 0 && t.status != TournamentStatus.finished)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('fillBoards'),
            icon: const Icon(Icons.play_circle_outline),
            label: Text('Freie Boards jetzt belegen ($free)'),
            onPressed: () => run(() => svc.fillBoards(user, t)),
          ),
        ),
    ]);
  }
}
