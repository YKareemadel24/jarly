/// Reusable filter chips and day-grouped transaction rows extracted from the
/// former Activity tab for the merged Progress screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../activity/activity_sections.dart';
import '../../core/hex_color.dart';
import '../../core/theme/jar_accents.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import '../../services/haptics.dart';
import '../../state/providers.dart';
import 'pressable.dart';

/// Compact horizontal pill filter bar for jar, direction, and date range.
/// Wraps gracefully when text scale exceeds 1.3x.
class ActivityFilterBar extends StatelessWidget {
  const ActivityFilterBar({
    super.key,
    required this.filters,
    required this.largeText,
    required this.jars,
    required this.filtered,
    required this.palette,
    required this.onChanged,
  });

  final ActivityFilters filters;
  final bool largeText;
  final List<Jar> jars;
  final bool filtered;
  final Palette palette;
  final ValueChanged<ActivityFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final chips = [
      _chip(
        context,
        title: 'Jar',
        options: {
          null: 'All jars',
          for (final jar in jars)
            if (!jar.isArchived) jar.id: jar.name,
          if (filters.jarId != null &&
              !jars.any((jar) => !jar.isArchived && jar.id == filters.jarId))
            filters.jarId: 'Unavailable jar',
        },
        current: filters.jarId,
        onSelected: (value) => onChanged(
          ActivityFilters(
            jarId: value,
            direction: filters.direction,
            range: filters.range,
          ),
        ),
      ),
      _chip(
        context,
        title: 'Type',
        options: const {
          null: 'All types',
          directionDeposit: 'Deposits',
          directionWithdrawal: 'Withdrawals',
        },
        current: filters.direction,
        onSelected: (value) => onChanged(
          ActivityFilters(
            jarId: filters.jarId,
            direction: value,
            range: filters.range,
          ),
        ),
      ),
      _chip(
        context,
        title: 'Date range',
        options: const {
          null: 'All time',
          '7days': '7 days',
          '30days': '30 days',
        },
        current: filters.range,
        onSelected: (value) => onChanged(
          ActivityFilters(
            jarId: filters.jarId,
            direction: filters.direction,
            range: value,
          ),
        ),
      ),
    ];
    final reset = TextButton(
      style: TextButton.styleFrom(
        foregroundColor: palette.foreground,
        minimumSize: const Size(48, 48),
      ),
      onPressed: () => onChanged(const ActivityFilters()),
      child: const Text('Reset', semanticsLabel: 'Reset activity filters'),
    );
    if (largeText) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [...chips, if (filtered) reset],
      );
    }
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 8, children: chips),
          ),
        ),
        if (filtered) reset,
      ],
    );
  }

  Widget _chip(
    BuildContext context, {
    required String title,
    required Map<String?, String> options,
    required String? current,
    required ValueChanged<String?> onSelected,
  }) {
    final label = options[current] ?? options[null]!;
    return Pressable(
      semantics: '$title: $label',
      onTap: () async {
        Haptics.tap();
        final result = await showModalBottomSheet<(String?,)>(
          context: context,
          useRootNavigator: true,
          useSafeArea: true,
          isScrollControlled: true,
          backgroundColor: palette.surface,
          showDragHandle: true,
          builder: (context) => SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .65,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final option in options.entries)
                          ListTile(
                            title: Text(option.value),
                            selected: option.key == current,
                            selectedColor: palette.foreground,
                            trailing: option.key == current
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () =>
                                Navigator.of(context).pop((option.key,)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        if (context.mounted && result != null) onSelected(result.$1);
      },
      child: Container(
        constraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 48,
          maxWidth: 192,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: current == null
              ? palette.surface
              : Color.alphaBlend(
                  palette.primary.withAlpha(24),
                  palette.surface,
                ),
          border: Border.all(
            color: current == null ? palette.border : palette.primary,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down, color: palette.foreground, size: 18),
          ],
        ),
      ),
    );
  }
}

/// One transaction row inside a rounded day-grouped ledger card.
class ActivityGroupCard extends ConsumerWidget {
  const ActivityGroupCard({
    super.key,
    required this.row,
    required this.isFirst,
    required this.isLast,
    required this.format,
  });

  final ActivityRowData row;
  final bool isFirst;
  final bool isLast;
  final String Function(int) format;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(paletteProvider);
    final accent = accentFor(row.jar.accent, palette);
    final isDeposit = row.entry.direction == directionDeposit;
    final movement = isDeposit
        ? (row.entry.source == sourceRecurring
              ? 'Scheduled deposit'
              : 'Money added')
        : 'Money withdrawn';
    final title = row.entry.undoOf != null ? 'Undo · $movement' : movement;
    final amountLabel = '${isDeposit ? '+' : '−'}${format(row.entry.amount)}';
    final corrected = row.entry.revisions?.isNotEmpty ?? false;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          left: BorderSide(color: palette.border),
          right: BorderSide(color: palette.border),
          top: isFirst ? BorderSide(color: palette.border) : BorderSide.none,
          bottom: isLast ? BorderSide(color: palette.border) : BorderSide.none,
        ),
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(21) : Radius.zero,
          bottom: isLast ? const Radius.circular(21) : Radius.zero,
        ),
      ),
      child: Column(
        children: [
          Semantics(
            label:
                '$title ${isDeposit ? 'into' : 'from'} ${row.jar.name}. '
                '$amountLabel.${corrected ? ' Corrected.' : ''}',
            child: Container(
              constraints: const BoxConstraints(minHeight: 65),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: isDeposit
                          ? hexAlpha(accent, '1D')
                          : hexAlpha(toRrggbb(palette.error), '17'),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      isDeposit ? Icons.south : Icons.north,
                      size: 18,
                      color: isDeposit ? parseHex(accent) : palette.error,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.jar.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$title${corrected ? ' · Corrected' : ''}'
                          '${row.entry.note != null && row.entry.note!.isNotEmpty ? ' · ${row.entry.note}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: palette.muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 11),
                  Text(
                    amountLabel,
                    style: TextStyle(
                      color: isDeposit ? parseHex(accent) : palette.error,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!isLast)
            Container(
              height: 0.5,
              margin: const EdgeInsets.only(left: 50),
              color: palette.border,
            ),
        ],
      ),
    );
  }
}
