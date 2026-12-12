import 'package:flutter/material.dart';

import '../../core/models/dart_throw.dart';
import '../theme.dart';
import 'glass.dart';

/// Zwischenstand der laufenden Aufnahme: drei Dart-Plätze, Summe und neuer Rest.
class VisitBar extends StatelessWidget {
  final List<DartThrow> darts;

  /// Rest des Spielers nach den bisherigen Darts (Vorschau; bei Bust der alte Rest).
  final int remaining;
  final bool bust;
  final bool checkout;
  const VisitBar({
    super.key,
    required this.darts,
    required this.remaining,
    this.bust = false,
    this.checkout = false,
  });

  @override
  Widget build(BuildContext context) {
    final sum = darts.fold<int>(0, (a, d) => a + d.score);
    final accent = bust ? AppColors.danger : (checkout ? AppColors.warning : AppColors.accent);
    return glassBlur(
      radius: 14,
      child: Container(
      key: const Key('visitBar'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: darts.isEmpty ? AppColors.border : accent.withValues(alpha: 0.7)),
      ),
      child: Row(children: [
        for (var i = 0; i < 3; i++) ...[
          Expanded(child: _Slot(index: i, dart: i < darts.length ? darts[i] : null)),
          const SizedBox(width: 6),
        ],
        Container(width: 1, height: 36, color: AppColors.border),
        const SizedBox(width: 10),
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(bust ? 'BUST' : checkout ? 'CHECKOUT' : '= $sum',
              key: const Key('visitSum'),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: accent)),
          Text('Rest $remaining', style: TextStyle(fontSize: 12, color: AppColors.textDim)),
        ]),
      ]),
    ),
    );
  }
}

class _Slot extends StatelessWidget {
  final int index;
  final DartThrow? dart;
  const _Slot({required this.index, required this.dart});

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
                    : AppColors.accent.withValues(alpha: 0.5);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: d == null ? Colors.transparent : color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color, width: d == null ? 1 : 0),
      ),
      child: Text(
        d == null ? '${index + 1}' : d.label,
        key: Key('slot-$index'),
        style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: d == null ? AppColors.textDim : Colors.white),
      ),
    );
  }
}
