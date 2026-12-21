/// Detail card for a Gam3eya rotating savings jar: turn tracker, payout date
/// countdown, and missed-instalment catch-up action.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/hex_color.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import 'pressable.dart';

class Gam3eyaCard extends StatelessWidget {
  const Gam3eyaCard({
    super.key,
    required this.jar,
    required this.status,
    required this.accent,
    required this.palette,
    required this.format,
    required this.onCatchUp,
  });

  final Jar jar;
  final Gam3eyaStatus status;
  final String accent;
  final Palette palette;
  final String Function(int) format;
  final ValueChanged<int> onCatchUp;

  @override
  Widget build(BuildContext context) {
    final config = status.config;
    final accentColor = parseHex(accent);
    final payoutFormatted = DateFormat.yMMMd().format(status.payoutDate);
    final cadenceWord = switch (config.cadence) {
      'weekly' => 'week',
      'biweekly' => '2 weeks',
      _ => 'month',
    };
    final payoutLine = status.isYourTurnToday
        ? 'Your payout turn is today!'
        : status.isYourTurnPassed
        ? 'Payout turn passed ($payoutFormatted)'
        : 'Payout in ${status.daysUntilPayout} '
              '${status.daysUntilPayout == 1 ? 'day' : 'days'} ($payoutFormatted)';

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: status.missedRounds > 0
              ? hexAlpha(toRrggbb(palette.error), '80')
              : palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: hexAlpha(accent, '24'),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.groups_rounded,
                  size: 19,
                  color: palette.foreground,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TURN ${config.yourTurn} OF ${config.memberCount}',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 10,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${format(config.instalmentAmount)} / $cadenceWord · Pool ${format(status.totalPoolMinor)}',
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _TurnTrack(
            memberCount: config.memberCount,
            paidRounds: status.paidRounds,
            yourTurn: config.yourTurn,
            accentColor: accentColor,
            palette: palette,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                status.isYourTurnToday
                    ? Icons.celebration_rounded
                    : Icons.event_rounded,
                size: 15,
                color: status.isYourTurnToday ? palette.success : palette.muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  payoutLine,
                  style: TextStyle(
                    color: status.isYourTurnToday
                        ? palette.success
                        : palette.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            status.isComplete
                ? 'All ${config.memberCount} instalments paid.'
                : '${status.paidRounds} of ${config.memberCount} instalments covered'
                      '${status.nextDueDate != null ? ' · next due ${DateFormat.MMMd().format(status.nextDueDate!)}' : ''}.',
            style: TextStyle(
              color: palette.muted,
              fontSize: 12.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (status.missedRounds > 0) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: hexAlpha(toRrggbb(palette.error), '16'),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: hexAlpha(toRrggbb(palette.error), '44'),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: palette.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${status.missedRounds} missed '
                          '${status.missedRounds == 1 ? 'instalment' : 'instalments'} '
                          '(${format(status.catchUpMinor)} behind)',
                          style: TextStyle(
                            color: palette.error,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Pressable(
                    semantics:
                        'Catch up ${format(status.catchUpMinor)} on ${jar.name}',
                    onTap: () => onCatchUp(status.catchUpMinor),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Catch up ${format(status.catchUpMinor)}',
                        style: TextStyle(
                          color: palette.background,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TurnTrack extends StatelessWidget {
  const _TurnTrack({
    required this.memberCount,
    required this.paidRounds,
    required this.yourTurn,
    required this.accentColor,
    required this.palette,
  });

  final int memberCount;
  final int paidRounds;
  final int yourTurn;
  final Color accentColor;
  final Palette palette;

  @override
  Widget build(BuildContext context) {
    final segments = memberCount.clamp(2, 24);
    final scaledPaid = ((paidRounds / memberCount) * segments).round();
    final scaledTurn = (((yourTurn - 1) / memberCount) * segments)
        .floor()
        .clamp(0, segments - 1);

    return Semantics(
      label:
          '$paidRounds of $memberCount instalments paid. Your payout turn is '
          'number $yourTurn.',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < segments; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: i == scaledTurn ? 12 : 7,
                  decoration: BoxDecoration(
                    color: i < scaledPaid
                        ? accentColor
                        : i == scaledTurn
                        ? palette.warning
                        : palette.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
