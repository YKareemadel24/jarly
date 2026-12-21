/// Reusable shelf jar card used on the Home shelf grid. Keeps the vessel/name
/// tap target and the `+ Add` quick-deposit chip as sibling interactive
/// controls so screen readers and keyboards navigate both cleanly.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/hex_color.dart';
import '../../core/theme/jar_accents.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import '../../state/providers.dart';
import 'jar_vessel.dart';
import 'pressable.dart';

class ShelfJarCard extends ConsumerWidget {
  const ShelfJarCard({
    super.key,
    required this.jar,
    required this.format,
    this.now,
  });

  final Jar jar;
  final String Function(int) format;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(paletteProvider);
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    final accent = accentFor(jar.accent, palette);
    final currentNow = now ?? DateTime.now();
    final isHabit = jar.kind == kindHabit;
    final isGam3eya = jar.kind == kindGam3eya;
    final gam3eya = isGam3eya ? gam3eyaStatus(jar, currentNow) : null;
    final cadence = habitCadenceOf(jar);
    final period = isHabit ? habitPeriodProgress(jar, currentNow) : null;
    final progress = isHabit ? period!.percent : percent(jar);
    final funded = isGoalFunded(jar);
    final tag = funded || isHabit ? null : shelfTag(jar, currentNow);
    final isHabitStreak = isHabit && (jar.streak ?? 0) > 0;
    final deadline = isHabit || isGam3eya || jar.deadline == null
        ? null
        : parseDeadline(jar.deadline!);
    final daysLeft = deadline == null || progress >= 100
        ? -1
        : calendarDayNumber(deadline) - calendarDayNumber(currentNow);
    final pacing = switch (daysLeft) {
      0 => '${format(jar.target - jar.balance)} remaining today',
      > 0 && < 7 =>
        '${format(jar.target - jar.balance)} by ${formatDate(deadline!)}',
      >= 7 =>
        '${format(paceProjection(jar, currentNow).requiredPerWeekMinor)}/week by ${formatDate(deadline!)}',
      _ => null,
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _tagPill(
                    palette,
                    funded,
                    tag,
                    currentNow,
                    isHabit: isHabit,
                    gam3eya: gam3eya,
                    accent: accent,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Pressable(
                onTap: () => context.push('/jar/${jar.id}?action=deposit'),
                semantics: 'Add money to ${jar.name}',
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: hexAlpha(accent, '1F'),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(
                    child: Text(
                      '+ Add',
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Pressable(
            onTap: () => context.push('/jar/${jar.id}'),
            onLongPress: () => context.push('/jar/${jar.id}?action=deposit'),
            longPressDelay: const Duration(milliseconds: 320),
            semantics: isHabit
                ? '${jar.name}. Habit jar, ${jar.streak ?? 0} ${habitStreakUnit(cadence)} streak, '
                      '${format(jar.balance)} saved.'
                : gam3eya != null
                ? '${jar.name}. Gam3eya turn ${gam3eya.config.yourTurn} of '
                      '${gam3eya.config.memberCount}. '
                      '${gam3eya.missedRounds > 0 ? '${gam3eya.missedRounds} missed. ' : ''}'
                      '${format(jar.balance)} saved of ${format(jar.target)}.'
                : '${jar.name}. $progress% complete. ${format(jar.balance)} saved of ${format(jar.target)}.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: JarVessel(
                    accent: accent,
                    icon: jar.icon,
                    progress: isHabit
                        ? period!.fillPercent
                        : visualFillPercent(jar),
                    size: JarVesselSize.medium,
                    showMilestones: !isHabit,
                  ),
                ),
                Container(
                  height: 9,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isDark
                          ? const [Color(0xFF4A3520), Color(0xFF33240F)]
                          : const [Color(0xFFC89B6A), Color(0xFFA97C4C)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isDark
                            ? const Color(0x66000000)
                            : const Color(0x28503C1E),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        jar.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Bricolage Grotesque',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          height: 1.2,
                          color: palette.foreground,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$progress%',
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  isHabit
                      ? '${format(jar.balance)} saved'
                      : '${format(jar.balance)} of ${format(jar.target)}',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (isHabit) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${format(period!.savedMinor)} of ${format(jar.target)} ${habitPeriodPhrase(cadence)}',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else if (gam3eya != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    gam3eya.missedRounds > 0
                        ? '${gam3eya.missedRounds} missed · ${format(gam3eya.catchUpMinor)} due'
                        : 'Turn ${gam3eya.config.yourTurn}/${gam3eya.config.memberCount} · Payout ${DateFormat.yMMM().format(gam3eya.payoutDate)}',
                    style: TextStyle(
                      color: gam3eya.missedRounds > 0
                          ? palette.error
                          : palette.muted,
                      fontSize: 12,
                      fontWeight: gam3eya.missedRounds > 0
                          ? FontWeight.w700
                          : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else if (pacing != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    pacing,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (isHabitStreak) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${jar.streak}-${habitStreakUnit(cadence)} streak',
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
        ],
      ),
    );
  }

  Widget _tagPill(
    Palette palette,
    bool funded,
    ShelfTag? tag,
    DateTime now, {
    required bool isHabit,
    required Gam3eyaStatus? gam3eya,
    required String accent,
  }) {
    final String label;
    final Color bg;
    if (isHabit) {
      label = 'Habit';
      bg = hexAlpha(accent, '1F');
    } else if (funded) {
      label = 'Done';
      bg = palette.success.withAlpha(0x2B);
    } else if (gam3eya != null && gam3eya.missedRounds > 0) {
      label = 'Missed';
      bg = palette.error.withAlpha(0x2B);
    } else if (tag == null) {
      return const SizedBox.shrink();
    } else if (tag.kind == shelfOverdue) {
      label = 'Overdue';
      bg = palette.warning.withAlpha(0x3D);
    } else if (tag.kind == shelfDue) {
      final at = tag.at;
      final delta = at == null
          ? 0
          : calendarDayNumber(at) - calendarDayNumber(now);
      label = switch (delta) {
        <= 0 => 'Due today',
        1 => 'Due tomorrow',
        _ => 'Due ${DateFormat.E().format(at!)}',
      };
      bg = palette.warning.withAlpha(0x2E);
    } else {
      label = 'Behind';
      bg = palette.warning.withAlpha(0x1F);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: palette.foreground,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
