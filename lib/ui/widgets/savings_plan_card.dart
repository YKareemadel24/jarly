/// Pace/projection card: weekly requirement, recent pace, estimated finish
/// date, one-tap deposit suggestions, and rollover action when a goal is full.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import '../../state/providers.dart';
import 'pressable.dart';

class SavingsPlanCard extends ConsumerWidget {
  const SavingsPlanCard({
    super.key,
    required this.jar,
    this.onSuggestDeposit,
    this.onRollOver,
  });

  final Jar jar;

  /// Called with an exact minor-unit amount when the user taps a pace or
  /// catch-up suggestion.
  final ValueChanged<int>? onSuggestDeposit;

  /// Called when the user wants to roll a funded jar's balance into another jar.
  final VoidCallback? onRollOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(paletteProvider);
    final format = ref.watch(moneyFormatterProvider);
    final now = DateTime.now();
    final projection = paceProjection(jar, now);
    final entries = effectiveEntries(jar.entries);
    const windowMs = 28 * 86400000;
    var recentTotal = 0;
    final depositDays = <String>{};
    for (final entry in entries) {
      if (entry.direction != directionDeposit) continue;
      final at = parseIso(entry.at);
      final ms = at.millisecondsSinceEpoch;
      if (ms >= now.millisecondsSinceEpoch - windowMs &&
          ms <= now.millisecondsSinceEpoch) {
        recentTotal += entry.amount;
        depositDays.add('${at.year}-${at.month}-${at.day}');
      }
    }
    final recentPace = (recentTotal / 4).round();
    if (jar.kind == kindHabit) {
      final cadence = habitCadenceOf(jar);
      final period = habitPeriodProgress(jar, now);
      final streak = jar.streak ?? 0;
      final periodRemaining = period.targetMinor - period.savedMinor > 0
          ? period.targetMinor - period.savedMinor
          : 0;
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HABIT RHYTHM',
              style: TextStyle(
                color: palette.muted,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                fontSize: 10,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '${format(period.targetMinor)} ${habitCadencePhrase(cadence)}',
              style: TextStyle(
                fontFamily: 'Bricolage Grotesque',
                fontWeight: FontWeight.w700,
                color: palette.foreground,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              periodRemaining > 0
                  ? '${format(period.savedMinor)} saved ${habitPeriodPhrase(cadence)} — ${format(periodRemaining)} to go.'
                  : '${format(period.savedMinor)} saved ${habitPeriodPhrase(cadence)} — this period is covered.',
              style: TextStyle(
                color: palette.muted,
                fontSize: 13,
                height: 19 / 13,
              ),
            ),
            if (periodRemaining > 0) ...[
              const SizedBox(height: 12),
              _tappableMetric(
                palette,
                'Remaining ${habitPeriodPhrase(cadence)}',
                format(periodRemaining),
                null,
                onSuggestDeposit != null
                    ? () => onSuggestDeposit!(periodRemaining)
                    : null,
                onSuggestDeposit != null
                    ? 'Add ${format(periodRemaining)}'
                    : null,
              ),
            ],
            const SizedBox(height: 12),
            _metric(
              palette,
              'Recent deposit pace',
              '${format(recentPace)} / week',
              'Deposits over the past 28 days, averaged over four weeks.',
            ),
            const SizedBox(height: 12),
            _metric(
              palette,
              'Current streak',
              '$streak ${habitStreakUnit(cadence)}${streak == 1 ? '' : 's'}',
              'One deposit in a period keeps it going. Each calendar month allows one free missed period.',
            ),
          ],
        ),
      );
    }
    final funded = projection.status == paceFunded;
    final undated = projection.status == paceNoDeadline;
    final countdown = deadlineCountdown(jar.deadline, now);
    final overdue = countdown == 'Past deadline';
    final dueSoon =
        countdown == '1 day left' ||
        RegExp(r'^[2-6] days left$').hasMatch(countdown ?? '');
    final estimatedDate =
        depositDays.length >= 2 && projection.projectedDate != null
        ? formatDate(parseIso(projection.projectedDate!))
        : null;
    final catchUpMinor =
        projection.status == paceBehind &&
            projection.requiredPerWeekMinor > projection.pacePerWeekMinor
        ? projection.requiredPerWeekMinor - projection.pacePerWeekMinor
        : 0;
    final remaining = jar.target - jar.balance > 0
        ? jar.target - jar.balance
        : 0;

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'SAVINGS PLAN',
                  style: TextStyle(
                    color: palette.muted,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    fontSize: 10,
                  ),
                ),
              ),
              if (projection.status == paceOnTrack ||
                  projection.status == paceBehind)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: projection.status == paceOnTrack
                        ? palette.success.withAlpha(0x26)
                        : palette.warning.withAlpha(0x2E),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    projection.status == paceOnTrack ? 'On track' : 'Behind',
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            funded ? 'Goal funded.' : 'One week at a time.',
            style: TextStyle(
              fontFamily: 'Bricolage Grotesque',
              fontWeight: FontWeight.w700,
              color: palette.foreground,
              fontSize: 19,
            ),
          ),
          const SizedBox(height: 6),
          if (funded) ...[
            Text(
              "You have reached this jar's target.",
              style: TextStyle(
                color: palette.muted,
                fontSize: 13,
                height: 19 / 13,
              ),
            ),
            if (onRollOver != null && jar.balance > 0) ...[
              const SizedBox(height: 12),
              Pressable(
                onTap: onRollOver!,
                semantics: 'Roll balance into another jar',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_horiz,
                        size: 18,
                        color: Color(0xFFFFFDF9),
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Roll into another jar',
                        style: TextStyle(
                          color: Color(0xFFFFFDF9),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ] else ...[
            if (undated)
              Text(
                'Set a target date to calculate a weekly amount and finish estimate.',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 13,
                  height: 19 / 13,
                ),
              )
            else if (overdue)
              Text(
                'Your deadline has passed. Choose a new target date to set a weekly amount.',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 13,
                  height: 19 / 13,
                ),
              )
            else if (countdown == 'Due today' || dueSoon) ...[
              _tappableMetric(
                palette,
                dueSoon ? 'Remaining by deadline' : 'Remaining today',
                format(remaining),
                null,
                remaining > 0 ? () => onSuggestDeposit?.call(remaining) : null,
                onSuggestDeposit != null && remaining > 0
                    ? 'Add ${format(remaining)}'
                    : null,
              ),
            ] else ...[
              _tappableMetric(
                palette,
                'Weekly amount to target',
                '${format(projection.requiredPerWeekMinor)} / week',
                null,
                projection.requiredPerWeekMinor > 0
                    ? () => onSuggestDeposit?.call(
                        projection.requiredPerWeekMinor,
                      )
                    : null,
                onSuggestDeposit != null && projection.requiredPerWeekMinor > 0
                    ? 'Add ${format(projection.requiredPerWeekMinor)}'
                    : null,
              ),
            ],
            if (catchUpMinor > 0 && onSuggestDeposit != null) ...[
              const SizedBox(height: 10),
              Pressable(
                onTap: () => onSuggestDeposit!(catchUpMinor),
                semantics: 'Add ${format(catchUpMinor)} to get back on pace',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: palette.warning.withAlpha(0x24),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.warning.withAlpha(0x55)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'One extra ${format(catchUpMinor)} fixes the pace',
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward,
                        size: 15,
                        color: palette.foreground,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _metric(
              palette,
              'Recent deposit pace',
              '${format(recentPace)} / week',
              'Deposits over the past 28 days, averaged over four weeks.',
            ),
            const SizedBox(height: 12),
            if (!undated)
              if (estimatedDate != null)
                _metric(
                  palette,
                  'Estimated finish',
                  estimatedDate,
                  'Uses the higher of recent deposits and your recurring schedule. Withdrawals can delay this estimate.',
                )
              else
                Text(
                  depositDays.length >= 2
                      ? 'A finish estimate is unavailable at this pace.'
                      : 'Record deposits on two different days within the past 28 days to estimate a finish.',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13,
                    height: 19 / 13,
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _tappableMetric(
    Palette palette,
    String label,
    String amount,
    String? hint,
    VoidCallback? onTap,
    String? actionLabel,
  ) {
    final core = _metric(palette, label, amount, hint);
    if (onTap == null || actionLabel == null) return core;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: core),
        const SizedBox(width: 8),
        Pressable(
          onTap: onTap,
          semantics: actionLabel,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: palette.border),
            ),
            child: Center(
              child: Text(
                actionLabel,
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metric(Palette palette, String label, String amount, String? hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: palette.muted,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          amount,
          style: TextStyle(
            color: palette.foreground,
            fontSize: 21,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              hint,
              style: TextStyle(
                color: palette.muted,
                fontSize: 11,
                height: 15 / 11,
              ),
            ),
          ),
      ],
    );
  }
}
