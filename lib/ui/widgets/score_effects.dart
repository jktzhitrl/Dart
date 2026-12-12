import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../theme.dart';

/// Art des Effekts, der bei einer neuen Aufnahme abgespielt wird.
enum ScoreEffectKind { oneEighty, bust, checkout, legWin, matchWin }

/// Beschreibung eines Effekts (Banner-Text, Farbe, Konfetti).
class ScoreEffect {
  final ScoreEffectKind kind;
  final String title;
  final String? subtitle;
  const ScoreEffect(this.kind, this.title, [this.subtitle]);

  Color get color => switch (kind) {
        ScoreEffectKind.bust => AppColors.danger,
        ScoreEffectKind.oneEighty => AppColors.accent,
        _ => AppColors.warning,
      };

  bool get confetti =>
      kind == ScoreEffectKind.checkout || kind == ScoreEffectKind.legWin || kind == ScoreEffectKind.matchWin;

  Duration get duration => Duration(milliseconds: kind == ScoreEffectKind.matchWin ? 3200 : 1900);
}

/// Spielt über dem Scoreboard einen kurzen Effekt (Banner, Konfetti) ab, wenn eine
/// NEUE Aufnahme dazukommt. Beim ersten Aufbau und bei Rückgängig passiert nichts
/// (so läuft nichts ab, wenn man ein laufendes Spiel nur öffnet). Alle Geräte, die
/// das Spiel ansehen, sehen den Effekt, weil er aus dem synchronisierten Visit-Log kommt.
class ScoreEffectsOverlay extends StatefulWidget {
  final Widget child;

  /// ID und Anzahl der Aufnahmen des Spiels.
  final String? visitId;
  final int visitCount;

  /// Effekt für die jüngste Aufnahme (oder `null`, wenn sie keinen auslöst).
  final ScoreEffect? effect;
  const ScoreEffectsOverlay({
    super.key,
    required this.child,
    required this.visitId,
    required this.visitCount,
    required this.effect,
  });

  @override
  State<ScoreEffectsOverlay> createState() => _ScoreEffectsOverlayState();
}

class _ScoreEffectsOverlayState extends State<ScoreEffectsOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  ScoreEffect? _playing;
  String? _seenId;
  int _seenCount = 0;

  @override
  void initState() {
    super.initState();
    // Stand beim ersten Aufbau merken: ein nur geöffnetes Spiel löst keinen Effekt aus.
    _seenId = widget.visitId;
    _seenCount = widget.visitCount;
  }

  @override
  void didUpdateWidget(covariant ScoreEffectsOverlay old) {
    super.didUpdateWidget(old);
    final isNew = widget.visitId != _seenId && widget.visitCount > _seenCount;
    _seenId = widget.visitId;
    _seenCount = widget.visitCount;
    final fx = widget.effect;
    if (isNew && fx != null && AppSettings.instance.animations) {
      _playing = fx;
      _c.duration = fx.duration;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final fx = _playing;
              if (fx == null || _c.isDismissed || _c.isCompleted) return const SizedBox.shrink();
              return Stack(alignment: Alignment.center, children: [
                if (fx.confetti)
                  Positioned.fill(
                    child: CustomPaint(painter: ConfettiPainter(_c.value, seed: fx.kind.index + 1)),
                  ),
                _Banner(effect: fx, t: _c.value),
              ]);
            },
          ),
        ),
      ),
    ]);
  }
}

class _Banner extends StatelessWidget {
  final ScoreEffect effect;
  final double t;
  const _Banner({required this.effect, required this.t});

  @override
  Widget build(BuildContext context) {
    // Einblenden mit Überschwinger (erste 22 %), halten, dann ausblenden (letzte 25 %).
    final inT = (t / 0.22).clamp(0.0, 1.0);
    final outT = ((t - 0.75) / 0.25).clamp(0.0, 1.0);
    final scale = Curves.elasticOut.transform(inT) * (1 - 0.1 * outT);
    final opacity = (inT.clamp(0.0, 1.0)) * (1 - outT);
    return Opacity(
      key: const Key('scoreEffect'),
      opacity: opacity,
      child: Transform.scale(
        scale: scale.clamp(0.0, 1.4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.background.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: effect.color, width: 3),
            boxShadow: [BoxShadow(color: effect.color.withValues(alpha: 0.55), blurRadius: 40, spreadRadius: 2)],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(effect.title,
                key: const Key('scoreEffectTitle'),
                style: TextStyle(
                    fontSize: 54,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    color: effect.color,
                    height: 1.0)),
            if (effect.subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(effect.subtitle!,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.text)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Konfetti: deterministische Teilchen (gleicher Seed = gleiche Verteilung), von der Mitte
/// nach oben geschleudert, fallen mit Schwerkraft und blenden aus.
class ConfettiPainter extends CustomPainter {
  final double t;
  final int seed;
  final int count;
  ConfettiPainter(this.t, {this.seed = 1, this.count = 70});

  static const _colors = [
    Color(0xFF2ECC71),
    Color(0xFFF5C542),
    Color(0xFFFF5C5C),
    Color(0xFF3FA9F5),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.45);
    final rnd = math.Random(seed);
    for (var i = 0; i < count; i++) {
      final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.15;
      final speed = (0.35 + rnd.nextDouble() * 0.75) * size.shortestSide * 1.6;
      final spin = (rnd.nextDouble() - 0.5) * 14;
      final w = 6 + rnd.nextDouble() * 6;
      final color = _colors[rnd.nextInt(_colors.length)];
      final tt = t * 1.6; // Flugzeit
      final dx = math.cos(angle) * speed * tt;
      final dy = math.sin(angle) * speed * tt + 0.5 * size.shortestSide * 2.2 * tt * tt;
      final fade = t < 0.6 ? 1.0 : (1 - (t - 0.6) / 0.4).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(spin * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.55), const Radius.circular(1.5)),
        Paint()..color = color.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ConfettiPainter old) => old.t != t || old.seed != seed;
}

/// Lässt das Kind wackeln, sobald [trigger] auf einen neuen (nicht-null) Wert wechselt
/// (z. B. Bust). Beim ersten Aufbau wackelt nichts.
class ShakeOnTrigger extends StatefulWidget {
  final Object? trigger;
  final Widget child;
  const ShakeOnTrigger({super.key, required this.trigger, required this.child});

  @override
  State<ShakeOnTrigger> createState() => _ShakeOnTriggerState();
}

class _ShakeOnTriggerState extends State<ShakeOnTrigger> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void didUpdateWidget(covariant ShakeOnTrigger old) {
    super.didUpdateWidget(old);
    if (widget.trigger != null && widget.trigger != old.trigger && AppSettings.instance.animations) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          final dx = _c.isAnimating ? math.sin(t * math.pi * 7) * 9 * (1 - t) : 0.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      );
}

/// Blendet bei jeder Änderung von [value] kurz eine Farbfläche hinter dem Kind auf.
class FlashOnChange extends StatefulWidget {
  final Object? value;
  final Color color;
  final BorderRadius radius;
  final Widget child;
  const FlashOnChange({
    super.key,
    required this.value,
    required this.color,
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(18)),
  });

  @override
  State<FlashOnChange> createState() => _FlashOnChangeState();
}

class _FlashOnChangeState extends State<FlashOnChange> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));

  @override
  void didUpdateWidget(covariant FlashOnChange old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && AppSettings.instance.animations) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: widget.radius,
            color: widget.color.withValues(alpha: _c.isAnimating ? 0.32 * (1 - _c.value) : 0),
          ),
          child: child,
        ),
      );
}
