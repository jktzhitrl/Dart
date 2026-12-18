import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/auth/permissions.dart';
import '../../core/models/ids.dart';
import '../../core/models/rules.dart';
import '../../core/tournament/board_scheduler.dart' show BoardScheduler;
import '../../core/tournament/participant.dart';
import '../../core/tournament/round_robin.dart' show Fixture;
import '../../core/tournament/tournament_plan.dart';
import '../../data/auth_service.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../data/services.dart';
import '../theme.dart';
import '../../core/tournament/bracket_preview.dart';
import '../widgets/bracket_view.dart';
import '../widgets/standings_table.dart';
import '../widgets/tournament_export_button.dart';
import '../widgets/board_tablet_controls.dart';
import '../../bootstrap.dart';
import 'live_screen.dart';
import 'result_correction.dart';
import 'new_match_screen.dart';
import 'scoring_screen.dart';
import '../widgets/glass.dart';
import 'director_screen.dart';
import '../widgets/test_tools.dart';

const String _baseUrl = String.fromEnvironment('APP_BASE_URL');

/// Öffentliche Links öffnen die Ansicht; private Links geben eingeladenen
/// Konten Lesezugriff, unabhängig von der Anmeldung als Turnierteilnehmer.
Uri _appUri() {
  var base = _baseUrl;
  if (base.isEmpty && kIsWeb) base = Uri.base.origin + Uri.base.path;
  if (base.isEmpty) base = 'https://example.web.app/';
  return Uri.parse(base);
}

String inviteLink(TournamentRecord t) {
  final uri = _appUri();
  return uri.replace(queryParameters: {
    ...uri.queryParameters,
    'tournament': t.id,
    if (!t.isPublic) 'invite': t.inviteCode,
  }).toString();
}

String statusLabel(TournamentStatus s) => switch (s) {
      TournamentStatus.registration => 'Anmeldung',
      TournamentStatus.drawn => 'Ausgelost (Entwurf)',
      TournamentStatus.running => 'Läuft',
      TournamentStatus.finished => 'Beendet',
    };

class TournamentListScreen extends StatelessWidget {
  const TournamentListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppRepository>();
    final user = context.watch<AppUser>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: can(user.role, Permission.createTournament)
          ? FloatingActionButton.extended(
              key: const Key('newTournament'),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const TournamentCreateScreen())),
              icon: const Icon(Icons.add),
              label: const Text('Neues Turnier'),
            )
          : null,
      body: StreamBuilder<List<TournamentRecord>>(
        stream: repo.watchTournaments(),
        builder: (context, snap) {
          if (snap.hasError) return const _Hint('Die Turnierliste konnte nicht geladen werden.');
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!
              .where((t) => repo.isRemote || t.isPublic || t.createdBy == user.uid || user.role != Role.spectator)
              .toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: Text('Turniere', style: Theme.of(context).textTheme.headlineSmall)),
              if (user.role == Role.admin)
                PopupMenuButton<String>(
                  key: const Key('adminMenu'),
                  tooltip: 'Papierkorb und Testturnier',
                  icon: const Icon(Icons.more_vert),
                  onSelected: (v) async {
                    final nav = Navigator.of(context);
                    if (v == 'trash') {
                      nav.push(MaterialPageRoute<void>(builder: (_) => const _TournamentTrashScreen()));
                    } else {
                      final t = await showCreateTestTournament(context);
                      if (t != null) {
                        nav.push(MaterialPageRoute(builder: (_) => TournamentDetailScreen(id: t.id)));
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        key: Key('testTournament'),
                        value: 'test',
                        child: ListTile(leading: Icon(Icons.science_outlined), title: Text('Testturnier anlegen'))),
                    PopupMenuItem(
                        key: Key('trashMenu'),
                        value: 'trash',
                        child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Turnier-Papierkorb'))),
                  ],
                ),
              OutlinedButton.icon(
                key: const Key('joinByCode'),
                onPressed: () => showJoinDialog(context),
                icon: const Icon(Icons.qr_code),
                label: const Text('Einladungscode'),
              ),
            ]),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const GlassCard(
                  child: ListTile(
                      leading: Icon(Icons.emoji_events_outlined),
                      title: Text('Noch keine Turniere'),
                      subtitle: Text('Lege ein Turnier an oder tritt per Einladungscode bei.'))),
            for (final t in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  child: ListTile(
                    leading: Icon(Icons.emoji_events, color: AppColors.accent),
                    title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${t.format.label} · ${t.gameType.label} · ${statusLabel(t.status)} · ${t.plan?.participants.length ?? t.registrations.length} Teilnehmer'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => TournamentDetailScreen(id: t.id))),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class _TournamentTrashScreen extends StatefulWidget {
  const _TournamentTrashScreen();

  @override
  State<_TournamentTrashScreen> createState() => _TournamentTrashScreenState();
}

class _TournamentTrashScreenState extends State<_TournamentTrashScreen> {
  late final _trash = context.read<AppRepository>().watchTrash();
  final _busy = <String>{};

  Future<void> _restore(TournamentRecord tournament) async {
    if (!_busy.add(tournament.id)) return;
    setState(() {});
    final service = context.read<TournamentService>();
    final user = context.read<AppUser>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await service.restoreTournament(user, tournament);
      if (mounted) messenger.showSnackBar(SnackBar(content: Text('„${tournament.name}“ wiederhergestellt.')));
    } catch (error) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _busy.remove(tournament.id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Turnier-Papierkorb')),
    body: StreamBuilder<List<TournamentRecord>>(
      stream: _trash,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const _Hint('Der Papierkorb konnte nicht geladen werden.');
        final tournaments = snapshot.data;
        if (tournaments == null) return const Center(child: CircularProgressIndicator());
        if (tournaments.isEmpty) return const _Hint('Der Papierkorb ist leer.');
        final dates = MaterialLocalizations.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final tournament in tournaments)
              GlassCard(child: ListTile(
                title: Text(tournament.name),
                subtitle: Text('Im Papierkorb seit ${dates.formatShortDate(tournament.trash!.movedAt.toLocal())}'),
                trailing: TextButton.icon(
                  key: Key('restore-${tournament.id}'),
                  icon: const Icon(Icons.restore),
                  label: const Text('Wiederherstellen'),
                  onPressed: _busy.contains(tournament.id) ? null : () => _restore(tournament),
                ),
              )),
          ],
        );
      },
    ),
  );
}

Future<void> openTournamentLink(BuildContext context, {String? id, String? code}) async {
  final repo = context.read<AppRepository>();
  final user = context.read<AppUser>();
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  try {
    if (code != null) id = await repo.resolveInvite(user, code, tournamentId: id);
    if (!context.mounted) return;
    if (id == null || id.isEmpty || id.contains('/')) {
      throw StateError('Kein Turnier zu dieser Einladung gefunden.');
    }
    nav.push(MaterialPageRoute(builder: (_) => TournamentDetailScreen(id: id!)));
  } catch (e) {
    if (context.mounted) messenger.showSnackBar(SnackBar(content: Text('$e')));
  }
}

Future<void> showJoinDialog(BuildContext context, {String? code}) async {
  final entered = await showDialog<String>(
    context: context,
    builder: (_) => _InviteCodeDialog(code: code),
  );
  if (context.mounted && entered != null) {
    await openTournamentLink(context, code: entered);
  }
}

class _InviteCodeDialog extends StatefulWidget {
  final String? code;
  const _InviteCodeDialog({this.code});

  @override
  State<_InviteCodeDialog> createState() => _InviteCodeDialogState();
}

class _InviteCodeDialogState extends State<_InviteCodeDialog> {
  late final _controller = TextEditingController(text: widget.code);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Turnier per Einladung öffnen'),
    content: TextField(
      key: const Key('inviteCode'),
      controller: _controller,
      autofocus: true,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(labelText: 'Einladungscode'),
      onSubmitted: (code) => Navigator.pop(context, code),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
      FilledButton(
        key: const Key('joinConfirm'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Öffnen'),
      ),
    ],
  );
}

class TournamentCreateScreen extends StatefulWidget {
  const TournamentCreateScreen({super.key});
  @override
  State<TournamentCreateScreen> createState() => _TournamentCreateScreenState();
}

class _TournamentCreateScreenState extends State<TournamentCreateScreen> {
  final _name = TextEditingController();
  TournamentFormat _format = TournamentFormat.singleElimination;
  GameType _game = GameType.x501;
  X01Rules _rules = const X01Rules();
  MatchFormat? _groupFormat;
  bool _public = true;
  bool _openSignup = true;
  bool _autoBoards = true;
  int _boards = 2;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bitte einen Namen eingeben.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final t = await context.read<TournamentService>().create(
            context.read<AppUser>(),
            name: _name.text,
            format: _format,
            gameType: _game,
            rules: _rules,
            groupFormat: _format.hasGroupStage ? _groupFormat : null,
            isPublic: _public,
            openSignup: _openSignup,
            autoBoards: _autoBoards,
            boardCount: _boards,
          );
      if (!mounted) return;
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => TournamentDetailScreen(id: t.id)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Neues Turnier')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(key: const Key('tournamentName'), controller: _name, decoration: const InputDecoration(labelText: 'Turniername')),
        const SizedBox(height: 12),
        DropdownButtonFormField<TournamentFormat>(
          isExpanded: true,
          key: const Key('format'),
          value: _format,
          decoration: const InputDecoration(labelText: 'Turnierform'),
          items: [
            for (final f in TournamentFormat.values.where((f) => f != TournamentFormat.friendly))
              DropdownMenuItem(value: f, child: Text(f.label)),
          ],
          onChanged: (f) => setState(() {
            _format = f ?? _format;
            // Liga-Modus: Standard sind genau 3 Legs pro Spiel (Sieger nach Legs).
            if (_format == TournamentFormat.leagueKnockout && _groupFormat == null) {
              _groupFormat = MatchFormat.fixedLegs(3);
            }
          }),
        ),
        const SizedBox(height: 16),
        RulesEditor(
          allowTraining: false,
          gameType: _game,
          rules: _rules,
          legsLabel: _format.hasGroupStage ? 'Legs K.-o.-Phase' : null,
          onGameType: (g) => setState(() => _game = g),
          onRules: (r) => setState(() => _rules = r),
        ),
        if (_format.hasGroupStage) ...[
          const SizedBox(height: 12),
          GroupLegsPicker(value: _groupFormat, onChanged: (f) => setState(() => _groupFormat = f)),
        ],
        if (_format == TournamentFormat.leagueKnockout)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                'Ablauf: Jeder spielt gegen jeden (Wertung nach Punkten, dann Leg-Differenz). '
                'Danach kommen alle weiter: Der K.-o.-Baum wird nach der Tabelle gesetzt – '
                'der Erste spielt gegen den Letzten, der Zweite gegen den Vorletzten usw.',
                key: const Key('leagueInfo'),
                style: TextStyle(color: AppColors.textDim)),
          ),
        const SizedBox(height: 12),
        Row(children: [
          const Expanded(child: Text('Anzahl Dartboards')),
          IconButton(onPressed: _boards > 1 ? () => setState(() => _boards--) : null, icon: const Icon(Icons.remove)),
          Text('$_boards', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          IconButton(onPressed: _boards < 16 ? () => setState(() => _boards++) : null, icon: const Icon(Icons.add)),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Öffentlich (für Zuschauer sichtbar)'),
          value: _public,
          onChanged: (v) => setState(() => _public = v),
        ),
        SwitchListTile(
          key: const Key('autoBoardsCreate'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Boards automatisch belegen'),
          subtitle: const Text('Nach jedem Ergebnis startet am Board das nächste Spiel'),
          value: _autoBoards,
          onChanged: (v) => setState(() => _autoBoards = v),
        ),
        if (_public)
          SwitchListTile(
            key: const Key('openSignupCreate'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Eintragen ohne Konto erlauben'),
            subtitle: const Text('Spieler tragen sich über den Turnierlink nur mit Namen ein'),
            value: _openSignup,
            onChanged: (v) => setState(() => _openSignup = v),
          ),
        const SizedBox(height: 12),
        FilledButton(key: const Key('createTournament'), onPressed: _busy ? null : _create, child: const Text('Turnier anlegen')),
      ]),
    );
  }
}

/// Detailansicht eines Turniers.
class TournamentDetailScreen extends StatefulWidget {
  final String id;
  final VoidCallback? onSignIn;
  const TournamentDetailScreen({super.key, required this.id, this.onSignIn});
  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen> {
  Role _role = Role.spectator;
  late final Stream<TournamentRecord?> _stream;

  @override
  void initState() {
    super.initState();
    _stream = context.read<AppRepository>().watchTournament(widget.id);
    _loadRole();
  }

  Future<void> _loadRole() async {
    final repo = context.read<AppRepository>();
    final user = context.read<AppUser>();
    if (user.uid.isEmpty) return;
    try {
      final inT = await repo.memberRole(widget.id, user.uid);
      if (mounted) setState(() => _role = effectiveRole(user.role, inT));
    } catch (_) {
      if (mounted) setState(() => _role = user.role);
    }
  }

  bool _movingToTrash = false;

  Future<void> _moveToTrash(TournamentRecord tournament) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Turnier in den Papierkorb verschieben?'),
        content: Text('„${tournament.name}“ verschwindet aus den aktiven Listen. '
            'Spiele und Ergebnisse werden beim Wiederherstellen wieder angezeigt.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            key: const Key('confirmTournamentTrash'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('In den Papierkorb'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _movingToTrash) return;
    setState(() => _movingToTrash = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<TournamentService>().moveToTrash(context.read<AppUser>(), tournament);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('„${tournament.name}“ liegt im Papierkorb.')));
      if (nav.canPop()) nav.pop();
    } catch (error) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _movingToTrash = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TournamentRecord?>(
      stream: _stream,
      builder: (context, snap) {
        final t = snap.data;
        if (snap.hasError || (snap.connectionState != ConnectionState.waiting && t == null)) {
          return Scaffold(
            appBar: AppBar(
              actions: [
                if (widget.onSignIn != null)
                  TextButton(onPressed: widget.onSignIn, child: const Text('Anmelden')),
              ],
            ),
            body: const Center(child: Text('Turnier nicht verfügbar. Prüfe den Einladungslink und deine Anmeldung.')),
          );
        }
        if (t == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (t.trash != null) {
          return Scaffold(appBar: AppBar(), body: const _Hint('Dieses Turnier liegt im Papierkorb.'));
        }
        final showDraw = t.plan != null && (t.published || can(_role, Permission.runDraw));
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Text(t.name),
              actions: [
                if (widget.onSignIn != null)
                  TextButton(onPressed: widget.onSignIn, child: const Text('Anmelden')),
                if (can(_role, Permission.confirmResult) && t.plan != null)
                  IconButton(
                    key: const Key('directorButton'),
                    tooltip: 'Turnierleitung',
                    icon: const Icon(Icons.space_dashboard_outlined),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute<void>(builder: (_) => DirectorScreen(tournamentId: t.id))),
                  ),
                if (context.watch<AppUser>().role == Role.admin)
                  IconButton(
                    tooltip: 'Turnier in den Papierkorb',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _movingToTrash ? null : () => _moveToTrash(t),
                  ),
                if (t.status == TournamentStatus.finished && t.plan?.isComplete == true)
                  TournamentExportButton(tournament: t),
                if (t.isPublic || can(_role, Permission.runDraw)) IconButton(
                  key: const Key('inviteButton'),
                  tooltip: 'Einladung / QR-Code',
                  icon: const Icon(Icons.qr_code_2),
                  onPressed: () => showInvite(context, t),
                ),
              ],
              bottom: const TabBar(isScrollable: true, tabs: [
                Tab(text: 'Übersicht'),
                Tab(text: 'Spielplan'),
                Tab(text: 'Tabelle'),
                Tab(text: 'Spiele'),
              ]),
            ),
            body: TabBarView(children: [
              _Overview(t: t, role: _role, onChanged: _loadRole, onSignIn: widget.onSignIn),
              showDraw ? _Schedule(t: t, role: _role) : const _Hint('Die Auslosung wurde noch nicht veröffentlicht.'),
              showDraw ? _Tables(t: t) : const _Hint('Noch keine Tabelle.'),
              _MatchesTab(t: t, role: _role),
            ]),
          ),
        );
      },
    );
  }
}

Future<void> showInvite(BuildContext context, TournamentRecord t) async {
  if (!t.isPublic) {
    try {
      await context.read<AppRepository>().indexInvite(t);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Der Einladungscode konnte nicht bereitgestellt werden.')),
      );
      return;
    }
  }
  if (!context.mounted) return;
  final link = inviteLink(t);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Turnierlink teilen'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        // Feste Größe: QrImageView nutzt einen LayoutBuilder, der in AlertDialogs
        // keine intrinsischen Maße liefern kann.
        Container(
          width: 244,
          height: 244,
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: QrImageView(data: link, size: 220),
        ),
        const SizedBox(height: 12),
        SelectableText('Code: ${t.inviteCode}',
            key: const Key('inviteCodeText'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 4)),
        const SizedBox(height: 4),
        SelectableText(link, style: TextStyle(color: AppColors.textDim, fontSize: 12)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Schließen')),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Turnierlink kopiert.')));
          },
          label: const Text('Link kopieren'),
        ),
      ],
    ),
  );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(padding: const EdgeInsets.all(24), child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textDim))));
}

// ------------------------------------------------------------------ Übersicht

class _Overview extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  final VoidCallback onChanged;
  final VoidCallback? onSignIn;
  const _Overview({required this.t, required this.role, required this.onChanged, this.onSignIn});

  Future<void> _run(BuildContext context, Future<void> Function() f) async {
    try {
      await f();
    } on VersionConflict {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Das Turnier wurde gleichzeitig geändert – bitte erneut versuchen.')));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.read<TournamentService>();
    final repo = context.read<AppRepository>();
    final user = context.watch<AppUser>();
    final names = t.plan?.names ?? {for (final p in t.registrations) p.id: p.name};
    final staff = can(role, Permission.runDraw);
    final registered = t.registrations.any((p) => p.id == user.playerId);

    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.format.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('${t.gameType.label}${t.gameType.isX01 ? ' · ${t.rules.label.split('·').last.trim()} · ${t.rules.format.label}' : ''}'),
            if (t.groupFormat != null && t.gameType.isX01)
              Text('Gruppenphase: ${t.groupFormat!.label} · K.-o.-Phase: ${t.rules.format.label}',
                  key: const Key('formatSummary'), style: TextStyle(color: AppColors.textDim)),
            const SizedBox(height: 4),
            Text('Status: ${statusLabel(t.status)} · ${t.boards.length} Boards',
                style: TextStyle(color: AppColors.textDim)),
            if (t.plan?.championId != null) ...[
              const SizedBox(height: 8),
              Text('🏆 Sieger: ${names[t.plan!.championId]}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 12),
      if (t.published && can(role, Permission.confirmResult)) ...[
        FilledButton.icon(
          key: const Key('openDirector'),
          onPressed: () => Navigator.push(
              context, MaterialPageRoute<void>(builder: (_) => DirectorScreen(tournamentId: t.id))),
          icon: const Icon(Icons.space_dashboard_outlined),
          label: const Text('Turnierleitung öffnen'),
        ),
        const SizedBox(height: 12),
      ],
      KnockoutDistanceControl(t: t, role: role),
      SimulatorCard(t: t, role: role),
      if (t.status == TournamentStatus.registration && onSignIn != null)
        t.guestSignupOpen
            ? TextButton.icon(
                onPressed: onSignIn,
                icon: const Icon(Icons.login),
                label: const Text('Mit Konto anmelden'),
              )
            : FilledButton.icon(
                onPressed: onSignIn,
                icon: const Icon(Icons.how_to_reg),
                label: const Text('Zum Teilnehmen anmelden'),
              ),
      if (t.status == TournamentStatus.registration && can(role, Permission.joinTournament) && user.playerId != null && !registered)
        FilledButton.icon(
          key: const Key('registerSelf'),
          icon: const Icon(Icons.how_to_reg),
          label: const Text('Teilnehmen'),
          onPressed: () => _run(context, () async {
            final players = await repo.watchPlayers().first;
            final me = players.firstWhere((p) => p.id == user.playerId);
            await svc.join(user, t, me);
          }),
        ),
      if (registered && t.status == TournamentStatus.registration)
        ListTile(leading: Icon(Icons.check_circle, color: AppColors.accent), title: Text('Du bist angemeldet.')),
      if (user.role == Role.spectator && t.status == TournamentStatus.registration)
        _GuestSignup(t: t),
      if (staff && t.isPublic && t.status == TournamentStatus.registration)
        SwitchListTile(
          key: const Key('openSignupToggle'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.person_add_alt),
          title: const Text('Eintragen ohne Konto erlauben'),
          subtitle: const Text('Spieler tragen sich über den Turnierlink nur mit Namen ein'),
          value: t.openSignup,
          onChanged: (v) => _run(context, () => svc.setOpenSignup(user, t, v)),
        ),
      const SizedBox(height: 8),
      if (t.plan != null && t.plan!.hasMultipleGroups && (t.published || staff)) ...[
        _GroupBoards(t: t, me: user.playerId),
        const SizedBox(height: 12),
      ],
      _Participants(t: t, role: role),
      const SizedBox(height: 16),
      if (staff) _DrawControls(t: t, role: role, run: (f) => _run(context, f)),
      if (can(role, Permission.manageRoles) || role == Role.director) ...[
        const SizedBox(height: 16),
        _Members(t: t, role: role),
      ],
    ]);
  }
}

/// Eintragen ohne Konto: Name eingeben, fertig. Ohne Sitzung wird vorher eine
/// anonyme Sitzung gestartet; jede Sitzung kann sich genau einmal eintragen.
class _GuestSignup extends StatefulWidget {
  final TournamentRecord t;
  const _GuestSignup({required this.t});

  @override
  State<_GuestSignup> createState() => _GuestSignupState();
}

class _GuestSignupState extends State<_GuestSignup> {
  bool _busy = false;

  Future<void> _signup() async {
    final name = await _askName();
    if (name == null || !mounted) return;
    final auth = context.read<AuthService>();
    final svc = context.read<TournamentService>();
    final messenger = ScaffoldMessenger.of(context);
    var user = context.read<AppUser>();
    setState(() => _busy = true);
    try {
      if (user.uid.isEmpty) user = await auth.signInAsSpectator();
      await svc.joinAsGuest(user, widget.t, name);
      messenger.showSnackBar(SnackBar(content: Text('Du bist eingetragen als „${name.trim()}“.')));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_message(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object e) => switch (e) {
        ArgumentError(:final message) => '$message',
        StateError(:final message) => message,
        VersionConflict() => 'Gerade hat sich jemand anderes eingetragen – bitte nochmal versuchen.',
        _ => 'Eintragen fehlgeschlagen. Bitte später erneut versuchen.',
      };

  Future<String?> _askName() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ohne Konto eintragen'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            key: const Key('guestName'),
            controller: c,
            autofocus: true,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Dein Name', hintText: 'So erscheinst du im Turnier'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          Text('Ohne Konto werden keine Statistiken gespeichert. Pro Gerät kann sich eine Person eintragen.',
              style: TextStyle(color: AppColors.textDim, fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(key: const Key('guestConfirm'), onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Eintragen')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppUser>();
    final t = widget.t;
    final mine = user.uid.isEmpty
        ? null
        : t.registrations.where((p) => p.id == TournamentRecord.guestIdFor(user.uid)).firstOrNull;
    if (mine != null) {
      return ListTile(
        key: const Key('guestRegistered'),
        leading: Icon(Icons.check_circle, color: AppColors.accent),
        title: Text('Du bist eingetragen als „${mine.name}“.'),
        subtitle: const Text('Die Auslosung erscheint hier, sobald sie veröffentlicht ist.'),
      );
    }
    if (!t.guestSignupOpen) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FilledButton.icon(
        key: const Key('guestSignup'),
        onPressed: _busy ? null : _signup,
        icon: const Icon(Icons.how_to_reg),
        label: const Text('Ohne Konto eintragen'),
      ),
    );
  }
}

/// Gruppen mit ihren Spielern und dem Board, an dem die Gruppe spielt.
class _GroupBoards extends StatelessWidget {
  final TournamentRecord t;
  final String? me;
  const _GroupBoards({required this.t, this.me});

  @override
  Widget build(BuildContext context) {
    final plan = t.plan!;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final cards = [
      for (var gi = 0; gi < plan.groups.length; gi++)
        _groupCard(context, gi, plan.groups[gi].name, plan.groups[gi].playerIds, plan.names),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('Gruppen (${plan.groups.length})', style: Theme.of(context).textTheme.titleMedium),
      ),
      if (wide)
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final c in cards) SizedBox(width: (MediaQuery.sizeOf(context).width - 56) / 2, child: c),
        ])
      else
        for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
    ]);
  }

  Widget _groupCard(BuildContext context, int gi, String name, List<String> ids, Map<String, String> names) {
    final boards = t.boardsForGroup(gi);
    final boardText = boards.isEmpty ? 'Kein Board' : boards.map((b) => b.name).join(', ');
    return GlassCard(
      key: Key('groupCard$gi'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('Gruppe $name',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.accentDim,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.adjust, size: 16, color: AppColors.accent),
                const SizedBox(width: 6),
                Text(boardText, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
          const SizedBox(height: 6),
          for (final id in ids)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(Icons.person, size: 18, color: id == me ? AppColors.accent : AppColors.textDim),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(names[id] ?? id,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: id == me ? FontWeight.w800 : FontWeight.w500,
                          color: id == me ? AppColors.accent : null)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Participants extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  const _Participants({required this.t, required this.role});

  @override
  Widget build(BuildContext context) {
    final svc = context.read<TournamentService>();
    final user = context.read<AppUser>();
    final manage = can(role, Permission.manageParticipants) && t.status == TournamentStatus.registration;
    final list = t.status == TournamentStatus.registration ? t.registrations : (t.plan?.participants ?? t.registrations);
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Teilnehmer (${list.length})', style: Theme.of(context).textTheme.titleMedium)),
            if (manage)
              TextButton.icon(
                key: const Key('addParticipant'),
                icon: const Icon(Icons.person_add),
                label: const Text('Hinzufügen'),
                onPressed: () => _add(context, svc, user),
              ),
          ]),
          if (list.isEmpty) Padding(padding: EdgeInsets.all(8), child: Text('Noch keine Teilnehmer.', style: TextStyle(color: AppColors.textDim))),
          for (final p in list)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.accentDim,
                  child: Text(p.seed?.toString() ?? '–', style: const TextStyle(fontSize: 12))),
              title: Text(p.name),
              subtitle: t.guestIds.contains(p.id)
                  ? Text('Gast (ohne Konto)', style: TextStyle(color: AppColors.textDim, fontSize: 12))
                  : null,
              trailing: manage
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: 'Setzplatz',
                        icon: const Icon(Icons.format_list_numbered),
                        onPressed: () async {
                          final v = await _askSeed(context, p);
                          if (v == null) return;
                          await svc.setSeed(user, t, p.id, v == 0 ? null : v);
                        },
                      ),
                      IconButton(
                        tooltip: 'Entfernen',
                        icon: const Icon(Icons.close),
                        onPressed: () => svc.removeParticipant(user, t, p.id),
                      ),
                    ])
                  : null,
            ),
        ]),
      ),
    );
  }

  Future<void> _add(BuildContext context, TournamentService svc, AppUser user) async {
    final repo = context.read<AppRepository>();
    final players = await repo.watchPlayers().first;
    if (!context.mounted) return;
    final ctrl = TextEditingController();
    final result = await showDialog<Participant>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Teilnehmer hinzufügen'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(key: const Key('participantName'), controller: ctrl, decoration: const InputDecoration(labelText: 'Neuer Spieler (Name)')),
            const SizedBox(height: 12),
            if (players.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView(shrinkWrap: true, children: [
                  for (final p in players.where((p) => !t.registrations.any((r) => r.id == p.id)))
                    ListTile(
                        dense: true,
                        title: Text(p.name),
                        onTap: () => Navigator.pop(ctx, Participant(id: p.id, name: p.name))),
                ]),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(
            key: const Key('participantAdd'),
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              final p = await repo.savePlayer(PlayerProfile(id: newId('pl'), name: name));
              if (ctx.mounted) Navigator.pop(ctx, Participant(id: p.id, name: p.name));
            },
            child: const Text('Anlegen'),
          ),
        ],
      ),
    );
    if (result != null) {
      try {
        await svc.addParticipant(user, t, result);
      } catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<int?> _askSeed(BuildContext context, Participant p) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Setzplatz für ${p.name}'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 0), child: const Text('Ungesetzt')),
          for (var i = 1; i <= t.registrations.length; i++)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, i), child: Text('Setzplatz $i')),
        ],
      ),
    );
  }
}

class _DrawControls extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  final Future<void> Function(Future<void> Function()) run;
  const _DrawControls({required this.t, required this.role, required this.run});

  @override
  Widget build(BuildContext context) {
    final svc = context.read<TournamentService>();
    final user = context.read<AppUser>();
    final plan = t.plan;
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Auslosung', style: Theme.of(context).textTheme.titleMedium)),
            if (!t.published && t.gameType.isX01)
              TextButton.icon(
                key: const Key('editFormats'),
                icon: const Icon(Icons.tune),
                label: const Text('Legs ändern'),
                onPressed: () => _editFormats(context, svc, user),
              ),
          ]),
          const SizedBox(height: 8),
          if (plan == null)
            FilledButton.icon(
              key: const Key('drawButton'),
              icon: const Icon(Icons.shuffle),
              label: const Text('Auslosen'),
              onPressed: t.registrations.length < 2
                  ? null
                  : () async {
                      final opts = await _askOptions(context, t);
                      if (opts == null) return;
                      await run(() => svc.draw(user, t, options: opts));
                    },
            ),
          if (plan != null && !t.published) ...[
            Text('Entwurf – bitte prüfen. Zwei Spieler antippen, um sie zu tauschen.',
                style: TextStyle(color: AppColors.warning)),
            const SizedBox(height: 8),
            _DrawPreview(t: t, plan: plan),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                key: const Key('publishButton'),
                icon: const Icon(Icons.publish),
                label: const Text('Veröffentlichen & starten'),
                onPressed: () => run(() => svc.publish(user, t)),
              ),
              OutlinedButton.icon(
                key: const Key('redrawButton'),
                icon: const Icon(Icons.refresh),
                label: const Text('Neu auslosen'),
                onPressed: () => run(() => svc.redraw(user, t)),
              ),
            ]),
          ],
          if (plan != null && t.published) const Text('Die Auslosung ist veröffentlicht.'),
        ]),
      ),
    );
  }

  /// Dialog: Legs (Best of) für das Turnier bzw. die K.-o.-Phase und – bei
  /// Gruppen + K.-o. – getrennt für die Gruppenphase.
  Future<void> _editFormats(BuildContext context, TournamentService svc, AppUser user) async {
    var main = t.rules.format;
    var group = t.groupFormat;
    final groups = t.format.hasGroupStage;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Legs (Best of)'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (groups) ...[
                GroupLegsPicker(value: group, onChanged: (f) => set(() => group = f)),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<int>(
                key: const Key('mainLegs'),
                isExpanded: true,
                value: [1, 3, 5, 7, 9, 11].contains(main.bestOfLegsCount) ? main.bestOfLegsCount : null,
                decoration: InputDecoration(
                    labelText: groups ? 'Legs in der K.-o.-Phase (Best of)' : 'Legs (Best of)'),
                items: [
                  for (final n in [1, 3, 5, 7, 9, 11]) DropdownMenuItem(value: n, child: Text(bestOfLabel(n))),
                ],
                onChanged: (v) => set(() => main = MatchFormat(
                    legsToWinSet: (v ?? 3) ~/ 2 + 1, setsToWin: main.setsToWin)),
              ),
              const SizedBox(height: 8),
              const Text('Änderungen sind nur bis zur Veröffentlichung der Auslosung möglich.',
                  style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(
                key: const Key('saveFormats'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Speichern')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await run(() => svc.updateFormats(user, t, format: main, groupFormat: group));
  }

  Future<PlanOptions?> _askOptions(BuildContext context, TournamentRecord t) async {
    var useSeeds = t.registrations.any((p) => p.seed != null);
    var groupSize = 4;
    var groupCount = 0; // 0 = nach Gruppengröße
    var advance = 2;
    var swissRounds = 0;
    final n = t.registrations.length;
    return showDialog<PlanOptions>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Auslosung'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (t.format == TournamentFormat.singleElimination ||
                  t.format == TournamentFormat.doubleElimination ||
                  t.format == TournamentFormat.groupsKnockout)
                SwitchListTile(
                  title: const Text('Gesetzte Spieler berücksichtigen'),
                  value: useSeeds,
                  onChanged: (v) => set(() => useSeeds = v),
                ),
              if (t.format == TournamentFormat.leagueKnockout) ...[
                _OptionRow(
                  label: 'Liga-Gruppen',
                  child: DropdownButton<int>(
                    key: const Key('leagueGroups'),
                    value: groupCount < 2 ? 1 : groupCount,
                    items: [
                      const DropdownMenuItem(value: 1, child: Text('Eine Liga')),
                      for (var i = 2; i <= (n ~/ 2).clamp(2, 8); i++)
                        DropdownMenuItem(value: i, child: Text('$i Gruppen')),
                    ],
                    onChanged: (v) => set(() => groupCount = (v ?? 1) < 2 ? 0 : v!),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                      groupCount < 2
                          ? 'Liga + K.-o.: ${n < 2 ? '' : '${n * (n - 1) ~/ 2} Spiele, '}jeder gegen jeden, danach kommen alle weiter. '
                              'Der K.-o.-Baum wird nach der Tabelle gesetzt (1. gegen Letzten, 2. gegen Vorletzten …).'
                          : 'Liga in $groupCount Gruppen: in jeder Gruppe jeder gegen jeden, danach kommen alle weiter. '
                              'Gesetzt wird gruppenübergreifend nach Platz und Punkten – der Beste spielt gegen den Schwächsten.'
                              '${t.boards.isEmpty ? '' : '\n' + [for (var g = 0; g < groupCount && g < 8; g++) 'Gruppe ${String.fromCharCode(65 + g)} → ${BoardScheduler.boardIndicesForGroup(g, groupCount, t.boards.length).map((i) => t.boards[i].name).join(', ')}'].join('\n')}',
                      key: const Key('leagueDrawInfo'),
                      style: TextStyle(color: AppColors.textDim)),
                ),
              ],
              if (t.format == TournamentFormat.groupsKnockout) ...[
                _OptionRow(
                  label: 'Anzahl Gruppen',
                  child: DropdownButton<int>(
                    key: const Key('groupCount'),
                    value: groupCount,
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('Nach Größe')),
                      for (var i = 2; i <= (n ~/ 2).clamp(2, 8); i++) DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) => set(() => groupCount = v ?? 0),
                  ),
                ),
                if (groupCount == 0) _OptionRow(
                  label: 'Gruppengröße',
                  child: DropdownButton<int>(
                    key: const Key('groupSize'),
                    value: groupSize,
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('Eine Gruppe (alle)')),
                      for (var i = 3; i <= 8; i++) DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) => set(() => groupSize = v ?? 4),
                  ),
                ),
                _OptionRow(
                  label: 'Qualifikanten je Gruppe',
                  child: DropdownButton<int>(
                    key: const Key('advance'),
                    value: advance,
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('Alle')),
                      for (var i = 1; i <= 4; i++) DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) => set(() => advance = v ?? 2),
                  ),
                ),
                Builder(builder: (_) {
                  final gc = groupCount > 0 ? groupCount : (groupSize == 0 ? 1 : ((n + groupSize - 1) ~/ groupSize));
                  final boardInfo = gc > 1 && t.boards.isNotEmpty
                      ? '\n' + [
                          for (var g = 0; g < gc && g < 8; g++)
                            'Gruppe ${String.fromCharCode(65 + g)} → ${BoardScheduler.boardIndicesForGroup(g, gc, t.boards.length).map((i) => t.boards[i].name).join(', ')}'
                        ].join('\n')
                      : '';
                  return Text(
                      '→ $gc Gruppe(n)'
                      '${advance == 0 ? ' · alle kommen weiter: K.-o.-Baum nach Tabelle gesetzt (1. gegen Letzten, 2. gegen Vorletzten …)' : ''}'
                      '$boardInfo',
                      key: const Key('groupBoardInfo'),
                      style: TextStyle(color: AppColors.textDim));
                }),
              ],
              if (t.format == TournamentFormat.swiss)
                _OptionRow(
                  label: 'Runden',
                  child: DropdownButton<int>(
                    value: swissRounds,
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('Automatisch')),
                      for (var i = 1; i <= 10; i++) DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) => set(() => swissRounds = v ?? 0),
                  ),
                ),
              if (t.format == TournamentFormat.singleElimination || t.format == TournamentFormat.doubleElimination)
                Text(
                    n.isOdd || (n & (n - 1)) != 0 ? 'Freilose werden automatisch vergeben.' : 'Keine Freilose nötig.',
                    style: TextStyle(color: AppColors.textDim)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
            FilledButton(
              key: const Key('drawConfirm'),
              onPressed: () => Navigator.pop(
                  ctx,
                  PlanOptions(
                    useSeeds: useSeeds,
                    groupCount: groupCount > 0 ? groupCount : null,
                    groupSize: groupCount > 0 ? null : groupSize,
                    advancePerGroup: advance,
                    swissRounds: swissRounds == 0 ? null : swissRounds,
                  )),
              child: const Text('Auslosen'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vorschau der Auslosung mit manueller Anpassung (Tippen, Tippen = Tauschen).
class _DrawPreview extends StatefulWidget {
  final TournamentRecord t;
  final TournamentPlan plan;
  const _DrawPreview({required this.t, required this.plan});
  @override
  State<_DrawPreview> createState() => _DrawPreviewState();
}

class _DrawPreviewState extends State<_DrawPreview> {
  int? _selPos;
  String? _selId;

  Future<void> _swapPos(int a, int b) async {
    final svc = context.read<TournamentService>();
    try {
      await svc.savePlanEdit(context.read<AppUser>(), widget.t, (p) => p.swapPositions(a, b));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _swapIds(String a, String b) async {
    final svc = context.read<TournamentService>();
    try {
      await svc.savePlanEdit(context.read<AppUser>(), widget.t, (p) => p.swapGroupMembers(a, b));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final names = plan.names;
    if (plan.format == TournamentFormat.singleElimination || plan.format == TournamentFormat.doubleElimination) {
      return Column(children: [
        for (var i = 0; i < plan.positions.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              for (var s = 0; s < 2; s++) ...[
                if (s == 1) const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('vs')),
                Expanded(
                  child: ChoiceChip(
                    key: Key('pos-${i + s}'),
                    label: SizedBox(
                        width: double.infinity,
                        child: Text(plan.positions[i + s] == null ? 'Freilos' : names[plan.positions[i + s]]!,
                            overflow: TextOverflow.ellipsis)),
                    selected: _selPos == i + s,
                    onSelected: plan.positions[i + s] == null && _selPos == null
                        ? null
                        : (_) {
                            if (_selPos == null) {
                              setState(() => _selPos = i + s);
                            } else {
                              final a = _selPos!;
                              setState(() => _selPos = null);
                              if (a != i + s) _swapPos(a, i + s);
                            }
                          },
                  ),
                ),
              ],
            ]),
          ),
      ]);
    }
    if (plan.format == TournamentFormat.groupsKnockout) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final g in plan.groups) ...[
          Text('Gruppe ${g.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Wrap(spacing: 6, children: [
            for (final id in g.playerIds)
              ChoiceChip(
                label: Text(names[id] ?? id),
                selected: _selId == id,
                onSelected: (_) {
                  if (_selId == null) {
                    setState(() => _selId = id);
                  } else {
                    final a = _selId!;
                    setState(() => _selId = null);
                    if (a != id) _swapIds(a, id);
                  }
                },
              ),
          ]),
          const SizedBox(height: 8),
        ],
      ]);
    }
    final rounds = plan.fixtures.map((f) => f.round).toSet().toList()..sort();
    return Text(
        '${plan.fixtures.length} Begegnungen in ${rounds.length} Runden${plan.format == TournamentFormat.swiss ? ' (Runde 1 gepaart, weitere automatisch)' : ''}${plan.format == TournamentFormat.leagueKnockout ? ' – danach K.-o.-Baum mit allen, nach Tabelle gesetzt' : ''}.');
  }
}

class _Members extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  const _Members({required this.t, required this.role});
  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppRepository>();
    return StreamBuilder<List<TournamentMember>>(
      stream: repo.watchMembers(t.id),
      builder: (context, snap) {
        final members = snap.data ?? const [];
        return GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Rollen im Turnier', style: Theme.of(context).textTheme.titleMedium),
              for (final m in members)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(m.name),
                  trailing: DropdownButton<Role>(
                    value: m.role,
                    items: [
                      for (final r in [Role.player, Role.scorer, Role.director])
                        if (canGrantRole(role, r) || r == m.role)
                          DropdownMenuItem(value: r, child: Text(r == Role.player ? 'Spieler' : r == Role.scorer ? 'Schreiber' : 'Turnierleitung')),
                    ],
                    onChanged: (r) {
                      if (r != null && canGrantRole(role, r) && canGrantRole(role, m.role)) {
                        repo.setMember(t.id, TournamentMember(m.uid, m.name, r));
                      }
                    },
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }
}

// ----------------------------------------------------------------- Spielplan

class _Schedule extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  const _Schedule({required this.t, required this.role});

  @override
  Widget build(BuildContext context) {
    final plan = t.plan!;
    final user = context.watch<AppUser>();
    final repo = context.read<AppRepository>();
    return StreamBuilder<List<MatchRecord>>(
      stream: repo.watchMatches(tournamentId: t.id),
      builder: (context, snap) {
        final matches = snap.data ?? const <MatchRecord>[];
        final running = {for (final m in matches.where((m) => m.status != MatchStatus.confirmed)) if (m.planMatchId != null) m.planMatchId!: m};
        final canStart = t.published && can(role, Permission.startMatch);

        Future<void> open(String planMatchId) async {
          final pm = plan.playable.where((p) => p.id == planMatchId).firstOrNull;
          final live = running[planMatchId];
          if (live != null) {
            Navigator.push(context, MaterialPageRoute(builder: (_) =>
              can(role, Permission.enterScores)
                  ? ScoringScreen(matchId: live.id)
                  : LiveMatchScreen(matchId: live.id)));
            return;
          }
          if (pm == null || !canStart) return;
          await showStartMatchDialog(context, t, pm);
        }

        return ListView(padding: const EdgeInsets.all(16), children: [
          if (plan.bracket != null)
            BracketView(
              bracket: plan.bracket!,
              names: plan.names,
              highlightPlayerId: user.playerId,
              runningMatchIds: running.keys.toSet(),
              onTapMatch: (m) => open(m.id),
            ),
          if (plan.bracket == null && BracketPreview.of(plan) != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('Turnierbaum (Vorschau)', style: Theme.of(context).textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'So geht es nach der ${plan.format == TournamentFormat.leagueKnockout ? 'Liga' : 'Gruppenphase'} im K.-o.-Baum weiter. '
                'Die Spieler werden nach den Tabellen eingesetzt.',
                style: TextStyle(color: AppColors.textDim),
              ),
            ),
            BracketView(bracket: BracketPreview.of(plan)!.bracket, names: BracketPreview.of(plan)!.names),
            const Divider(height: 32),
          ],
          if (plan.bracket == null || plan.format.hasGroupStage) ...[
            if (plan.bracket != null) const Divider(height: 32),
            _FixtureList(
              plan: plan,
              running: running,
              onTap: canStart || running.isNotEmpty ? open : null,
              me: user.playerId,
              boardLabel: (g) {
                final b = t.boardsForGroup(g);
                return b.isEmpty ? null : b.map((x) => x.name).join(', ');
              },
            ),
          ],
        ]);
      },
    );
  }
}

/// Dialog zum Starten einer Begegnung (Board und Anwurf wählen). Öffnet danach
/// die Eingabe, außer [openScoring] ist false.
Future<void> showStartMatchDialog(BuildContext context, TournamentRecord t, PlanMatch pm,
    {String? preferredBoardId, bool openScoring = true}) async {
  final svc = context.read<TournamentService>();
  final user = context.read<AppUser>();
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final suggestions = await svc.suggestAssignments(t);
  final allowed = t.allowedBoardIdsFor(pm.id);
  String? boardId = preferredBoardId ?? suggestions.where((a) => a.matchId == pm.id).firstOrNull?.boardId ??
      t.boards.where((b) => b.currentMatchId == null && (allowed == null || allowed.contains(b.id))).firstOrNull?.id ??
      (allowed == null ? null : t.boards.where((b) => b.currentMatchId == null).firstOrNull?.id);
  var starter = 0;
  if (!context.mounted) return;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text(pm.label),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${t.plan!.names[pm.aId]}  –  ${t.plan!.names[pm.bId]}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            isExpanded: true,
            value: boardId,
            decoration: const InputDecoration(labelText: 'Dartboard'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Kein Board')),
              for (final b in t.boards)
                DropdownMenuItem(
                    value: b.id,
                    enabled: b.currentMatchId == null,
                    child: Text('${b.name}${b.currentMatchId != null ? ' (belegt)' : ''}')),
            ],
            onChanged: (v) => set(() => boardId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            isExpanded: true,
            value: starter,
            decoration: const InputDecoration(labelText: 'Anwurf'),
            items: [
              DropdownMenuItem(value: 0, child: Text(t.plan!.names[pm.aId] ?? '')),
              DropdownMenuItem(value: 1, child: Text(t.plan!.names[pm.bId] ?? '')),
            ],
            onChanged: (v) => set(() => starter = v ?? 0),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(key: const Key('startConfirm'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Starten')),
        ],
      ),
    ),
  );
  if (go != true) return;
  try {
    final m = await svc.startMatch(user, t, pm, boardId: boardId, firstStarter: starter);
    if (openScoring) nav.push(MaterialPageRoute(builder: (_) => ScoringScreen(matchId: m.id)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('$e')));
  }
}

class _FixtureList extends StatelessWidget {
  final TournamentPlan plan;
  final Map<String, MatchRecord> running;
  final void Function(String planMatchId)? onTap;
  final String? me;

  /// Board(s) einer Gruppe für die Überschrift, `null` = keins.
  final String? Function(int group)? boardLabel;
  const _FixtureList({required this.plan, required this.running, required this.onTap, required this.me, this.boardLabel});

  @override
  Widget build(BuildContext context) {
    final playableIds = {for (final p in plan.playable) p.id};
    if (plan.hasMultipleGroups) {
      // Jede Gruppe als eigener Block mit ihrem Board.
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var gi = 0; gi < plan.groups.length; gi++) ...[
          Padding(
            padding: EdgeInsets.only(top: gi == 0 ? 0 : 16, bottom: 4),
            child: Row(children: [
              Expanded(
                child: Text('Gruppe ${plan.groups[gi].name}',
                    key: Key('scheduleGroup$gi'), style: Theme.of(context).textTheme.titleLarge),
              ),
              if (boardLabel?.call(gi) case final b?)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.adjust, size: 16, color: AppColors.accent),
                  const SizedBox(width: 4),
                  Text(b, style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
                ]),
            ]),
          ),
          ..._rounds(context, plan.fixtures.where((f) => f.group == gi).toList(), playableIds),
        ],
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _rounds(context, plan.fixtures, playableIds),
    );
  }

  List<Widget> _rounds(BuildContext context, List<Fixture> fixtures, Set<String> playableIds) {
    final rounds = fixtures.map((f) => f.round).toSet().toList()..sort();
    final names = plan.names;
    return [
      for (final r in rounds) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text('Runde $r', style: Theme.of(context).textTheme.titleSmall),
        ),
        for (final f in fixtures.where((f) => f.round == r))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: GlassCard(
              child: ListTile(
                key: Key('fixture-${f.id}'),
                dense: true,
                leading: Icon(
                    f.isPlayed
                        ? Icons.check_circle
                        : running.containsKey(f.id)
                            ? Icons.fiber_manual_record
                            : Icons.schedule,
                    color: f.isPlayed ? AppColors.accent : running.containsKey(f.id) ? AppColors.danger : AppColors.textDim),
                title: Text('${names[f.homeId]}  –  ${names[f.awayId]}',
                    style: TextStyle(fontWeight: (f.homeId == me || f.awayId == me) ? FontWeight.w800 : FontWeight.w500)),
                trailing: f.isPlayed
                    ? Text('${f.homeLegs ?? '-'} : ${f.awayLegs ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))
                    : null,
                onTap: onTap != null && !f.isPlayed && (playableIds.contains(f.id) || running.containsKey(f.id))
                    ? () => onTap!(f.id)
                    : null,
              ),
            ),
          ),
      ],
    ];
  }
}

// ------------------------------------------------------------------- Tabelle

class _Tables extends StatelessWidget {
  final TournamentRecord t;
  const _Tables({required this.t});
  @override
  Widget build(BuildContext context) {
    final plan = t.plan!;
    final me = context.watch<AppUser>().playerId;
    final tables = plan.tables();
    if (tables.isEmpty) {
      return const _Hint('Bei K.-o.-Turnieren gibt es keine Tabelle – siehe Spielplan.');
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (var i = 0; i < tables.length; i++) ...[
        Text(plan.hasMultipleGroups ? 'Gruppe ${plan.groups[i].name}' : (plan.format == TournamentFormat.leagueKnockout ? 'Tabelle (Liga)' : 'Rangliste'),
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        GlassCard(
          child: StandingsTable(
            rows: tables[i],
            names: plan.names,
            highlightPlayerId: me,
            showBuchholz: plan.format == TournamentFormat.swiss,
            qualifyCount: plan.format.hasGroupStage
                ? (plan.options.advancePerGroup <= 0 ? 999 : plan.options.advancePerGroup)
                : null,
          ),
        ),
        const SizedBox(height: 16),
      ],
    ]);
  }
}

// -------------------------------------------------------------------- Spiele

class _MatchesTab extends StatelessWidget {
  final TournamentRecord t;
  final Role role;
  const _MatchesTab({required this.t, required this.role});
  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppRepository>();
    final tablets = context.read<AppServices>().tablets;
    return StreamBuilder<List<MatchRecord>>(
      stream: repo.watchMatches(tournamentId: t.id),
      builder: (context, snap) {
        final list = snap.data ?? const <MatchRecord>[];
        return ListView(padding: const EdgeInsets.all(16), children: [
          SimulatorCard(t: t, role: role),
          if (t.boards.isNotEmpty)
            GlassCard(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Dartboards', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  for (final b in t.boards)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.circle, size: 12, color: b.currentMatchId == null ? AppColors.accent : AppColors.danger),
                      title: Text(b.name),
                      subtitle: Text(b.currentMatchId == null
                          ? 'frei'
                          : list.where((m) => m.id == b.currentMatchId).map((m) => m.players.map((p) => p.name).join(' – ')).firstOrNull ?? 'belegt'),
                    ),
                  AutoBoardsControls(t: t, role: role),
                ]),
              ),
            ),
          if (tablets != null && can(role, Permission.manageBoards))
            BoardTabletControls(tablets: tablets, tournament: t, appUri: _appUri()),
          const SizedBox(height: 12),
          if (list.isEmpty) const _Hint('Noch keine Begegnung gestartet.'),
          for (final m in list)
            MatchTile(
              match: m,
              onCorrect: can(role, Permission.correctResult) &&
                      m.status == MatchStatus.confirmed && m.players.length == 2
                  ? () => showResultCorrection(context, m)
                  : null,
            ),
        ]);
      },
    );
  }
}

/// Kompakte Einstellungszeile für Dialoge (Text links, Auswahl rechts).
class _OptionRow extends StatelessWidget {
  final String label;
  final Widget child;
  const _OptionRow({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          child,
        ]),
      );
}
