/// The Home shelf: wordmark, quiet total summary card, collapsible per-jar
/// reminders, and active jars ordered by urgency on wooden shelf planks.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../activity/jar_reminders.dart';
import '../../core/hex_color.dart';
import '../../core/theme/jar_accents.dart';
import '../../core/theme/palette.dart';
import '../../domain/domain.dart';
import '../../state/providers.dart';
import '../../state/savings_controller.dart';
import '../widgets/jar_vessel.dart';
import '../widgets/pressable.dart';
import '../widgets/screen_container.dart';
import '../widgets/shelf_jar_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _remindersExpanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(paletteProvider);
    final savingsAsync = ref.watch(savingsProvider);
    final settings = ref.watch(settingsProvider).value;
    final currency = settings?.currency ?? 'USD';

    return savingsAsync.when(
      loading: () => ScreenContainer(
        child: Center(child: CircularProgressIndicator(color: palette.primary)),
      ),
      error: (error, stack) => _body(palette, SavingsState.initial, currency),
      data: (savings) => _body(palette, savings, currency),
    );
  }

  Widget _body(Palette palette, SavingsState savings, String currency) {
    final now = DateTime.now();
    final active = savings.jars.where((jar) => !jar.isArchived).toList();
    final ordered = shelfOrder(active, now);
    final inProgressCount = active
        .where((jar) => jar.kind == kindHabit || percent(jar) < 100)
        .length;
    final weeklyDeltaValue = weeklyDelta(active, now);
    final format = ref.watch(moneyFormatterProvider);

    if (!savings.ready) {
      return ScreenContainer(
        child: Center(child: CircularProgressIndicator(color: palette.primary)),
      );
    }

    return ScreenContainer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final columns = constraints.maxWidth >= 340 && textScale <= 1.3
              ? 2
              : 1;
          final rowCount = (ordered.length + columns - 1) ~/ columns;
          return ListView.builder(
            itemCount: 1 + rowCount,
            padding: const EdgeInsets.only(top: 14, bottom: 24),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _header(
                  format,
                  palette,
                  savings,
                  active,
                  inProgressCount,
                  weeklyDeltaValue,
                  currency,
                  now,
                );
              }
              final rowIndex = index - 1;
              final start = rowIndex * columns;
              if (columns == 1) {
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: ShelfJarCard(
                    jar: ordered[start],
                    format: format,
                    now: now,
                  ),
                );
              }
              final second = start + 1;
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ShelfJarCard(
                        jar: ordered[start],
                        format: format,
                        now: now,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: second < ordered.length
                          ? ShelfJarCard(
                              jar: ordered[second],
                              format: format,
                              now: now,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _header(
    String Function(int) format,
    Palette palette,
    SavingsState savings,
    List<Jar> active,
    int inProgressCount,
    int weeklyDeltaValue,
    String currency,
    DateTime now,
  ) {
    final hasReminders = active.any((jar) => !isGoalFunded(jar));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(8),
                          ),
                          child: Image.asset(
                            'assets/images/home-logo.png',
                            width: 32,
                            height: 32,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'SAVING JAR',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Give your goals\nsomewhere to grow.',
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 29,
                        height: 34 / 29,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Pressable(
                onTap: () => context.go('/you'),
                semantics: 'Open You',
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Icon(Icons.tune, size: 20, color: palette.foreground),
                ),
              ),
            ],
          ),
        ),

        // Quiet total summary card
        Container(
          margin: const EdgeInsets.only(top: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "YOU'VE SAVED · $currency",
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 12,
                  letterSpacing: 1.15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                label: '${format(savings.total)} saved',
                excludeSemantics: true,
                child: Text(
                  format(savings.total),
                  style: TextStyle(
                    fontFamily: 'Bricolage Grotesque',
                    color: palette.foreground,
                    fontSize: 34,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  Text(
                    active.isNotEmpty
                        ? 'Across ${active.length} active ${active.length == 1 ? 'jar' : 'jars'} ·'
                        : 'A home for every goal that matters',
                    style: TextStyle(color: palette.muted, fontSize: 13.5),
                  ),
                  if (active.isNotEmpty)
                    Text(
                      weeklyDeltaValue > 0
                          ? '+${format(weeklyDeltaValue)} this week'
                          : 'Keep going',
                      style: TextStyle(
                        color: weeklyDeltaValue > 0
                            ? palette.success
                            : palette.muted,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        if (hasReminders)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Semantics(
              expanded: _remindersExpanded,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _remindersExpanded = !_remindersExpanded),
                icon: Icon(
                  _remindersExpanded ? Icons.expand_less : Icons.expand_more,
                ),
                label: const Text('Reminders'),
              ),
            ),
          ),
        if (_remindersExpanded)
          for (final reminder in jarReminders(active, now, currency))
            _reminderCard(palette, reminder),
        // Section header
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  inProgressCount > 0 || active.isEmpty
                      ? 'Your jars'
                      : 'All jars complete',
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 22,
                    fontFamily: 'Bricolage Grotesque',
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Pressable(
                onTap: () => context.push('/jar/new'),
                semantics: 'Create a new jar',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.foreground,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 18, color: palette.background),
                      const SizedBox(width: 5),
                      Text(
                        'New jar',
                        style: TextStyle(
                          color: palette.background,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Empty state
        if (active.isEmpty)
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              children: [
                JarVessel(
                  accent: accentFor('amber', palette),
                  icon: 'star',
                  progress: 0,
                  size: JarVesselSize.medium,
                ),
                const SizedBox(height: 14),
                Text(
                  'Make saving feel real.',
                  style: TextStyle(color: palette.foreground, fontSize: 24),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 275),
                  child: Text(
                    'Create a jar for what matters, then let each small contribution show up.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 13,
                      height: 19 / 13,
                    ),
                  ),
                ),
                const SizedBox(height: 21),
                Pressable(
                  onTap: () => context.push('/jar/new'),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 52),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            'Create your first jar',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFFFFDF9),
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward,
                          size: 18,
                          color: Color(0xFFFFFDF9),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _reminderCard(Palette palette, JarReminderRow reminder) {
    final accent = accentFor(reminder.jar.accent, palette);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Pressable(
        onTap: () => context.push('/jar/${reminder.jar.id}?action=deposit'),
        semantics: 'Add money to ${reminder.title}. ${reminder.detail}',
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: hexAlpha(toRrggbb(palette.primary), '55'),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: hexAlpha(accent, '20'),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.notifications_active,
                  size: 17,
                  color: parseHex(accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reminder.title,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 15,
                        height: 22 / 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reminder.detail,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 13,
                        height: 20 / 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}
