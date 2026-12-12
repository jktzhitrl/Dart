import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/models/rules.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../app_settings.dart';
import '../theme.dart';
import '../widgets/scoreboard.dart';
import 'scoring_screen.dart';
import '../widgets/glass.dart';

/// Liste aller laufenden Spiele (Echtzeit).
class LiveScreen extends StatelessWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppRepository>();
    return StreamBuilder<List<MatchRecord>>(
      stream: repo.watchMatches(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final all = snap.data!;
        final live = all.where((m) => m.status != MatchStatus.confirmed).toList();
        final done = all.where((m) => m.status == MatchStatus.confirmed).take(10).toList();
        return ListenableBuilder(
          listenable: AppSettings.instance,
          builder: (context, _) {
            final grid = AppSettings.instance.liveGrid;
            return ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: Text('Live-Spiele', style: Theme.of(context).textTheme.headlineSmall)),
                SegmentedButton<bool>(
                  key: const Key('liveViewToggle'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, icon: Icon(Icons.view_list), tooltip: 'Liste'),
                    ButtonSegment(value: true, icon: Icon(Icons.grid_view), tooltip: 'Raster'),
                  ],
                  selected: {grid},
                  onSelectionChanged: (v) => AppSettings.instance.setLiveGrid(v.first),
                ),
              ]),
              const SizedBox(height: 8),
              if (live.isEmpty)
                const GlassCard(child: ListTile(title: Text('Aktuell läuft kein Spiel.'), leading: Icon(Icons.sports_bar))),
              if (grid)
                Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final m in live) _LiveTile(match: m),
                ])
              else
                for (final m in live) MatchTile(match: m),
              if (done.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Zuletzt beendet', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final m in done) MatchTile(match: m),
              ],
            ]);
          },
        );
      },
    );
  }
}

/// Kachel mit kompaktem Scoreboard für die Raster-Ansicht (mehrere Boards nebeneinander).
class _LiveTile extends StatelessWidget {
  final MatchRecord match;
  const _LiveTile({required this.match});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 420,
      child: GlassCard(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => LiveMatchScreen(matchId: match.id))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ScoreboardView(match: match, layoutOverride: ScoreLayout.compact),
          ),
        ),
      ),
    );
  }
}

String matchSummaryLine(MatchRecord m) {
  if (m.correction case final result?) {
    return '${result.legsA} : ${result.legsB} Legs · korrigiert';
  }
  final x = m.x01;
  if (x != null) {
    final s = x.state;
    final score = [
      for (var i = 0; i < m.players.length; i++)
        x.rules.format.usesSets ? '${s.setsWon[i]}(${s.legsWon[i]})' : '${s.totalLegsWon[i]}'
    ].join(' : ');
    return '${m.gameType.label} · $score';
  }
  return m.gameType.label;
}

class MatchTile extends StatelessWidget {
  final MatchRecord match;
  final VoidCallback? onCorrect;
  const MatchTile({super.key, required this.match, this.onCorrect});
  @override
  Widget build(BuildContext context) {
    final m = match;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        child: ListTile(
          leading: Icon(
              m.status == MatchStatus.live
                  ? Icons.fiber_manual_record
                  : m.status == MatchStatus.paused
                      ? Icons.pause_circle
                      : Icons.check_circle,
              color: m.status == MatchStatus.live ? AppColors.danger : AppColors.textDim),
          title: Text(m.players.map((p) => p.name).join('  –  ')),
          subtitle: Text(matchSummaryLine(m)),
          trailing: onCorrect == null
              ? const Icon(Icons.chevron_right)
              : IconButton(
                  tooltip: 'Ergebnis korrigieren',
                  icon: const Icon(Icons.edit_note),
                  onPressed: onCorrect,
                ),
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => LiveMatchScreen(matchId: m.id))),
        ),
      ),
    );
  }
}

/// Zuschauer-/TV-Ansicht eines Spiels mit automatischer Aktualisierung.
class LiveMatchScreen extends StatefulWidget {
  final String matchId;
  final bool tv;
  const LiveMatchScreen({super.key, required this.matchId, this.tv = false});
  @override
  State<LiveMatchScreen> createState() => _LiveMatchScreenState();
}

class _LiveMatchScreenState extends State<LiveMatchScreen> {
  late bool _tv = widget.tv;

  @override
  void initState() {
    super.initState();
    if (_tv) SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _toggleTv() {
    setState(() => _tv = !_tv);
    SystemChrome.setEnabledSystemUIMode(_tv ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppRepository>();
    return StreamBuilder<MatchRecord?>(
      stream: repo.watchMatch(widget.matchId),
      builder: (context, snap) {
        final m = snap.data;
        return Scaffold(
          appBar: _tv
              ? null
              : AppBar(title: Text(m == null ? 'Spiel' : m.players.map((p) => p.name).join(' – ')), actions: [
                  const LayoutMenuButton(),
                  IconButton(tooltip: 'Vollbild / TV-Modus', icon: const Icon(Icons.fullscreen), onPressed: _toggleTv),
                  IconButton(
                    tooltip: 'Eingabe',
                    icon: const Icon(Icons.edit_note),
                    onPressed: context.watch<AppUser>().uid.isEmpty || m == null || m.status == MatchStatus.voided || m.correction != null
                        ? null
                        : () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => ScoringScreen(matchId: m.id))),
                  ),
                ]),
          body: SafeArea(
            child: snap.hasError || (m == null && snap.connectionState != ConnectionState.waiting)
                ? const Center(child: Text('Begegnung nicht verfügbar'))
                : m == null
                    ? const Center(child: CircularProgressIndicator())
                    : m.status == MatchStatus.voided
                        ? const Center(child: Text('Diese Begegnung wurde annulliert.'))
                        : m.correction != null
                            ? Center(child: Text('${matchSummaryLine(m)} · Sieger: ${m.players[m.winnerIndex!].name}'))
                    : Stack(children: [
                        SingleChildScrollView(
                          padding: EdgeInsets.all(_tv ? 32 : 16),
                          child: ScoreboardView(match: m, tv: _tv),
                        ),
                        if (_tv)
                          Positioned(
                            right: 8,
                            top: 8,
                            child: IconButton(
                                tooltip: 'TV-Modus beenden',
                                icon: const Icon(Icons.fullscreen_exit),
                                onPressed: _toggleTv),
                          ),
                      ]),
          ),
        );
      },
    );
  }
}
