/// Six-month deposit bar chart for the Progress tab.
library;

import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';
import '../../domain/domain.dart';

/// Displays trailing [MonthTotal] columns with the current month highlighted
/// in a warm amber gradient. Renders a clean baseline and labels when empty.
class MonthlyBars extends StatelessWidget {
  const MonthlyBars({
    super.key,
    required this.months,
    required this.palette,
    required this.format,
  });

  final List<MonthTotal> months;
  final Palette palette;
  final String Function(int) format;

  static const double _maxBarHeight = 84;

  @override
  Widget build(BuildContext context) {
    final peak = months.fold<int>(
      1,
      (best, m) => m.total > best ? m.total : best,
    );
    final any = months.any((m) => m.total > 0);
    final isDark = palette.background.computeLuminance() < 0.5;
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.45;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pastBarColor = isDark
        ? const Color(0xFF2B4157)
        : const Color(0xFFE7DFCF);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: largeText ? 124 : 134),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < months.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: largeText ? 2 : 4,
                    ),
                    child: _BarColumn(
                      month: months[i],
                      isCurrent: i == months.length - 1,
                      peak: peak,
                      maxBarHeight: _maxBarHeight,
                      pastBarColor: pastBarColor,
                      palette: palette,
                      format: format,
                      showValueLabel: !largeText && i == months.length - 1,
                      reduceMotion: reduceMotion,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!any)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'Deposits you make will fill these months in.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.month,
    required this.isCurrent,
    required this.peak,
    required this.maxBarHeight,
    required this.pastBarColor,
    required this.palette,
    required this.format,
    required this.showValueLabel,
    required this.reduceMotion,
  });

  final MonthTotal month;
  final bool isCurrent;
  final int peak;
  final double maxBarHeight;
  final Color pastBarColor;
  final Palette palette;
  final String Function(int) format;
  final bool showValueLabel;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final targetHeight = month.total > 0
        ? ((month.total / peak) * maxBarHeight).clamp(8.0, maxBarHeight)
        : 4.0;

    return Semantics(
      label: '${month.label}: ${format(month.total)}',
      child: ExcludeSemantics(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (showValueLabel && month.total > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    format(month.total),
                    maxLines: 1,
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 34),
              child: AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                width: double.infinity,
                height: targetHeight,
                decoration: BoxDecoration(
                  color: isCurrent && month.total > 0
                      ? null
                      : month.total > 0
                      ? pastBarColor
                      : palette.border,
                  gradient: isCurrent && month.total > 0
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFF5B942), Color(0xFFE8930C)],
                        )
                      : null,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                    bottom: Radius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              month.label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isCurrent ? palette.foreground : palette.muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
