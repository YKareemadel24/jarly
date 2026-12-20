/// Progress: merged Insights + Activity tab with streak summary, closest-goal
/// spotlight, 14-week deposit heatmap, 6-month contribution bars, medal shelf,
/// and filterable day-grouped activity ledger.
library;

import 'package:flutter/material.dart' hide Badge;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../activity/activity_sections.dart';
import '../../core/hex_color.dart';
import '../../core/theme/jar_accents.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import '../../state/providers.dart';
import '../widgets/activity_ledger.dart';
import '../widgets/deposit_heatmap.dart';
import '../widgets/jar_vessel.dart';
import '../widgets/medal_shelf.dart';
import '../widgets/monthly_bars.dart';
import '../widgets/pressable.dart';
import '../widgets/screen_container.dart';

const List<String> _fullMonthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, this.focusActivity = false});

  /// When true (e.g. from the legacy `/activity` route), scrolls to the
  /// recent activity section after the first layout.
  final bool focusActivity;

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

const int _activityRowLimit = 40;

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  final GlobalKey _activityKey = GlobalKey();
  ActivityFilters _filters = const ActivityFilters();
  bool _showAllActivity = false;

  bool get _filtered =>
      _filters.jarId != null ||
      (_filters.direction != null && _filters.direction != 'all') ||
      (_filters.range != null && _filters.range != 'all');

  @override
  void initState() {
    super.initState();
    if (widget.focusActivity) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActivity());
    }
  }

  @override
  void didUpdateWidget(covariant ProgressScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusActivity && !oldWidget.focusActivity) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActivity());
    }
  }

  void _scrollToActivity() {
    final target = _activityKey.currentContext;
    if (target == null || !mounted) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: 0.05,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(paletteProvider);
    final format = ref.watch(moneyFormatterProvider);
    final savings = ref.watch(savingsProvider).value;
    final jars = savings?.jars ?? const <Jar>[];
    final total = savings?.total ?? 0;
    final active = jars.where((jar) => !jar.isArchived).toList();
    final now = DateTime.now();
    final currentMonthName = _fullMonthNames[now.month - 1];
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;

    final completed = active.where((jar) => isGoalFunded(jar)).length;
    Jar? streakJar;
    var streak = 0;
    for (final jar in active) {
      final value = jar.streak ?? 0;
      if (value > streak) {
        streak = value;
        streakJar = jar;
      }
    }
    final streakUnit = streakJar?.kind == kindHabit
        ? habitStreakUnit(habitCadenceOf(streakJar!))
        : 'day';
    final depositCount = active.fold<int>(
      0,
      (count, jar) =>
          count +
          effectiveEntries(jar.entries)
              .where((entry) => entry.direction == directionDeposit)
              .length,
    );

    // Prefer the highest-progress unfinished goal jar for the spotlight.
    // Habit jars have no finish line and funded goals never show "0 to go".
    final goalJars = active
        .where((jar) => jar.kind == kindGoal && jar.target > 0)
        .toList();
    final unfinished = goalJars.where((jar) => percent(jar) < 100).toList();
    final candidates = unfinished.isNotEmpty ? unfinished : goalJars;
    final closest = candidates.fold<Jar?>(
      null,
      (best, jar) => best == null || percent(jar) > percent(best) ? jar : best,
    );

    final heatmapDays = depositHeatmap(active, now);
    final months = monthlyDeposits(active, now);
    final thisMonthTotal = months.isNotEmpty ? months.last.total : 0;
    final anyMonthData = months.any((m) => m.total > 0);
    final badgeList = badges(active, now);
    final earnedCount = badgeList.where((b) => b.earned).length;
    final remainingBadges = badgeList.length - earnedCount;

    final hasActivity = active.any((jar) => jar.entries.isNotEmpty);
    final groups = activitySections(jars, now, _filters);
    final allRows = <_SectionedRow>[];
    for (final group in groups) {
      allRows.add(_SectionedRow.header(group.title));
      for (var index = 0; index < group.data.length; index++) {
        allRows.add(
          _SectionedRow.row(
            group.data[index],
            index,
            index == group.data.length - 1,
          ),
        );
      }
    }
    final truncated = !_showAllActivity && allRows.length > _activityRowLimit;
    final rows = truncated ? allRows.sublist(0, _activityRowLimit) : allRows;

    return ScreenContainer(
      scrollable: true,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'HOW AM I DOING?',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Progress',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: palette.foreground,
                      fontSize: largeText ? 26 : 32,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _quietLine(
                    palette: palette,
                    format: format,
                    streak: streak,
                    streakUnit: streakUnit,
                    thisMonthTotal: thisMonthTotal,
                    monthName: currentMonthName,
                  ),
                  const SizedBox(height: 16),
                  _spotlight(
                    context: context,
                    palette: palette,
                    format: format,
                    closest: closest,
                    now: now,
                  ),
                  const SizedBox(height: 12),
                  _glanceStrip(
                    palette: palette,
                    format: format,
                    total: total,
                    completed: completed,
                    activeCount: active.length,
                    depositCount: depositCount,
                    largeText: largeText,
                  ),
                  const SizedBox(height: 16),
                  _cardBlock(
                    context: context,
                    palette: palette,
                    title: 'Deposit streak',
                    subtitle: 'Last 14 weeks · darker means a bigger day',
                    child: DepositHeatmap(
                      days: heatmapDays,
                      palette: palette,
                      format: format,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _cardBlock(
                    context: context,
                    palette: palette,
                    title: 'Monthly deposits',
                    subtitle: anyMonthData
                        ? '$currentMonthName is still filling'
                        : 'Waiting for your first deposit',
                    child: MonthlyBars(
                      months: months,
                      palette: palette,
                      format: format,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _cardBlock(
                    context: context,
                    palette: palette,
                    title: 'Medal shelf',
                    subtitle: remainingBadges == 0
                        ? 'All $earnedCount earned'
                        : '$earnedCount earned · $remainingBadges still on the horizon',
                    child: MedalShelf(badges: badgeList, palette: palette),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'RECENT ACTIVITY',
                    key: _activityKey,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ActivityFilterBar(
                    filters: _filters,
                    largeText: largeText,
                    jars: jars,
                    filtered: _filtered,
                    palette: palette,
                    onChanged: (next) => setState(() {
                      _filters = next;
                      _showAllActivity = false;
                    }),
                  ),
                ],
              ),
            ),
          ),
          if (groups.isEmpty)
            SliverToBoxAdapter(child: _emptyActivity(palette, hasActivity))
          else
            SliverPadding(
              padding: const EdgeInsets.only(top: 2, bottom: 28),
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final item = rows[index];
                  if (item.isHeader) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 9),
                      child: Text(
                        item.headerTitle!,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                    );
                  }
                  return ActivityGroupCard(
                    row: item.row!,
                    isFirst: item.isFirst,
                    isLast: item.isLast,
                    format: format,
                  );
                },
              ),
            ),
          if (truncated)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: Center(
                  child: Pressable(
                    onTap: () => setState(() => _showAllActivity = true),
                    semantics: 'View all activity',
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.border),
                      ),
                      child: Text(
                        'View all activity',
                        style: TextStyle(
                          color: palette.foreground,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _quietLine({
    required Palette palette,
    required String Function(int) format,
    required int streak,
    required String streakUnit,
    required int thisMonthTotal,
    required String monthName,
  }) {
    final streakLabel = '$streak-$streakUnit streak';
    return Text.rich(
      TextSpan(
        style: TextStyle(
          color: palette.muted,
          fontSize: 14,
          height: 1.4,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        children: [
          TextSpan(
            text: streakLabel,
            style: TextStyle(
              color: palette.foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(text: ' · ${format(thisMonthTotal)} added in $monthName'),
        ],
      ),
    );
  }

  Widget _spotlight({
    required BuildContext context,
    required Palette palette,
    required String Function(int) format,
    required Jar? closest,
    required DateTime now,
  }) {
    if (closest == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: hexAlpha(toRrggbb(palette.primary), '14'),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.lightbulb_outlined,
                size: 20,
                color: palette.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your progress starts small.',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Create a jar on the shelf, then watch your streak and monthly bars fill in.',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final accent = accentFor(closest.accent, palette);
    final progress = percent(closest);
    final remaining = closest.target - closest.balance > 0
        ? closest.target - closest.balance
        : 0;
    final pace = paceProjection(closest, now);
    final isFunded = progress >= 100;
    final paceLine = !isFunded && pace.requiredPerWeekMinor > 0
        ? '${format(pace.requiredPerWeekMinor)}/week keeps it on track.'
        : null;

    return Pressable(
      semantics: isFunded
          ? 'Open funded jar ${closest.name}'
          : 'Closest to full: ${closest.name}, $progress percent, '
                '${format(remaining)} to go',
      onTap: () => context.push('/jar/${closest.id}'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.border),
          boxShadow: [
            BoxShadow(
              color: palette.foreground.withAlpha(14),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            JarVessel(
              accent: accent,
              icon: closest.icon,
              progress: progress,
              size: JarVesselSize.small,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isFunded
                        ? 'Funded: ${closest.name}'
                        : 'Closest to full: ${closest.name}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 13.5,
                        height: 1.4,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      children: isFunded
                          ? [
                              TextSpan(
                                text: '100% funded',
                                style: TextStyle(
                                  color: palette.success,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const TextSpan(
                                text: ' — tap to view or roll over.',
                              ),
                            ]
                          : [
                              TextSpan(text: '$progress% there — '),
                              TextSpan(
                                text: '${format(remaining)} to go',
                                style: TextStyle(
                                  color: palette.success,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (paceLine != null)
                                TextSpan(text: '\n$paceLine'),
                            ],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.muted, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _glanceStrip({
    required Palette palette,
    required String Function(int) format,
    required int total,
    required int completed,
    required int activeCount,
    required int depositCount,
    required bool largeText,
  }) {
    final items = [
      (label: 'Total saved', value: format(total)),
      (label: 'Completed', value: '$completed of $activeCount'),
      (label: 'Deposits', value: '$depositCount'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: largeText
          ? Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                for (final item in items)
                  _glanceStat(palette, item.label, item.value),
              ],
            )
          : Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 28,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: palette.border,
                    ),
                  Expanded(
                    child: _glanceStat(palette, items[i].label, items[i].value),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _glanceStat(Palette palette, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.foreground,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _cardBlock({
    required BuildContext context,
    required Palette palette,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.foreground.withAlpha(12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: TextStyle(color: palette.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _emptyActivity(Palette palette, bool hasActivity) {
    return Container(
      margin: const EdgeInsets.only(top: 14, bottom: 28),
      padding: const EdgeInsets.all(22),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Icon(
            hasActivity ? Icons.filter_list_off : Icons.receipt_long_outlined,
            size: 28,
            color: palette.muted,
          ),
          const SizedBox(height: 10),
          Text(
            hasActivity ? 'No matching activity.' : 'No activity yet.',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            hasActivity
                ? 'Try another filter or reset to see every move.'
                : 'Your deposits and withdrawals will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: 13,
              height: 19 / 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionedRow {
  const _SectionedRow.header(this.headerTitle)
    : row = null,
      isFirst = false,
      isLast = false;
  const _SectionedRow.row(this.row, int index, this.isLast)
    : headerTitle = null,
      isFirst = index == 0;

  bool get isHeader => headerTitle != null;

  final String? headerTitle;
  final ActivityRowData? row;
  final bool isFirst;
  final bool isLast;
}
