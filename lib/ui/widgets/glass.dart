import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Glas-Stil (angelehnt an das „Liquid Glass“-Design neuerer Apple-Systeme):
/// farbiger Hintergrund, durchscheinende Flächen mit Unschärfe, heller Rand mit
/// Glanzkante und weicher Schatten. Nur aktiv, wenn [AppColors.isGlass] gesetzt ist.

/// Unschärfe samt Farbsättigung hinter einer Glasfläche.
ui.ImageFilter glassFilter({double blur = 26}) {
  const s = 1.45; // Sättigung: Farben dahinter leuchten leicht auf
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
  return ui.ImageFilter.compose(
    outer: ColorFilter.matrix(<double>[
      sr + s, sg, sb, 0, 0, //
      sr, sg + s, sb, 0, 0,
      sr, sg, sb + s, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    inner: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.clamp),
  );
}

/// Legt – nur im Glas-Stil – eine unscharfe Ebene hinter [child] (z. B. eine
/// durchscheinende Karte). Außerhalb des Glas-Stils unverändert.
Widget glassBlur({required double radius, required Widget child, double blur = 26}) {
  if (!AppColors.isGlass) return child;
  return Stack(fit: StackFit.passthrough, children: [
    Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(filter: glassFilter(blur: blur), child: const SizedBox.expand()),
      ),
    ),
    child,
  ]);
}

/// Dünner Lichtrand mit Glanzkante oben links.
class GlassRim extends StatelessWidget {
  final double radius;
  final Widget child;
  const GlassRim({super.key, required this.radius, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _RimPainter(radius, AppColors.isDark), child: child);
}

class _RimPainter extends CustomPainter {
  final double radius;
  final bool dark;
  _RimPainter(this.radius, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.6);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final hi = dark ? 0.55 : 0.95;
    final lo = dark ? 0.06 : 0.35;
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: hi),
            Colors.white.withValues(alpha: lo),
            Colors.white.withValues(alpha: lo),
            Colors.white.withValues(alpha: hi * 0.55),
          ],
          stops: const [0, 0.35, 0.65, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _RimPainter old) => old.radius != radius || old.dark != dark;
}

/// Farbverlauf mit weichen Farbflecken hinter der ganzen App (nur im Glas-Stil).
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final accent = AppColors.accent;
    final dim = AppColors.accentDim;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth.isFinite ? c.maxWidth : 800.0;
      final h = c.maxHeight.isFinite ? c.maxHeight : 800.0;
      final big = (w > h ? w : h) * 0.85;
      Widget blob(double left, double top, double size, Color color, double alpha) => Positioned(
            left: left,
            top: top,
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)]),
              ),
            ),
          );
      return TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: accent),
        duration: const Duration(milliseconds: 500),
        builder: (context, a, _) {
          final accent = a ?? AppColors.accent;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? [const Color(0xFF0C1714), const Color(0xFF060A0C), const Color(0xFF0A1016)]
                    : [const Color(0xFFEAF5EF), const Color(0xFFE2EDF7), const Color(0xFFF1EAF7)],
              ),
            ),
            child: Stack(children: [
              blob(-big * 0.25, -big * 0.3, big, accent, dark ? 0.45 : 0.38),
              blob(w - big * 0.6, h * 0.25, big * 0.9, dim, dark ? 0.42 : 0.3),
              blob(w * 0.1, h - big * 0.55, big * 0.8, const Color(0xFF4F7CFF), dark ? 0.32 : 0.22),
              blob(w * 0.55, -big * 0.2, big * 0.5, const Color(0xFFB65CFF), dark ? 0.22 : 0.18),
            ]),
          );
        },
      );
    });
  }
}

/// Ersatz für [Card]: im Glas-Stil eine durchscheinende, unscharfe Fläche mit
/// Lichtrand und Schatten, sonst die normale Karte.
class GlassCard extends StatelessWidget {
  final Widget? child;
  final Color? color;
  final Clip? clipBehavior;
  final EdgeInsetsGeometry? margin;
  const GlassCard({super.key, this.child, this.color, this.clipBehavior, this.margin});

  @override
  Widget build(BuildContext context) {
    if (!AppColors.isGlass) {
      return Card(color: color, clipBehavior: clipBehavior, margin: margin, child: child);
    }
    const radius = 24.0;
    final dark = AppColors.isDark;
    final base = dark ? Colors.white : Colors.white;
    final fill = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: color != null
          ? [color!.withValues(alpha: 0.42), color!.withValues(alpha: 0.2)]
          : dark
              ? [
                  Color.alphaBlend(base.withValues(alpha: 0.13), Colors.black.withValues(alpha: 0.28)),
                  Color.alphaBlend(base.withValues(alpha: 0.04), Colors.black.withValues(alpha: 0.28)),
                ]
              : [base.withValues(alpha: 0.7), base.withValues(alpha: 0.38)],
    );
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.35 : 0.12), blurRadius: 30, offset: const Offset(0, 12)),
          ],
        ),
        child: glassBlur(
          radius: radius,
          child: GlassRim(
            radius: radius,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: fill, borderRadius: BorderRadius.circular(radius)),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: clipBehavior ?? Clip.antiAlias,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Unscharfe Leiste (Navigation) im Glas-Stil; sonst unverändert.
class GlassBar extends StatelessWidget {
  final Widget child;
  final bool vertical;
  const GlassBar({super.key, required this.child, this.vertical = false});

  @override
  Widget build(BuildContext context) {
    if (!AppColors.isGlass) return child;
    final dark = AppColors.isDark;
    return ClipRect(
      child: BackdropFilter(
        filter: glassFilter(blur: 30),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: dark ? 0.07 : 0.5),
            border: Border(
              top: vertical ? BorderSide.none : BorderSide(color: Colors.white.withValues(alpha: dark ? 0.3 : 0.9)),
              right: vertical ? BorderSide(color: Colors.white.withValues(alpha: dark ? 0.3 : 0.9)) : BorderSide.none,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
