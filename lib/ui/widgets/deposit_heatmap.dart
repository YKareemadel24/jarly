/// 14-week daily deposit intensity grid for the Progress tab.
library;

import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';
import '../../domain/domain.dart';

/// Renders a 14-column grid of [HeatmapDay] cells (98 days = 14 × 7),
/// using `palette.success` alpha steps and a highlighted ring for today.
class DepositHeatmap extends StatelessWidget {
  const DepositHeatmap({
    super.key,
    required this.days,
    required this.palette,
    required this.format,
  });

  final List<HeatmapDay> days;
  final Palette palette;
  final String Function(int) format;

  static const int _columns = 14;
  static const double _gap = 4;

  @override
  Widget build(BuildContext context) {
    final isDark = palette.background.computeLuminance() < 0.5;
    final emptyColor = isDark
        ? const Color(0xFF213244)
        : const Color(0xFFEBE4D6);
    final todayRing = isDark
        ? const Color(0xFFF5B942)
        : const Color(0xFFE8930C);

    Color colorForLevel(int level) => switch (level) {
      1 => palette.success.withAlpha(isDark ? 82 : 76),
      2 => palette.success.withAlpha(isDark ? 148 : 140),
      3 => palette.success.withAlpha(isDark ? 220 : 216),
      _ => emptyColor,
    };

    final activeDays = days.where((d) => d.totalMinor > 0).length;
    final rowCount = (days.length + _columns - 1) ~/ _columns;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              'Deposit streak heatmap, last ${days.length} days. $activeDays '
              '${activeDays == 1 ? 'day' : 'days'} with deposits.',
          child: ExcludeSemantics(
            child: Column(
              children: [
                for (var r = 0; r < rowCount; r++) ...[
                  if (r > 0) const SizedBox(height: _gap),
                  Row(
                    children: [
                      for (var c = 0; c < _columns; c++) ...[
                        if (c > 0) const SizedBox(width: _gap),
                        Expanded(
                          child: _cell(
                            index: r * _columns + c,
                            colorForLevel: colorForLevel,
                            todayRing: todayRing,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Less',
              style: TextStyle(
                color: palette.muted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            for (var level = 0; level <= 3; level++) ...[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colorForLevel(level),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              if (level < 3) const SizedBox(width: 3),
            ],
            const SizedBox(width: 6),
            Text(
              'More',
              style: TextStyle(
                color: palette.muted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _cell({
    required int index,
    required Color Function(int) colorForLevel,
    required Color todayRing,
  }) {
    if (index >= days.length) {
      return const AspectRatio(aspectRatio: 1, child: SizedBox.shrink());
    }
    final day = days[index];
    final tooltip = day.totalMinor > 0
        ? '${day.date.month}/${day.date.day}: ${format(day.totalMinor)}'
        : '${day.date.month}/${day.date.day}: No deposits';
    return Tooltip(
      message: tooltip,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: colorForLevel(day.level),
            borderRadius: BorderRadius.circular(3.5),
            border: day.isToday ? Border.all(color: todayRing, width: 2) : null,
          ),
        ),
      ),
    );
  }
}
