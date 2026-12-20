/// Circular medal shelf grid for Progress badges.
library;

import 'package:flutter/material.dart' hide Badge;

import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import '../../services/haptics.dart';
import 'pressable.dart';

IconData _iconForBadge(String id) => switch (id) {
  'first-deposit' => Icons.south_rounded,
  'ten-deposits' => Icons.auto_awesome_rounded,
  'fifty-deposits' => Icons.layers_rounded,
  'hundred-deposits' => Icons.account_balance_rounded,
  'streak-3' => Icons.local_fire_department_rounded,
  'streak-7' => Icons.event_available_rounded,
  'streak-30' => Icons.shield_rounded,
  'saved-100' => Icons.percent_rounded,
  'saved-1000' => Icons.terrain_rounded,
  'first-goal' => Icons.emoji_events_rounded,
  'steady-months' => Icons.calendar_month_rounded,
  _ => Icons.workspace_premium_rounded,
};

/// Displays earned badges as warm gold medals and locked badges as quiet
/// tinted medallions. Tapping any medal shows its description and progress.
class MedalShelf extends StatelessWidget {
  const MedalShelf({super.key, required this.badges, required this.palette});

  final List<Badge> badges;
  final Palette palette;

  @override
  Widget build(BuildContext context) {
    final isDark = palette.background.computeLuminance() < 0.5;
    final lockedFill = isDark
        ? const Color(0xFF213244)
        : const Color(0xFFEBE4D6);

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final columns = constraints.maxWidth >= 310 && textScale <= 1.3
            ? 4
            : constraints.maxWidth >= 220 && textScale <= 1.8
            ? 3
            : 2;
        const gap = 10.0;
        final tileWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: 14,
          children: [
            for (final badge in badges)
              SizedBox(
                width: tileWidth,
                child: _MedalTile(
                  badge: badge,
                  palette: palette,
                  lockedFill: lockedFill,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MedalTile extends StatelessWidget {
  const _MedalTile({
    required this.badge,
    required this.palette,
    required this.lockedFill,
  });

  final Badge badge;
  final Palette palette;
  final Color lockedFill;

  @override
  Widget build(BuildContext context) {
    final clampedValue = badge.value > badge.target
        ? badge.target
        : badge.value;
    final progress = badge.target > 0
        ? (clampedValue / badge.target).clamp(0.0, 1.0)
        : 0.0;

    return Pressable(
      semantics: badge.earned
          ? '${badge.name}, earned. ${badge.description}.'
          : '${badge.name}, locked. ${badge.description}. '
                '$clampedValue of ${badge.target}.',
      onTap: () {
        Haptics.tap();
        _showBadgeDetails(context, badge, clampedValue, progress);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: badge.earned ? null : lockedFill,
              gradient: badge.earned
                  ? const RadialGradient(
                      center: Alignment(-0.32, -0.44),
                      radius: 0.95,
                      colors: [
                        Color(0xFFFFE3A3),
                        Color(0xFFF5B942),
                        Color(0xFFD9830A),
                      ],
                      stops: [0.0, 0.55, 1.0],
                    )
                  : null,
              boxShadow: badge.earned
                  ? const [
                      BoxShadow(
                        color: Color(0x66D9830A),
                        blurRadius: 12,
                        offset: Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              _iconForBadge(badge.id),
              size: 24,
              color: badge.earned
                  ? const Color(0xFF5E3A02)
                  : palette.muted.withAlpha(175),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            badge.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: badge.earned ? palette.foreground : palette.muted,
              fontSize: 11,
              height: 14 / 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  void _showBadgeDetails(
    BuildContext context,
    Badge badge,
    int clampedValue,
    double progress,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: palette.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: badge.earned ? null : lockedFill,
                  gradient: badge.earned
                      ? const RadialGradient(
                          center: Alignment(-0.32, -0.44),
                          radius: 0.95,
                          colors: [
                            Color(0xFFFFE3A3),
                            Color(0xFFF5B942),
                            Color(0xFFD9830A),
                          ],
                          stops: [0.0, 0.55, 1.0],
                        )
                      : null,
                ),
                child: Icon(
                  _iconForBadge(badge.id),
                  size: 32,
                  color: badge.earned ? const Color(0xFF5E3A02) : palette.muted,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                badge.name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                badge.description,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted, fontSize: 14),
              ),
              const SizedBox(height: 16),
              if (badge.earned)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: palette.success.withAlpha(28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check, size: 15, color: palette.success),
                      const SizedBox(width: 6),
                      Text(
                        'Earned',
                        style: TextStyle(
                          color: palette.success,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: palette.border,
                    color: palette.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$clampedValue of ${badge.target}',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
