import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth/permissions.dart';
import '../../core/tournament/tournament_plan.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../data/services.dart';
import '../theme.dart';
import '../widgets/club.dart';
import '../widgets/glass.dart';
import '../widgets/test_tools.dart';
import 'live_screen.dart';
import 'scoring_screen.dart';
import 'tournament_screens.dart';

/// Turnierleitung: alles auf einen Blick – Ergebnisse bestätigen, Boards mit
/// Live-Spielstand, Warteschlange der nächsten Begegnungen.
class DirectorScreen extends StatefulWidget {
  final String tournamentId;
  const DirectorScreen({super.key, required this.tournamentId});

  @override
  State<DirectorScreen> createState() => _DirectorScreenState();
}

class _DirectorScreenState extends State<DirectorScreen> {
  late final Stream<TournamentRecord?> _tournament;
  late final Stream<List<MatchRecord>> _matches;
  Role _role = Role.spectator;
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
    final repo = context.read<AppRepository>();
    _tournament = repo.watchTournament(widget.tournamentId);
    _matches = repo.watchMatches(tournamentId: widget.tournamentId);
    _loadRole();
  }

  Future<void> _loadRole() async {
    final repo = context.read<AppRepository>();
    final user = context.read<AppUser>();
    try {
      final inT = await repo.memberRole(widget.tournamentId, user.uid);
      if (mounted) setState(() => _role = effectiveRole(user.role, inT));
    } catch (_) {
      if (mounted) setState(() => _role = user.role);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(String key, Future<void> Function() action) async {
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    try {
      await action();
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _confirm(MatchRecord m) => _run('confirm-${m.id}', () async {
        await context.read<TournamentService>().confirmResult(context.read<AppUser>(), m);
        _toast('Ergebnis bestätigt: ${m.players.map((p) => p.name).join(' – ')}');
      });

  Future<void> _confirmAll(List<MatchRecord> list) => _run('confirmAll', () async {
        final svc = context.read<TournamentService>();
        final user = context.read<AppUser>();
        var n = 0;
        for (final m in list) {
          // Jeweils den aktuellen Stand lesen: Nach jeder Bestätigung ändern sich Turnier und Boards.
          final fresh = await context.read<AppRepository>().watchMatch(m.id).first;
          if (fresh == null || fresh.status == MatchStatus.confirmed || !fresh.isFinished) continue;
          await svc.confirmResult(user, fresh);
          n++;
        }
        _toast('$n Ergebnisse bestätigt.');
      });

  Future<void> _fill(TournamentRecord t) => _run('fill', () async {
        final before = t.boards.where((b) => b.currentMatchId == null).length;
        final after = await context.read<TournamentService>().fillBoards(context.read<AppUser>(), t);
        final now = after.boards.where((b) => b.currentMatchId == null).length;
        _toast(before == now ? 'Gerade kein passendes Spiel für die freien Boards.' : '${before - now} Spiel(e) gestartet.');
      });

  void _open(Widget screen) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TournamentRecord?>(
      stream: _tournament,
      builder: (context, ts) {
        final t = ts.data;
        if (t == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Turnierleitung')),
            body: Center(
              child: ts.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('Turnier nicht verfügbar.'),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Turnierleitung'),
              Text(t.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFFB9C3DD))),
            ]),
            actions: [
              IconButton(
                tooltip: 'Turnier öffnen',
                icon: const Icon(Icons.emoji_events_outlined),
                onPressed: () => _open(TournamentDetailScreen(id: t.id)),
              ),
            ],
          ),
          body: StreamBuilder<List<MatchRecord>>(
            stream: _matches,
            builder: (context, ms) {
              final matches = ms.data ?? const <MatchRecord>[];
              if (!can(_role, Permission.confirmResult)) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Die Turnierleitung ist nur für Admins und die Turnierleitung dieses Turniers.',
                        textAlign: TextAlign.center),
                  ),
                );
              }
              return _body(context, t, matches);
            },
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, TournamentRecord t, List<MatchRecord> matches) {
    final plan = t.plan;
    final open = matches.where((m) => m.status != MatchStatus.confirmed && m.status != MatchStatus.voided).toList();
    final toConfirm = open.where((m) => m.isFinished).toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    final running = open.where((m) => !m.isFinished).toList();
    final confirmedCount = matches.where((m) => m.status == MatchStatus.confirmed).length;
    final byId = {for (final m in matches) m.id: m};
    final busyPlayers = open.expand((m) => m.players.map((p) => p.id)).toSet();
    final runningPlanIds = open.map((m) => m.planMatchId).whereType<String>().toSet();
    final queue = [
      if (plan != null && t.published)
        for (final pm in plan.playable)
          if (!runningPlanIds.contains(pm.id)) pm,
    ];
    final labels = {for (final pm in plan?.playable ?? const <PlanMatch>[]) pm.id: pm.label};
    final freeBoards = t.boards.where((b) => b.currentMatchId == null).toList();
    final noBoard = running.where((m) => m.boardId == null || !t.boards.any((b) => b.id == m.boardId)).toList();
    final canStart = t.published && can(_role, Permission.startMatch);

    final stats = _StatsRow(items: [
      ('Laufen', running.length, Icons.fiber_manual_record, AppColors.danger),
      ('Zu prüfen', toConfirm.length, Icons.fact_check_outlined, AppColors.isClub ? AppColors.gelb : AppColors.warning),
      ('Warten', queue.length, Icons.schedule, AppColors.textDim),
      ('Fertig', confirmedCount, Icons.check_circle_outline, AppColors.accent),
      ('Frei', freeBoards.length, Icons.adjust, AppColors.textDim),
    ]);

    final confirmSection = <Widget>[
      SectionHeading(
        'Ergebnisse bestätigen',
        trailing: toConfirm.length > 1
            ? TextButton.icon(
                key: const Key('confirmAll'),
                onPressed: _busy.contains('confirmAll') ? null : () => _confirmAll(toConfirm),
                icon: const Icon(Icons.done_all),
                label: Text('Alle (${toConfirm.length})'),
              )
            : null,
      ),
      if (toConfirm.isEmpty)
        _EmptyNote(icon: Icons.inbox_outlined, text: 'Keine offenen Ergebnisse.'),
      for (final m in toConfirm)
        _ConfirmCard(
          key: Key('toConfirm-${m.id}'),
          match: m,
          label: labels[m.planMatchId],
          board: t.boards.where((b) => b.id == m.boardId).firstOrNull?.name,
          busy: _busy.contains('confirm-${m.id}') || _busy.contains('confirmAll'),
          onConfirm: () => _confirm(m),
          onView: () => _open(LiveMatchScreen(matchId: m.id)),
          onEdit: () => _open(ScoringScreen(matchId: m.id)),
        ),
    ];

    final boardSection = <Widget>[
      SectionHeading(
        'Boards',
        trailing: canStart && freeBoards.isNotEmpty && queue.isNotEmpty
            ? TextButton.icon(
                key: const Key('directorFill'),
                onPressed: _busy.contains('fill') ? null : () => _fill(t),
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Freie belegen'),
              )
            : null,
      ),
      if (t.boards.isEmpty)
        _EmptyNote(icon: Icons.adjust, text: 'Keine Dartboards angelegt (Turnier → Übersicht).'),
      if (t.boards.isNotEmpty)
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 900 ? 3 : c.maxWidth >= 560 ? 2 : 1;
          final w = (c.maxWidth - (cols - 1) * 12) / cols;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final b in t.boards)
              SizedBox(
                width: w,
                child: _BoardCard(
                  key: Key('board-${b.id}'),
                  board: b,
                  match: b.currentMatchId == null ? null : byId[b.currentMatchId],
                  label: labels[byId[b.currentMatchId]?.planMatchId],
                  group: _groupLabel(t, b.id),
                  busy: _busy.contains('confirm-${b.currentMatchId}'),
                  onView: (m) => _open(LiveMatchScreen(matchId: m.id)),
                  onEdit: (m) => _open(ScoringScreen(matchId: m.id)),
                  onConfirm: _confirm,
                  onStart: canStart && queue.any((pm) => _fits(t, pm, b.id, busyPlayers))
                      ? () => _pickForBoard(t, b, queue, busyPlayers)
                      : null,
                ),
              ),
          ]);
        }),
      AutoBoardsControls(t: t, role: _role),
      if (noBoard.isNotEmpty) ...[
        const SizedBox(height: 8),
        const SectionHeading('Ohne Board'),
        for (final m in noBoard)
          MatchTile(match: m),
      ],
    ];

    final queueSection = <Widget>[
      SectionHeading('Als Nächstes (${queue.length})'),
      if (plan == null || !t.published)
        _EmptyNote(icon: Icons.casino_outlined, text: 'Die Auslosung ist noch nicht veröffentlicht.'),
      if (plan != null && plan.isComplete)
        _EmptyNote(
            icon: Icons.emoji_events,
            text: 'Turnier beendet – Sieger: ${plan.names[plan.championId] ?? '–'}'),
      if (plan != null && t.published && !plan.isComplete && queue.isEmpty)
        _EmptyNote(icon: Icons.hourglass_empty, text: 'Alle spielbaren Begegnungen laufen. Die nächsten folgen nach den Bestätigungen.'),
      for (final pm in queue.take(12))
        _QueueTile(
          key: Key('queue-${pm.id}'),
          pm: pm,
          names: plan!.names,
          busyPlayers: busyPlayers,
          boards: t.allowedBoardIdsFor(pm.id) == null
              ? null
              : t.boards.where((b) => t.allowedBoardIdsFor(pm.id)!.contains(b.id)).map((b) => b.name).join(', '),
          onStart: canStart ? () => showStartMatchDialog(context, t, pm, openScoring: false) : null,
        ),
      if (queue.length > 12)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('… und ${queue.length - 12} weitere', style: TextStyle(color: AppColors.textDim)),
        ),
    ];

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1000;
      final top = <Widget>[
        stats,
        const SizedBox(height: 12),
        KnockoutDistanceControl(t: t, role: _role),
        SimulatorCard(t: t, role: _role),
      ];
      if (!wide) {
        return ListView(padding: const EdgeInsets.all(16), children: [
          ...top,
          ...confirmSection,
          const SizedBox(height: 16),
          ...boardSection,
          const SizedBox(height: 16),
          ...queueSection,
          const SizedBox(height: 32),
        ]);
      }
      return ListView(padding: const EdgeInsets.all(20), children: [
        ...top,
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: boardSection)),
          const SizedBox(width: 20),
          Expanded(
            flex: 2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ...confirmSection,
              const SizedBox(height: 16),
              ...queueSection,
            ]),
          ),
        ]),
      ]);
    });
  }

  String? _groupLabel(TournamentRecord t, String boardId) {
    final plan = t.plan;
    if (plan == null || plan.groups.length <= 1 || plan.phase != PlanPhase.groups) return null;
    for (var g = 0; g < plan.groups.length; g++) {
      if (t.boardsForGroup(g).any((b) => b.id == boardId)) return 'Gruppe ${String.fromCharCode(65 + g)}';
    }
    return null;
  }

  bool _fits(TournamentRecord t, PlanMatch pm, String boardId, Set<String> busyPlayers) {
    final allowed = t.allowedBoardIdsFor(pm.id);
    return (allowed == null || allowed.contains(boardId)) && !pm.playerIds.any(busyPlayers.contains);
  }

  Future<void> _pickForBoard(TournamentRecord t, BoardInfo b, List<PlanMatch> queue, Set<String> busy) async {
    final options = queue.where((pm) => _fits(t, pm, b.id, busy)).take(8).toList();
    final names = t.plan!.names;
    final pm = await showDialog<PlanMatch>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Spiel für ${b.name}'),
        children: [
          for (final pm in options)
            SimpleDialogOption(
              key: Key('pick-${pm.id}'),
              onPressed: () => Navigator.pop(ctx, pm),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${names[pm.aId]} – ${names[pm.bId]}'),
                subtitle: Text(pm.label),
              ),
            ),
        ],
      ),
    );
    if (pm == null || !mounted) return;
    await showStartMatchDialog(context, t, pm, preferredBoardId: b.id, openScoring: false);
  }
}

class _StatsRow extends StatelessWidget {
  final List<(String, int, IconData, Color)> items;
  const _StatsRow({required this.items});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 700 ? items.length : 3;
      final w = (c.maxWidth - (cols - 1) * 8) / cols;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final it in items)
          SizedBox(
            width: w,
            child: GlassCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(it.$3, size: 14, color: it.$4),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(it.$1.toUpperCase(),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: AppColors.textDim)),
                    ),
                  ]),
                  const SizedBox(height: 2),
                  Text('${it.$2}',
                      style: bigNumber.copyWith(fontSize: 30, fontFamily: AppColors.headingFont, color: AppColors.text)),
                ]),
              ),
            ),
          ),
      ]);
    });
  }
}

class _EmptyNote extends StatelessWidget {
  final IconData icon;
  final String text;
  const _EmptyNote({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassCard(
          child: ListTile(
            leading: Icon(icon),
            title: Text(text, style: TextStyle(color: AppColors.textDim)),
          ),
        ),
      );
}

/// Kleine Statusmarke (z. B. „LÄUFT“, „FREI“).
class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final Color? textColor;
  const _Pill(this.text, this.color, {this.textColor});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontFamily: 'Oswald',
                fontSize: 12,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: textColor ?? Colors.white)),
      );
}

class _ConfirmCard extends StatelessWidget {
  final MatchRecord match;
  final String? label;
  final String? board;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onView;
  final VoidCallback onEdit;
  const _ConfirmCard({
    super.key,
    required this.match,
    required this.label,
    required this.board,
    required this.busy,
    required this.onConfirm,
    required this.onView,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final m = match;
    final (a, b) = m.legsScore;
    final w = m.winnerIndex;
    final submitted = m.status == MatchStatus.awaitingConfirmation;
    Widget name(int i) => Text(
          m.players[i].name,
          overflow: TextOverflow.ellipsis,
          textAlign: i == 0 ? TextAlign.right : TextAlign.left,
          style: TextStyle(
            fontSize: 17,
            fontWeight: w == i ? FontWeight.w800 : FontWeight.w500,
            color: w == i ? AppColors.text : AppColors.textDim,
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        child: Container(
          decoration: AppColors.isClub
              ? const BoxDecoration(border: Border(left: BorderSide(color: AppColors.gelb, width: 5)))
              : null,
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(
                  [if (label != null) label!, if (board != null) board!].join(' · '),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textDim, fontSize: 12.5),
                ),
              ),
              _Pill(submitted ? 'eingereicht' : 'beendet',
                  AppColors.isClub ? AppColors.gelb : AppColors.warning, textColor: AppColors.navy),
            ]),
            const SizedBox(height: 8),
            if (m.players.length == 2)
              Row(children: [
                Expanded(child: name(0)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('$a : $b',
                      style: bigNumber.copyWith(fontSize: 26, fontFamily: AppColors.headingFont, color: AppColors.text)),
                ),
                Expanded(child: name(1)),
              ])
            else
              Text(matchSummaryLine(m)),
            const SizedBox(height: 10),
            Row(children: [
              IconButton(tooltip: 'Ansehen', onPressed: onView, icon: const Icon(Icons.visibility_outlined)),
              IconButton(tooltip: 'Eingabe öffnen / korrigieren', onPressed: onEdit, icon: const Icon(Icons.edit_note)),
              const Spacer(),
              FilledButton.icon(
                key: Key('confirm-${m.id}'),
                style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                onPressed: busy ? null : onConfirm,
                icon: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: const Text('Bestätigen'),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  final BoardInfo board;
  final MatchRecord? match;
  final String? label;
  final String? group;
  final bool busy;
  final ValueChanged<MatchRecord> onView;
  final ValueChanged<MatchRecord> onEdit;
  final ValueChanged<MatchRecord> onConfirm;
  final VoidCallback? onStart;
  const _BoardCard({
    super.key,
    required this.board,
    required this.match,
    required this.label,
    required this.group,
    required this.busy,
    required this.onView,
    required this.onEdit,
    required this.onConfirm,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final m = match;
    final finished = m?.isFinished ?? false;
    final (pillText, pillColor, pillTextColor) = m == null
        ? ('frei', const Color(0xFF2E9E5B), Colors.white)
        : finished
            ? ('ergebnis', AppColors.isClub ? AppColors.gelb : AppColors.warning, AppColors.navy)
            : m.status == MatchStatus.paused
                ? ('pause', AppColors.textDim, Colors.white)
                : ('läuft', AppColors.danger, Colors.white);
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.adjust, color: AppColors.accent, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(board.name.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: AppColors.headingFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      letterSpacing: 0.8,
                      color: AppColors.text)),
            ),
            if (group != null && m == null) ...[
              Text(group!, style: TextStyle(color: AppColors.textDim, fontSize: 12)),
              const SizedBox(width: 8),
            ],
            _Pill(pillText, pillColor, textColor: pillTextColor),
          ]),
          const SizedBox(height: 10),
          if (m == null) ...[
            Text('Kein Spiel am Board.', style: TextStyle(color: AppColors.textDim)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: Key('startOn-${board.id}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow),
              label: Text(onStart == null ? 'Kein Spiel bereit' : 'Spiel starten'),
            ),
          ] else ...[
            if (label != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(label!, style: TextStyle(color: AppColors.textDim, fontSize: 12.5)),
              ),
            for (var i = 0; i < m.players.length; i++) _PlayerLine(match: m, index: i),
            const SizedBox(height: 8),
            Row(children: [
              IconButton(tooltip: 'Live ansehen', onPressed: () => onView(m), icon: const Icon(Icons.visibility_outlined)),
              IconButton(tooltip: 'Eingabe', onPressed: () => onEdit(m), icon: const Icon(Icons.edit_note)),
              const Spacer(),
              if (finished)
                FilledButton.icon(
                  key: Key('boardConfirm-${m.id}'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                  onPressed: busy ? null : () => onConfirm(m),
                  icon: const Icon(Icons.check),
                  label: const Text('Bestätigen'),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Eine Spielerzeile mit Restpunkten und Legs (X01) bzw. Legs/Status.
class _PlayerLine extends StatelessWidget {
  final MatchRecord match;
  final int index;
  const _PlayerLine({required this.match, required this.index});

  @override
  Widget build(BuildContext context) {
    final m = match;
    final x = m.x01;
    final s = x?.state;
    final atThrow = s != null && !m.isFinished && s.currentPlayer == index;
    final winner = m.winnerIndex == index;
    final legs = s?.totalLegsWon[index] ?? (index == 0 ? m.legsScore.$1 : m.legsScore.$2);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: atThrow
            ? (AppColors.isClub && AppColors.isDark ? AppColors.navy3 : AppColors.accent.withValues(alpha: 0.14))
            : AppColors.surfaceHigh.withValues(alpha: AppColors.isClub ? 0.35 : 0.6),
        borderRadius: BorderRadius.circular(4),
        border: Border(left: BorderSide(color: atThrow ? AppColors.accent : Colors.transparent, width: 4)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(
            m.players[index].name,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: atThrow || winner ? FontWeight.w800 : FontWeight.w500, fontSize: 15.5),
          ),
        ),
        if (winner) Icon(Icons.emoji_events, size: 18, color: AppColors.accent),
        const SizedBox(width: 8),
        Text('Legs $legs', style: TextStyle(color: AppColors.textDim, fontSize: 12.5)),
        if (s != null) ...[
          const SizedBox(width: 12),
          SizedBox(
            width: 54,
            child: Text(
              '${s.remaining[index]}',
              textAlign: TextAlign.right,
              style: bigNumber.copyWith(fontSize: 24, fontFamily: AppColors.headingFont, color: AppColors.text),
            ),
          ),
        ],
      ]),
    );
  }
}

class _QueueTile extends StatelessWidget {
  final PlanMatch pm;
  final Map<String, String> names;
  final Set<String> busyPlayers;
  final String? boards;
  final VoidCallback? onStart;
  const _QueueTile({
    super.key,
    required this.pm,
    required this.names,
    required this.busyPlayers,
    required this.boards,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final waiting = pm.playerIds.where(busyPlayers.contains).map((id) => names[id] ?? id).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GlassCard(
        child: ListTile(
          dense: true,
          title: Text('${names[pm.aId] ?? pm.aId} – ${names[pm.bId] ?? pm.bId}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          subtitle: Text([
            pm.label,
            if (boards != null) boards!,
            if (waiting.isNotEmpty) '${waiting.join(', ')} spielt gerade',
          ].join(' · ')),
          trailing: onStart == null
              ? null
              : IconButton(
                  tooltip: 'Starten',
                  icon: Icon(Icons.play_circle_fill,
                      color: waiting.isEmpty ? AppColors.accent : AppColors.textDim.withValues(alpha: 0.4), size: 30),
                  onPressed: waiting.isEmpty ? onStart : null,
                ),
        ),
      ),
    );
  }
}
