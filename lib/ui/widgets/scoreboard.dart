import 'package:flutter/material.dart';

import '../../core/checkout/checkout_calculator.dart';
import '../../core/games/around_the_clock.dart';
import '../../core/games/cricket.dart';
import '../../core/models/dart_throw.dart';
import '../../core/models/rules.dart';
import '../../data/models.dart';
import '../app_settings.dart';
import '../theme.dart';
import 'score_effects.dart';
import 'glass.dart';

String initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1)
    return parts.first.characters.take(2).toString().toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first)
      .toUpperCase();
}

/// Stabile Avatar-Farbe je Name (gleicher Spieler = gleiche Farbe auf allen Geräten).
Color avatarColor(String name) {
  // FNV-1a-Hash, danach Goldener Winkel: ähnliche Namen bekommen deutlich verschiedene Farbtöne.
  var h = 0x811c9dc5;
  for (final c in name.trim().toLowerCase().runes) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  final hue = (h % 997) * 137.508 % 360;
  return HSLColor.fromAHSL(1, hue, 0.55, AppColors.isDark ? 0.36 : 0.45)
      .toColor();
}

class PlayerAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const PlayerAvatar(this.name, {super.key, this.radius = 20});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        backgroundColor: avatarColor(name),
        child: Text(initials(name),
            style: TextStyle(
                fontSize: radius * 0.8,
                fontWeight: FontWeight.w700,
                color: Colors.white)),
      );
}

/// Kompakte Checkout-Vorschläge für den aktiven Spieler.
class CheckoutPanel extends StatelessWidget {
  final int remaining;
  final OutMode outMode;
  final int dartsLeft;
  final int? favoriteDouble;
  final bool large;
  const CheckoutPanel({
    super.key,
    required this.remaining,
    required this.outMode,
    this.dartsLeft = 3,
    this.favoriteDouble,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final calc = CheckoutCalculator(outMode: outMode);
    final sug = calc.suggestions(remaining,
        dartsLeft: dartsLeft, favoriteDouble: favoriteDouble);
    if (sug.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in sug.take(large ? 3 : 4))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              SizedBox(
                width: large ? 130 : 110,
                child: Text(s.kind.label,
                    style: TextStyle(
                        color: AppColors.textDim, fontSize: large ? 16 : 12)),
              ),
              for (final d in s.route.darts) ...[
                _DartChip(d, large: large),
                const SizedBox(width: 4),
              ],
            ]),
          ),
      ],
    );
  }
}

class _DartChip extends StatelessWidget {
  final DartThrow dart;
  final bool large;
  const _DartChip(this.dart, {this.large = false});
  @override
  Widget build(BuildContext context) {
    final color = dart.isTriple
        ? const Color(0xFFC0392B)
        : dart.isDouble
            ? AppColors.accentDim
            : AppColors.surfaceHigh;
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: large ? 12 : 8, vertical: large ? 6 : 3),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      child: Text(dart.label,
          style: TextStyle(
              fontWeight: FontWeight.w700, fontSize: large ? 20 : 14)),
    );
  }
}

/// Scoreboard für alle Spielarten. [tv] = große Darstellung für Fernseher/Beamer.
class ScoreboardView extends StatelessWidget {
  final MatchRecord match;
  final Map<String, int?> favoriteDoubles;
  final bool tv;
  final String? boardName;

  /// Erzwingt ein Layout (z. B. kompakt in der Live-Raster-Ansicht).
  final ScoreLayout? layoutOverride;
  const ScoreboardView({
    super.key,
    required this.match,
    this.favoriteDoubles = const {},
    this.tv = false,
    this.boardName,
    this.layoutOverride,
  });

  @override
  Widget build(BuildContext context) {
    if (match.x01 == null) {
      if (match.cricket != null) return _CricketBoard(match: match, tv: tv);
      if (match.clock != null) return _ClockBoard(match: match, tv: tv);
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final layout = layoutOverride ?? AppSettings.instance.layout;
        return _X01Board(
          match: match,
          tv: tv || layout == ScoreLayout.wide,
          compact: layout == ScoreLayout.compact && !tv,
          arena: layout == ScoreLayout.arena,
          favs: favoriteDoubles,
          boardName: boardName,
        );
      },
    );
  }
}

class _X01Board extends StatelessWidget {
  final MatchRecord match;
  final bool tv;
  final bool compact;
  final bool arena;
  final Map<String, int?> favs;
  final String? boardName;
  const _X01Board({
    required this.match,
    required this.tv,
    required this.favs,
    this.compact = false,
    this.arena = false,
    this.boardName,
  });

  @override
  Widget build(BuildContext context) {
    final x = match.x01!;
    final s = x.state;
    final preview = s.isFinished ? null : x.previewDraft(match.draft);
    final latest = x.visits.lastOrNull;

    _PlayerData dataFor(int i) => _PlayerData(
          name: match.players[i].name,
          remaining:
              i == s.currentPlayer && preview != null && match.draft.isNotEmpty
                  ? preview.remaining
                  : s.remaining[i],
          active: !s.isFinished && i == s.currentPlayer,
          winner: s.winnerIndex == i,
          legs: s.legsWon[i],
          sets: s.setsWon[i],
          showSets: x.rules.format.usesSets,
          average: x.legAverage(i),
          matchAverage: _matchAverage(match, i),
          dartsInLeg: x.visits
              .where((v) => v.legNo == s.legNo && v.playerIndex == i)
              .fold<int>(0, (a, v) => a + v.dartsThrown),
          lastVisit: x.visits.where((v) => v.playerIndex == i).lastOrNull,
          badge: latest != null && latest.playerIndex == i ? latest : null,
          draft: i == s.currentPlayer && !s.isFinished ? match.draft : const [],
          startedLeg: s.legStarter == i,
          favoriteDouble: favs[match.players[i].id],
          outMode: x.rules.outMode,
          dartsLeft: i == s.currentPlayer && preview != null
              ? preview.dartsLeft.clamp(1, 3)
              : 3,
        );

    final players = [for (var i = 0; i < match.players.length; i++) dataFor(i)];

    // Effekt für die jüngste Aufnahme (180, Bust, Checkout, Leg-/Matchgewinn).
    ScoreEffect? effect;
    if (latest != null) {
      final who = match.players[latest.playerIndex].name;
      if (latest.checkout) {
        effect = s.isFinished
            ? ScoreEffect(ScoreEffectKind.matchWin, 'SIEG',
                '$who · Checkout ${latest.points}')
            : ScoreEffect(ScoreEffectKind.legWin, 'LEG',
                '$who · Checkout ${latest.points}');
      } else if (latest.bust) {
        effect = ScoreEffect(ScoreEffectKind.bust, 'BUST', who);
      } else if (latest.points == 180) {
        effect = ScoreEffect(ScoreEffectKind.oneEighty, '180', who);
      }
    }

    return ScoreEffectsOverlay(
      visitId: latest?.id,
      visitCount: x.visits.length,
      effect: effect,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(match: match, tv: tv, boardName: boardName),
          const SizedBox(height: 8),
          if (arena)
            Column(children: [
              for (var i = 0; i < players.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ArenaRow(
                      key: Key('player-card-$i'), d: players[i], tv: tv),
                ),
            ])
          else if (compact)
            _CompactBoard(players: players)
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < players.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                        child: _PlayerCard(
                            key: Key('player-card-$i'), d: players[i], tv: tv)),
                  ]
                ],
              ),
            ),
        ],
      ),
    );
  }

  static double? _matchAverage(MatchRecord m, int i) {
    final visits = m.x01!.visits.where((v) => v.playerIndex == i);
    final darts = visits.fold<int>(0, (a, v) => a + v.dartsThrown);
    if (darts == 0) return null;
    return visits.fold<int>(0, (a, v) => a + v.points) / darts * 3;
  }
}

/// Für die Anzeige berechnete Werte eines Spielers.
class _PlayerData {
  final String name;
  final int remaining;
  final bool active;
  final bool winner;
  final int legs;
  final int sets;
  final bool showSets;
  final double? average;
  final double? matchAverage;
  final int dartsInLeg;
  final dynamic lastVisit;

  /// Letzte Aufnahme des gesamten Spiels, falls von diesem Spieler (für Effekte).
  final dynamic badge;
  final List<DartThrow> draft;
  final bool startedLeg;
  final int? favoriteDouble;
  final OutMode outMode;
  final int dartsLeft;
  const _PlayerData({
    required this.name,
    required this.remaining,
    required this.active,
    required this.winner,
    required this.legs,
    required this.sets,
    required this.showSets,
    required this.average,
    required this.matchAverage,
    required this.dartsInLeg,
    required this.lastVisit,
    required this.badge,
    required this.draft,
    required this.startedLeg,
    required this.favoriteDouble,
    required this.outMode,
    required this.dartsLeft,
  });
}

/// Zahl, die beim Wechsel weich zum neuen Wert zählt.
class _CountingNumber extends StatelessWidget {
  final int value;
  final TextStyle style;
  final Key? textKey;
  const _CountingNumber(
      {required this.value, required this.style, this.textKey});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(end: value.toDouble()),
        duration: AppSettings.instance.duration(550),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) =>
            Text('${v.round()}', key: textKey, style: style),
      );
}

/// Effekt-Plakette für besondere Aufnahmen (180, Checkout, Bust, 140+).
class _EventBadge extends StatelessWidget {
  final dynamic visit;
  final double scale;
  const _EventBadge({required this.visit, required this.scale});

  @override
  Widget build(BuildContext context) {
    final String? text;
    final Color color;
    if (visit.checkout == true) {
      text = 'CHECKOUT ${visit.points}';
      color = AppColors.warning;
    } else if (visit.bust == true) {
      text = 'BUST';
      color = AppColors.danger;
    } else if (visit.points == 180) {
      text = '180!';
      color = AppColors.warning;
    } else if (visit.points >= 140) {
      text = '${visit.points}';
      color = AppColors.accent;
    } else {
      return const SizedBox.shrink();
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(visit.id),
      tween: Tween<double>(begin: 0.4, end: 1),
      duration: AppSettings.instance.duration(450),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        padding:
            EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 3 * scale),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Text(text,
            style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 13 * scale)),
      ),
    );
  }
}

/// Kompaktes Layout: eine Zeile je Spieler.
class _CompactBoard extends StatelessWidget {
  final List<_PlayerData> players;
  const _CompactBoard({required this.players});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var i = 0; i < players.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _CompactRow(key: Key('player-card-$i'), d: players[i]),
        ),
    ]);
  }
}

class _CompactRow extends StatelessWidget {
  final _PlayerData d;
  const _CompactRow({super.key, required this.d});

  @override
  Widget build(BuildContext context) {
    final d = this.d;
    return ShakeOnTrigger(
      trigger: d.badge?.bust == true ? d.badge.id : null,
      child: glassBlur(
        radius: 16,
        child: AnimatedContainer(
          duration: AppSettings.instance.duration(250),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: d.active ? AppColors.surfaceHigh : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: d.winner
                    ? AppColors.warning
                    : (d.active ? AppColors.accent : AppColors.border),
                width: d.active || d.winner ? 2 : 1),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              PlayerAvatar(d.name, radius: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(d.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        if (d.startedLeg)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Icon(Icons.adjust,
                                size: 14, color: AppColors.textDim),
                          ),
                        if (d.winner)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Icon(Icons.emoji_events,
                                size: 18, color: AppColors.warning),
                          ),
                        if (d.badge != null)
                          Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _EventBadge(visit: d.badge, scale: 0.85)),
                      ]),
                      const SizedBox(height: 2),
                      Wrap(spacing: 12, children: [
                        _Mini(
                            'Legs',
                            d.showSets
                                ? '${d.legs} · Sätze ${d.sets}'
                                : '${d.legs}',
                            0.9),
                        _Mini(
                            'Ø',
                            d.average == null
                                ? '–'
                                : d.average!.toStringAsFixed(1),
                            0.9),
                        _Mini('Darts', '${d.dartsInLeg}', 0.9),
                        _Mini(
                            'Letzte',
                            d.lastVisit == null
                                ? '–'
                                : (d.lastVisit.bust
                                    ? 'Bust'
                                    : '${d.lastVisit.points}'),
                            0.9),
                      ]),
                    ]),
              ),
              _CountingNumber(
                value: d.remaining,
                textKey: const Key('remaining'),
                style: bigNumber.copyWith(
                    fontSize: 46,
                    color: d.active ? AppColors.accent : AppColors.text),
              ),
            ]),
            if (d.active) ...[
              const SizedBox(height: 6),
              Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Aufnahme:',
                        style:
                            TextStyle(color: AppColors.textDim, fontSize: 12)),
                    for (final t in d.draft)
                      Chip(
                        label:
                            Text(t.label, style: const TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                    if (d.draft.isEmpty)
                      const Text('–', style: TextStyle(fontSize: 12)),
                  ]),
              const SizedBox(height: 4),
              CheckoutPanel(
                  remaining: d.remaining,
                  outMode: d.outMode,
                  dartsLeft: d.dartsLeft,
                  favoriteDouble: d.favoriteDouble),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final MatchRecord match;
  final bool tv;
  final String? boardName;
  const _Header({required this.match, required this.tv, this.boardName});
  @override
  Widget build(BuildContext context) {
    final x = match.x01;
    final parts = <String>[
      match.gameType.label,
      if (x != null) x.rules.label.split('·').last.trim(),
      if (x != null) x.rules.format.label,
      if (x != null) 'Leg ${x.state.legNo}',
      if (boardName != null) boardName!,
      if (match.status == MatchStatus.paused) '⏸ pausiert',
    ];
    return Text(parts.join('  ·  '),
        style: TextStyle(color: AppColors.textDim, fontSize: tv ? 20 : 13));
  }
}

class _PlayerCard extends StatelessWidget {
  final _PlayerData d;
  final bool tv;
  const _PlayerCard({super.key, required this.d, required this.tv});

  @override
  Widget build(BuildContext context) {
    final d = this.d;
    final scale = tv ? 1.7 : 1.0;
    final glow = d.winner ? AppColors.warning : AppColors.accent;
    return ShakeOnTrigger(
      trigger: d.badge?.bust == true ? d.badge.id : null,
      child: AnimatedScale(
        scale: d.active || d.winner ? 1.0 : 0.975,
        duration: AppSettings.instance.duration(300),
        curve: Curves.easeOut,
        child: FlashOnChange(
          value: d.remaining,
          color: AppColors.accent,
          radius: BorderRadius.circular(22),
          child: glassBlur(
            radius: 22,
            child: AnimatedContainer(
              duration: AppSettings.instance.duration(300),
              curve: Curves.easeOut,
              padding: EdgeInsets.all(12 * scale),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: d.active || d.winner
                      ? [
                          AppColors.surfaceHigh,
                          Color.lerp(AppColors.surfaceHigh, glow, 0.14)!
                        ]
                      : [AppColors.surface, AppColors.surface],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                    color: d.winner
                        ? AppColors.warning
                        : (d.active ? AppColors.accent : AppColors.border),
                    width: d.active || d.winner ? 2.5 : 1),
                boxShadow: [
                  if (d.active || d.winner)
                    BoxShadow(
                        color: glow.withValues(alpha: 0.28),
                        blurRadius: 26,
                        spreadRadius: 1),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    PlayerAvatar(d.name, radius: 18 * scale),
                    SizedBox(width: 8 * scale),
                    Expanded(
                      child: Text(d.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 18 * scale,
                              fontWeight: FontWeight.w700)),
                    ),
                    if (d.startedLeg)
                      Icon(Icons.adjust,
                          size: 16 * scale, color: AppColors.textDim),
                    if (d.winner)
                      Icon(Icons.emoji_events,
                          color: AppColors.warning, size: 22 * scale),
                  ]),
                  SizedBox(height: 4 * scale),
                  Center(
                    child: FittedBox(
                      child: _CountingNumber(
                        value: d.remaining,
                        textKey: const Key('remaining'),
                        style: bigNumber.copyWith(
                            fontSize: 84 * scale,
                            color:
                                d.active ? AppColors.accent : AppColors.text),
                      ),
                    ),
                  ),
                  if (d.badge != null)
                    Center(
                        child: Padding(
                      padding: EdgeInsets.only(top: 4 * scale),
                      child: _EventBadge(visit: d.badge, scale: scale),
                    )),
                  SizedBox(height: 4 * scale),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _Stat('Legs', '${d.legs}', scale),
                    if (d.showSets) ...[
                      SizedBox(width: 16 * scale),
                      _Stat('Sätze', '${d.sets}', scale)
                    ],
                  ]),
                  SizedBox(height: 6 * scale),
                  Wrap(spacing: 14 * scale, runSpacing: 2, children: [
                    _Mini(
                        'Ø Leg',
                        d.average == null ? '–' : d.average!.toStringAsFixed(1),
                        scale),
                    _Mini(
                        'Ø Match',
                        d.matchAverage == null
                            ? '–'
                            : d.matchAverage!.toStringAsFixed(1),
                        scale),
                    _Mini('Darts', '${d.dartsInLeg}', scale),
                    _Mini(
                        'Letzte',
                        d.lastVisit == null
                            ? '–'
                            : (d.lastVisit.bust
                                ? 'Bust'
                                : '${d.lastVisit.points}'),
                        scale),
                  ]),
                  if (d.active) ...[
                    SizedBox(height: 6 * scale),
                    Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Aufnahme:',
                              style: TextStyle(
                                  color: AppColors.textDim,
                                  fontSize: 13 * scale)),
                          for (final t in d.draft)
                            Chip(
                              label: Text(t.label,
                                  style: TextStyle(fontSize: 13 * scale)),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                            ),
                          if (d.draft.isEmpty)
                            Text('–', style: TextStyle(fontSize: 13 * scale)),
                        ]),
                    SizedBox(height: 6 * scale),
                    CheckoutPanel(
                        remaining: d.remaining,
                        outMode: d.outMode,
                        dartsLeft: d.dartsLeft,
                        favoriteDouble: d.favoriteDouble,
                        large: tv),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final double scale;
  const _Stat(this.label, this.value, this.scale);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: bigNumber.copyWith(fontSize: 30 * scale)),
        Text(label,
            style: TextStyle(color: AppColors.textDim, fontSize: 12 * scale)),
      ]);
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  final double scale;
  const _Mini(this.label, this.value, this.scale);
  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(
            text: '$label ',
            style: TextStyle(color: AppColors.textDim, fontSize: 12 * scale)),
        TextSpan(
            text: value,
            style:
                TextStyle(fontWeight: FontWeight.w700, fontSize: 14 * scale)),
      ]));
}

class _CricketBoard extends StatelessWidget {
  final MatchRecord match;
  final bool tv;
  const _CricketBoard({required this.match, required this.tv});

  static String _marks(int n) =>
      switch (n) { 0 => '', 1 => '/', 2 => '✕', _ => '⊗' };

  @override
  Widget build(BuildContext context) {
    final c = match.cricket!;
    final s = c.state;
    final scale = tv ? 1.6 : 1.0;
    final n = match.players.length;
    // Spalten: Spieler 0 | Zahl | Spieler 1..n-1
    Widget cell(String text,
            {bool bold = false,
            bool big = false,
            bool active = false,
            int flex = 2}) =>
        Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: (big ? 28 : 16) * scale,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                    color: active ? AppColors.accent : null)),
          ),
        );
    List<Widget> row(int Function(int player) marks, String middle,
            {bool points = false}) =>
        [
          cell(points ? '${s.points[0]}' : _marks(marks(0)),
              big: !points, bold: points),
          cell(middle, bold: true, flex: 1),
          for (var i = 1; i < n; i++)
            cell(points ? '${s.points[i]}' : _marks(marks(i)),
                big: !points, bold: points),
        ];
    return Column(children: [
      Text('Cricket${c.cutThroat ? ' (Cut-Throat)' : ''}',
          style: TextStyle(color: AppColors.textDim, fontSize: 13 * scale)),
      const SizedBox(height: 8),
      GlassCard(
        child: Padding(
          padding: EdgeInsets.all(12 * scale),
          child: Column(children: [
            Row(children: [
              for (var i = 0; i < n; i++) ...[
                if (i == 1) cell('', flex: 1),
                cell(match.players[i].name,
                    bold: true,
                    active: s.currentPlayer == i && s.winnerIndex == null),
              ],
              if (n == 1) cell('', flex: 1),
            ]),
            for (final num in CricketMatch.numbers)
              Row(
                  children: row(
                      (p) => s.marks[p][num]!, num == 25 ? 'Bull' : '$num')),
            const Divider(),
            Row(children: row((p) => 0, 'Pkt', points: true)),
          ]),
        ),
      ),
    ]);
  }
}

class _ClockBoard extends StatelessWidget {
  final MatchRecord match;
  final bool tv;
  const _ClockBoard({required this.match, required this.tv});
  @override
  Widget build(BuildContext context) {
    final s = match.clock!.state;
    final scale = tv ? 1.6 : 1.0;
    return Column(children: [
      Text('Around the Clock',
          style: TextStyle(color: AppColors.textDim, fontSize: 13 * scale)),
      const SizedBox(height: 8),
      for (var i = 0; i < match.players.length; i++)
        GlassCard(
          child: Padding(
            padding: EdgeInsets.all(12 * scale),
            child: Row(children: [
              PlayerAvatar(match.players[i].name, radius: 18 * scale),
              SizedBox(width: 10 * scale),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(match.players[i].name,
                          style: TextStyle(
                              fontSize: 18 * scale,
                              fontWeight: FontWeight.w700,
                              color:
                                  s.currentPlayer == i && s.winnerIndex == null
                                      ? AppColors.accent
                                      : null)),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                          value:
                              s.progress[i] / AroundTheClockMatch.targetCount,
                          minHeight: 8),
                    ]),
              ),
              SizedBox(width: 12 * scale),
              Text(
                  s.progress[i] >= AroundTheClockMatch.targetCount
                      ? '🏆'
                      : AroundTheClockMatch.targetLabel(s.progress[i]),
                  key: Key('clock-target-$i'),
                  style: bigNumber.copyWith(
                      fontSize: 44 * scale, color: AppColors.accent)),
            ]),
          ),
        ),
    ]);
  }
}

/// Dart-Feld der Aufnahme (Arena): Treffer erscheinen mit kurzer Einschlag-Animation.
class _DartSlot extends StatelessWidget {
  final DartThrow? dart;
  final int index;
  final double scale;
  const _DartSlot(
      {required this.dart, required this.index, required this.scale});

  @override
  Widget build(BuildContext context) {
    final d = dart;
    final color = d == null
        ? AppColors.border
        : d.isTriple
            ? const Color(0xFFC0392B)
            : d.isDouble
                ? AppColors.accentDim
                : d.isMiss
                    ? AppColors.textDim
                    : AppColors.surfaceHigh;
    return AnimatedContainer(
      duration: AppSettings.instance.duration(180),
      width: 66 * scale,
      height: 42 * scale,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: d == null ? Colors.transparent : color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: d == null ? AppColors.border : color.withValues(alpha: 0.9),
            width: 1.5),
      ),
      child: AnimatedSwitcher(
        duration: AppSettings.instance.duration(240),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: Tween<double>(begin: 1.7, end: 1).animate(anim),
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: Text(
          d == null ? '${index + 1}' : d.label,
          key: ValueKey('${index}_${d?.label}'),
          style: TextStyle(
            fontSize: 19 * scale,
            fontWeight: FontWeight.w800,
            color: d == null ? AppColors.textDim : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Anzeige der Legs (und Sätze) als große Kästchen.
class _LegsBox extends StatelessWidget {
  final int legs;
  final int sets;
  final bool showSets;
  final double scale;
  const _LegsBox(
      {required this.legs,
      required this.sets,
      required this.showSets,
      required this.scale});

  Widget _cell(String label, int v) => Container(
        padding:
            EdgeInsets.symmetric(horizontal: 12 * scale, vertical: 4 * scale),
        decoration: BoxDecoration(
          color: AppColors.background
              .withValues(alpha: AppColors.isDark ? 0.45 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10 * scale,
                  letterSpacing: 1.2,
                  color: AppColors.textDim)),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: v.toDouble()),
            duration: AppSettings.instance.duration(350),
            builder: (context, x, _) => Text('${x.round()}',
                style: bigNumber.copyWith(
                    fontSize: 34 * scale, color: AppColors.text)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (showSets) ...[_cell('SETS', sets), SizedBox(width: 8 * scale)],
        _cell('LEGS', legs),
      ]);
}

/// Arena-Layout: breite Spielerzeile (angelehnt an Turnier-Scoreboards im Stil von Autodarts).
class _ArenaRow extends StatelessWidget {
  final _PlayerData d;
  final bool tv;
  const _ArenaRow({super.key, required this.d, required this.tv});

  @override
  Widget build(BuildContext context) {
    final d = this.d;
    final s = tv ? 1.5 : 1.0;
    final glow = d.winner ? AppColors.warning : AppColors.accent;
    final highlighted = d.active || d.winner;

    // Dart-Felder: aktiver Spieler = laufende Aufnahme, sonst die letzte Aufnahme.
    final List<DartThrow>? shown =
        d.active ? d.draft : (d.lastVisit?.darts as List<DartThrow>?);
    final inactiveTotal =
        !d.active && d.lastVisit != null && d.lastVisit.darts == null;

    return ShakeOnTrigger(
      trigger: d.badge?.bust == true ? d.badge.id : null,
      child: AnimatedScale(
        scale: highlighted ? 1.0 : 0.985,
        duration: AppSettings.instance.duration(300),
        curve: Curves.easeOut,
        child: FlashOnChange(
          value: d.remaining,
          color: AppColors.accent,
          child: glassBlur(
            radius: 18,
            child: AnimatedContainer(
              duration: AppSettings.instance.duration(300),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  highlighted
                      ? Color.lerp(AppColors.surfaceHigh, glow, 0.16)!
                      : AppColors.surface,
                  AppColors.surface,
                ]),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: d.winner
                        ? AppColors.warning
                        : (d.active ? AppColors.accent : AppColors.border),
                    width: highlighted ? 2 : 1),
                boxShadow: [
                  if (highlighted)
                    BoxShadow(
                        color: glow.withValues(alpha: 0.26),
                        blurRadius: 26,
                        spreadRadius: 1),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(17),
                // Stack statt IntrinsicHeight: Die Höhe ergibt sich aus dem Inhalt
                // (Checkout-Leiste animiert ihre Größe).
                child: Stack(children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: AnimatedContainer(
                      duration: AppSettings.instance.duration(300),
                      width: (d.active ? 10 : 4) * s,
                      color: d.winner
                          ? AppColors.warning
                          : (d.active ? AppColors.accent : AppColors.border),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        (d.active ? 24 : 18) * s, 12 * s, 14 * s, 12 * s),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            PlayerAvatar(d.name, radius: 20 * s),
                            SizedBox(width: 10 * s),
                            Expanded(
                              child: Row(children: [
                                Flexible(
                                  child: Text(d.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 24 * s,
                                          fontWeight: FontWeight.w800)),
                                ),
                                if (d.startedLeg)
                                  Padding(
                                    padding: EdgeInsets.only(left: 8 * s),
                                    child: Icon(Icons.adjust,
                                        size: 18 * s, color: AppColors.textDim),
                                  ),
                                if (d.winner)
                                  Padding(
                                    padding: EdgeInsets.only(left: 8 * s),
                                    child: Icon(Icons.emoji_events,
                                        size: 24 * s, color: AppColors.warning),
                                  ),
                                if (d.badge != null)
                                  Padding(
                                    padding: EdgeInsets.only(left: 10 * s),
                                    child:
                                        _EventBadge(visit: d.badge, scale: s),
                                  ),
                              ]),
                            ),
                            _LegsBox(
                                legs: d.legs,
                                sets: d.sets,
                                showSets: d.showSets,
                                scale: s),
                          ]),
                          SizedBox(height: 8 * s),
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            d.active
                                                ? 'AM WURF'
                                                : 'LETZTE AUFNAHME',
                                            style: TextStyle(
                                                fontSize: 10 * s,
                                                letterSpacing: 1.4,
                                                color: d.active
                                                    ? AppColors.accent
                                                    : AppColors.textDim)),
                                        SizedBox(height: 4 * s),
                                        if (inactiveTotal)
                                          Text(
                                              d.lastVisit.bust
                                                  ? 'BUST'
                                                  : 'Σ ${d.lastVisit.points}',
                                              style: TextStyle(
                                                  fontSize: 26 * s,
                                                  fontWeight: FontWeight.w800,
                                                  color: d.lastVisit.bust
                                                      ? AppColors.danger
                                                      : AppColors.text))
                                        else
                                          Wrap(
                                              spacing: 6 * s,
                                              runSpacing: 6 * s,
                                              children: [
                                                for (var i = 0; i < 3; i++)
                                                  _DartSlot(
                                                    index: i,
                                                    scale: s,
                                                    dart: shown != null &&
                                                            i < shown.length
                                                        ? shown[i]
                                                        : null,
                                                  ),
                                              ]),
                                        SizedBox(height: 8 * s),
                                        Wrap(
                                            spacing: 16 * s,
                                            runSpacing: 2,
                                            children: [
                                              _Mini(
                                                  'Ø Leg',
                                                  d.average == null
                                                      ? '–'
                                                      : d.average!
                                                          .toStringAsFixed(1),
                                                  s),
                                              _Mini(
                                                  'Ø Match',
                                                  d.matchAverage == null
                                                      ? '–'
                                                      : d.matchAverage!
                                                          .toStringAsFixed(1),
                                                  s),
                                              _Mini('Darts', '${d.dartsInLeg}',
                                                  s),
                                            ]),
                                      ]),
                                ),
                                Expanded(
                                  flex: 5,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: _CountingNumber(
                                        value: d.remaining,
                                        textKey: const Key('remaining'),
                                        style: bigNumber.copyWith(
                                            fontSize: 104 * s,
                                            color: d.active
                                                ? AppColors.accent
                                                : AppColors.text),
                                      ),
                                    ),
                                  ),
                                ),
                              ]),
                          if (d.active) ...[
                            SizedBox(height: 8 * s),
                            _ArenaCheckout(d: d, scale: s),
                          ],
                        ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Checkout-Leiste der Arena: Standardweg und eine Alternative als große Dart-Felder.
class _ArenaCheckout extends StatelessWidget {
  final _PlayerData d;
  final double scale;
  const _ArenaCheckout({required this.d, required this.scale});

  @override
  Widget build(BuildContext context) {
    final sug = CheckoutCalculator(outMode: d.outMode)
        .suggestions(d.remaining,
            dartsLeft: d.dartsLeft, favoriteDouble: d.favoriteDouble)
        .take(2)
        .toList();
    return AnimatedSize(
      duration: AppSettings.instance.duration(250),
      curve: Curves.easeOut,
      alignment: Alignment.topLeft,
      child: sug.isEmpty
          ? const SizedBox(width: double.infinity)
          : Container(
              key: const Key('arenaCheckout'),
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                  horizontal: 12 * scale, vertical: 8 * scale),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: AppColors.warning.withValues(alpha: 0.6)),
              ),
              child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 18 * scale,
                  runSpacing: 6 * scale,
                  children: [
                    Text('CHECKOUT',
                        style: TextStyle(
                            fontSize: 12 * scale,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w900,
                            color: AppColors.warning)),
                    for (final x in sug)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final t in x.route.darts) ...[
                          _DartChip(t, large: true),
                          SizedBox(width: 6 * scale)
                        ],
                      ]),
                  ]),
            ),
    );
  }
}

/// Kleines Menü zum schnellen Wechseln des Scoreboard-Layouts.
class LayoutMenuButton extends StatelessWidget {
  const LayoutMenuButton({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSettings.instance,
        builder: (context, _) => PopupMenuButton<ScoreLayout>(
          key: const Key('layoutMenu'),
          tooltip: 'Layout',
          icon: Icon(AppSettings.instance.layout.icon),
          initialValue: AppSettings.instance.layout,
          onSelected: AppSettings.instance.setLayout,
          itemBuilder: (_) => [
            for (final l in ScoreLayout.values)
              PopupMenuItem(
                value: l,
                child: Row(children: [
                  Icon(l.icon, size: 20),
                  const SizedBox(width: 12),
                  Text(l.label)
                ]),
              ),
          ],
        ),
      );
}
