import 'package:flutter/material.dart';

import '../theme.dart';

/// Bausteine des Vereinsdesigns der HSG Wolfen 2000 (angelehnt an die Webseite):
/// Navy-Verlauf mit Wappen-Wasserzeichen, gelbe Balken über Überschriften,
/// schräg gestellte gelbe Etiketten.

const _logoAsset = 'assets/images/hsg_logo.png';

/// Wappen der HSG Wolfen 2000.
class ClubLogo extends StatelessWidget {
  final double size;
  const ClubLogo({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) => Image.asset(
        _logoAsset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Wappen HSG Wolfen 2000',
        errorBuilder: (_, __, ___) => Icon(Icons.shield, size: size, color: AppColors.gelb),
      );
}

/// Hintergrund der ganzen App im Vereinsdesign.
class ClubBackground extends StatelessWidget {
  const ClubBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [AppColors.navy3, AppColors.navy, AppColors.nacht]
              : const [Color(0xFFF7F9FD), Color(0xFFEEF1F8), Color(0xFFE3E8F4)],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth.isFinite ? c.maxWidth : 800.0;
        final size = (w * 0.7).clamp(260.0, 520.0);
        return Stack(children: [
          Positioned(
            right: -size * 0.28,
            top: -size * 0.12,
            child: Opacity(
              opacity: dark ? 0.07 : 0.05,
              child: ExcludeSemantics(child: ClubLogo(size: size)),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Schräg gestelltes gelbes Etikett (wie „Kicker“ auf der Webseite).
class ClubKicker extends StatelessWidget {
  final String text;
  final bool dark;
  const ClubKicker(this.text, {super.key, this.dark = false});

  @override
  Widget build(BuildContext context) => Transform(
        transform: Matrix4.skewX(-0.14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          color: dark ? AppColors.navy : AppColors.gelb,
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Oswald',
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: 1.4,
              color: dark ? AppColors.gelb : AppColors.navy,
            ),
          ),
        ),
      );
}

/// Abschnittsüberschrift: im Vereinsdesign mit gelbem Balken und Großbuchstaben.
class SectionHeading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  const SectionHeading(this.text,
      {super.key, this.trailing, this.padding = const EdgeInsets.only(top: 8, bottom: 10)});

  @override
  Widget build(BuildContext context) {
    final club = AppColors.isClub;
    final style = Theme.of(context).textTheme.titleLarge;
    return Padding(
      padding: padding,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (club) Container(width: 40, height: 5, color: AppColors.gelb, margin: const EdgeInsets.only(bottom: 8)),
            Text(club ? text.toUpperCase() : text, style: style),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Marke für Kopfbereiche: Wappen + Vereinsname + Zusatz.
class ClubBrand extends StatelessWidget {
  final String subtitle;
  final double logo;
  const ClubBrand({super.key, this.subtitle = 'Darts', this.logo = 52});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        ClubLogo(size: logo),
        const SizedBox(width: 12),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('HSG WOLFEN 2000',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontFamily: 'Oswald',
                    fontWeight: FontWeight.w700,
                    fontSize: 22,
                    height: 1.05,
                    letterSpacing: 0.8,
                    color: AppColors.text)),
            const SizedBox(height: 4),
            ClubKicker(subtitle),
          ]),
        ),
      ]);
}
