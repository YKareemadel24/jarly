/// Phase 4 coverage: 3-step create flow, habit cadence streaks, period
/// progress, backward-compatible JSON, and habit detail visuals.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarly/app.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/savings_storage.dart';
import 'package:jarly/domain/domain.dart';
import 'package:jarly/state/providers.dart';
import 'package:jarly/state/savings_controller.dart';
import 'package:jarly/state/settings_controller.dart';
import 'package:jarly/ui/router.dart';
import 'package:jarly/ui/screens/new_jar_screen.dart';
import 'package:jarly/ui/widgets/jar_vessel.dart';

import 'helpers.dart';

class _Settings extends SettingsController {
  @override
  Future<SettingsState> build() async =>
      SettingsState.initial.copyWith(ready: true);
}

Entry _deposit(String at, {int amount = 1000, String? id}) => Entry(
  id: id ?? 'd-$at-$amount',
  amount: amount,
  direction: directionDeposit,
  source: sourceManual,
  at: at,
);

Entry _withdrawal(String at, {int amount = 1000, String? id, String? undoOf}) =>
    Entry(
      id: id ?? 'w-$at-$amount',
      amount: amount,
      direction: directionWithdrawal,
      source: sourceManual,
      at: at,
      undoOf: undoOf,
    );

String _localIso(DateTime value) => toIso(value);

class _WizardHarness {
  _WizardHarness(this.storage, this.router);
  final MemoryStorage storage;
  final GoRouter router;
}

Future<_WizardHarness> _mountWizard(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final storage = MemoryStorage();
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWith((ref) async => storage),
      settingsProvider.overrideWith(_Settings.new),
    ],
  );
  addTearDown(container.dispose);
  await container.read(savingsProvider.future);
  await container.read(settingsProvider.future);
  final router = GoRouter(
    initialLocation: '/new',
    routes: [
      GoRoute(
        path: '/new',
        builder: (context, state) =>
            const Scaffold(body: SizedBox.expand(child: NewJarScreen())),
      ),
      GoRoute(
        path: '/jar/:id',
        builder: (context, state) => const Scaffold(body: Text('Created jar')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return _WizardHarness(storage, router);
}

Future<void> _tapVisible(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _mountApp(
  WidgetTester tester, {
  required List<Jar> jars,
  String route = '/',
}) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final storage = MemoryStorage({jarsKey: serializeJars(jars)});
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWith((ref) async => storage),
      settingsProvider.overrideWith(_Settings.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const JarlyApp()),
  );
  await tester.pumpAndSettle();
  if (route != '/') {
    container.read(routerProvider).go(route);
    await tester.pumpAndSettle();
  }
}

void main() {
  group('templates', () {
    test('offers goal and habit starter templates', () {
      expect(goalTemplates.map((t) => t.name), [
        'Emergency fund',
        'Travel',
        'New phone',
        'Gam3eya',
        'Ramadan',
        'Eid',
      ]);
      expect(habitTemplates.map((t) => t.name), [
        'Spare change',
        'Coffee money',
        'Round-ups',
        'Future me',
      ]);
      for (final template in [...goalTemplates, ...habitTemplates]) {
        expect(accents, contains(template.accent));
        expect(template.icon, isNotEmpty);
      }
      expect(
        goalTemplates.every(
          (t) =>
              t.name == 'Gam3eya' ? t.kind == kindGam3eya : t.kind == kindGoal,
        ),
        isTrue,
      );
      expect(habitTemplates.every((t) => t.kind == kindHabit), isTrue);
    });
  });

  group('habitStreak', () {
    test('daily credits one period per day and ignores double deposits', () {
      final entries = [
        _deposit(_localIso(DateTime(2026, 1, 5, 8)), id: 'a'),
        _deposit(_localIso(DateTime(2026, 1, 5, 20)), id: 'b'),
      ];
      expect(habitStreak(entries, 'daily'), 1);
    });

    test('daily allows one free missed period per calendar month', () {
      final three = [
        _deposit(_localIso(DateTime(2026, 1, 1, 9)), id: 'a'),
        _deposit(_localIso(DateTime(2026, 1, 2, 9)), id: 'b'),
        _deposit(_localIso(DateTime(2026, 1, 4, 9)), id: 'c'),
      ];
      expect(habitStreak(three, 'daily'), 3);

      final twoMisses = [
        _deposit(_localIso(DateTime(2026, 1, 1, 9)), id: 'a'),
        _deposit(_localIso(DateTime(2026, 1, 2, 9)), id: 'b'),
        _deposit(_localIso(DateTime(2026, 1, 5, 9)), id: 'c'),
      ];
      expect(habitStreak(twoMisses, 'daily'), 1);
    });

    test('weekly credits one period per week and consecutive weeks stack', () {
      final sameWeek = [
        _deposit(_localIso(DateTime(2026, 1, 5, 9)), id: 'mon'),
        _deposit(_localIso(DateTime(2026, 1, 7, 9)), id: 'wed'),
      ];
      expect(habitStreak(sameWeek, 'weekly'), 1);

      final twoWeeks = [
        _deposit(_localIso(DateTime(2025, 12, 29, 9)), id: 'prev'),
        _deposit(_localIso(DateTime(2026, 1, 5, 9)), id: 'mon'),
        _deposit(_localIso(DateTime(2026, 1, 7, 9)), id: 'wed'),
      ];
      expect(habitStreak(twoWeeks, 'weekly'), 2);
    });

    test('biweekly groups two weeks per period', () {
      final entries = [
        _deposit(_localIso(DateTime(2026, 1, 5, 9)), id: 'p0'),
        _deposit(_localIso(DateTime(2026, 1, 19, 9)), id: 'p1'),
        _deposit(_localIso(DateTime(2026, 1, 20, 9)), id: 'p1b'),
        _deposit(_localIso(DateTime(2026, 2, 2, 9)), id: 'p2'),
      ];
      expect(habitStreak(entries, 'biweekly'), 3);

      final missed = [
        _deposit(_localIso(DateTime(2026, 1, 5, 9)), id: 'p0'),
        _deposit(_localIso(DateTime(2026, 2, 2, 9)), id: 'p2'),
      ];
      // Missing Jan 19 period is the one free miss for January.
      expect(habitStreak(missed, 'biweekly'), 2);
    });

    test(
      'monthly credits one period per month and breaks on repeated misses',
      () {
        final sameMonth = [
          _deposit(_localIso(DateTime(2026, 1, 10, 9)), id: 'jan1'),
          _deposit(_localIso(DateTime(2026, 1, 20, 9)), id: 'jan2'),
          _deposit(_localIso(DateTime(2026, 2, 5, 9)), id: 'feb'),
        ];
        expect(habitStreak(sameMonth, 'monthly'), 2);

        final oneGap = [
          _deposit(_localIso(DateTime(2026, 1, 10, 9)), id: 'jan'),
          _deposit(_localIso(DateTime(2026, 3, 5, 9)), id: 'mar'),
        ];
        expect(habitStreak(oneGap, 'monthly'), 2);

        final twoGaps = [
          _deposit(_localIso(DateTime(2026, 1, 10, 9)), id: 'jan'),
          _deposit(_localIso(DateTime(2026, 4, 5, 9)), id: 'apr'),
        ];
        expect(habitStreak(twoGaps, 'monthly'), 1);
      },
    );

    test('ignores undone entries and withdrawals', () {
      final entries = [
        _deposit(_localIso(DateTime(2026, 1, 3, 9)), id: 'c'),
        _withdrawal(
          _localIso(DateTime(2026, 1, 3, 10)),
          id: 'undo-b',
          undoOf: 'b',
        ),
        _deposit(_localIso(DateTime(2026, 1, 2, 9)), id: 'b'),
        _withdrawal(_localIso(DateTime(2026, 1, 2, 11)), id: 'withdraw'),
        _deposit(_localIso(DateTime(2026, 1, 1, 9)), id: 'a'),
      ];
      // Jan 2's deposit was undone, leaving Jan 1 and Jan 3 with one grace miss.
      expect(habitStreak(entries, 'daily'), 2);
    });
  });

  group('habit period progress', () {
    final now = DateTime(2026, 1, 7, 12);

    test('weekly sums only deposits inside the current Monday-Sunday week', () {
      final habit = jar(
        kind: kindHabit,
        habitCadence: 'weekly',
        target: 1000,
        balance: 5000,
        entries: [
          _deposit(_localIso(DateTime(2026, 1, 4, 23)), amount: 900, id: 'old'),
          _deposit(_localIso(DateTime(2026, 1, 5, 8)), amount: 300, id: 'mon'),
          _deposit(_localIso(DateTime(2026, 1, 7, 9)), amount: 200, id: 'wed'),
          _deposit(
            _localIso(DateTime(2026, 1, 7, 10)),
            amount: 500,
            id: 'undone',
          ),
          _withdrawal(
            _localIso(DateTime(2026, 1, 7, 11)),
            amount: 500,
            id: 'undo',
            undoOf: 'undone',
          ),
        ],
      );
      final period = habitPeriodProgress(habit, now);
      expect(period.cadence, 'weekly');
      expect(period.start, DateTime(2026, 1, 5));
      expect(period.end, DateTime(2026, 1, 12));
      expect(period.savedMinor, 500);
      expect(period.targetMinor, 1000);
      expect(period.percent, 50);
      expect(period.fillPercent, 50);
    });

    test(
      'daily caps visual fill at 100% and reaches 100% only when covered',
      () {
        final empty = jar(
          kind: kindHabit,
          habitCadence: 'daily',
          target: 1000,
          balance: 50000,
          entries: [_deposit(_localIso(DateTime(2026, 1, 6, 9)))],
        );
        expect(habitPeriodProgress(empty, now).percent, 0);
        expect(habitPeriodProgress(empty, now).fillPercent, 0);

        final covered = jar(
          kind: kindHabit,
          habitCadence: 'daily',
          target: 1000,
          balance: 50000,
          entries: [
            _deposit(_localIso(DateTime(2026, 1, 7, 9)), amount: 800),
            _deposit(_localIso(DateTime(2026, 1, 7, 10)), amount: 400),
          ],
        );
        final period = habitPeriodProgress(covered, now);
        expect(period.savedMinor, 1200);
        expect(period.percent, 100);
        expect(period.fillPercent, 100);
      },
    );

    test('monthly and biweekly periods follow their calendar buckets', () {
      final monthly = jar(
        kind: kindHabit,
        habitCadence: 'monthly',
        target: 1000,
        entries: [
          _deposit(_localIso(DateTime(2026, 1, 1, 8)), amount: 400, id: 'jan'),
          _deposit(_localIso(DateTime(2026, 2, 1, 8)), amount: 900, id: 'feb'),
        ],
      );
      final month = habitPeriodProgress(monthly, DateTime(2026, 1, 20));
      expect(month.start, DateTime(2026, 1, 1));
      expect(month.end, DateTime(2026, 2, 1));
      expect(month.savedMinor, 400);

      final biweekly = jar(
        kind: kindHabit,
        habitCadence: 'biweekly',
        target: 1000,
        createdAt: _localIso(DateTime(2026, 1, 5, 9)),
        entries: [
          _deposit(_localIso(DateTime(2026, 1, 18, 9)), amount: 300, id: 'p0'),
          _deposit(_localIso(DateTime(2026, 1, 20, 9)), amount: 700, id: 'p1'),
        ],
      );
      final twoWeeks = habitPeriodProgress(biweekly, DateTime(2026, 1, 20, 9));
      expect(twoWeeks.start, DateTime(2026, 1, 19));
      expect(twoWeeks.end, DateTime(2026, 2, 2));
      expect(twoWeeks.savedMinor, 700);
    });

    test('percent and fill use the period, never a fake lifetime goal', () {
      final habit = jar(
        kind: kindHabit,
        habitCadence: 'weekly',
        target: 1000,
        balance: 500000,
        entries: [_deposit(_localIso(DateTime(2026, 1, 7, 9)), amount: 500)],
      );
      expect(percent(habit, now), 50);
      expect(visualFillPercent(habit, now), 50);
      expect(isGoalFunded(habit), isFalse);
    });

    test('applyEntry never awards milestones to habit jars', () {
      final result = applyEntry(
        jar(kind: kindHabit, habitCadence: 'weekly'),
        1000,
        directionDeposit,
        now: DateTime(2026, 1, 7, 9),
      );
      expect(result!.reached, isEmpty);
      expect(result.jar.milestonesHit, isEmpty);
      expect(result.jar.streak, 1);
    });
  });

  group('backward-compatible habit JSON', () {
    test('legacy jars without habitCadence default to daily', () {
      final raw = jar(kind: kindHabit, target: 1000).toJson()
        ..remove('habitCadence');
      final parsed = Jar.fromJson(raw);
      expect(parsed.habitCadence, isNull);
      expect(habitCadenceOf(parsed), 'daily');

      final normalised = normaliseJar(raw);
      expect(normalised.habitCadence, isNull);
      expect(habitCadenceOf(normalised), 'daily');
    });

    test(
      'valid cadence round-trips while invalid values fall back to null',
      () {
        final weekly = jar(
          kind: kindHabit,
          habitCadence: 'weekly',
          target: 500,
        );
        expect(Jar.fromJson(weekly.toJson()).habitCadence, 'weekly');
        expect(normaliseJar(weekly.toJson()).habitCadence, 'weekly');

        final invalid = {...weekly.toJson(), 'habitCadence': 'yearly'};
        expect(Jar.fromJson(invalid).habitCadence, isNull);
        expect(normaliseJar(invalid).habitCadence, isNull);
      },
    );

    test(
      'local storage preserves cadence and rejects invalid cadence',
      () async {
        final storage = MemoryStorage({
          jarsKey: serializeJars([
            jar(id: 'weekly', kind: kindHabit, habitCadence: 'weekly'),
          ]),
        });
        final loaded = (await loadPersistedJars(storage)).jars.single;
        expect(loaded.habitCadence, 'weekly');

        final invalidStorage = MemoryStorage({
          jarsKey: serializeJars([
            jar(id: 'weekly', kind: kindHabit, habitCadence: 'weekly'),
          ]).replaceFirst('"habitCadence":"weekly"', '"habitCadence":"never"'),
        });
        final loadedInvalid = await loadPersistedJars(invalidStorage);
        expect(loadedInvalid.writable, isTrue);
        expect(loadedInvalid.jars.single.habitCadence, isNull);
        expect(habitCadenceOf(loadedInvalid.jars.single), 'daily');
      },
    );
  });

  group('3-step create flow', () {
    testWidgets(
      'creates a goal with template, exact cents and preset deadline',
      (tester) async {
        final harness = await _mountWizard(tester);
        expect(find.text('WHAT KIND OF JAR?'), findsOneWidget);
        for (final name in [
          'Emergency fund',
          'Travel',
          'New phone',
          'Gam3eya',
          'Ramadan',
          'Eid',
        ]) {
          expect(find.bySemanticsLabel('Use $name template'), findsOneWidget);
        }
        expect(find.text('CHOOSE AN EMOJI'), findsOneWidget);
        expect(find.text('CHOOSE A JAR COLOUR'), findsOneWidget);

        await _tapVisible(tester, 'Travel');
        await _tapVisible(tester, 'Continue');
        expect(find.text('TARGET AMOUNT'), findsOneWidget);

        await tester.enterText(find.byType(TextField).first, '123.45');
        await tester.pump();
        expect(find.text(r'$123.45 is your target.'), findsOneWidget);

        await _tapVisible(tester, 'Continue');
        expect(find.text('DEADLINE PRESETS'), findsOneWidget);
        expect(find.text('CUSTOM DATE OR MONTH-YEAR'), findsOneWidget);
        await _tapVisible(tester, '6 months');
        await _tapVisible(tester, 'Put it on the shelf');

        expect(find.text('Created jar'), findsOneWidget);
        final saved = (await loadPersistedJars(harness.storage)).jars.single;
        expect(saved.name, 'Travel');
        expect(saved.kind, kindGoal);
        expect(saved.habitCadence, isNull);
        expect(saved.target, 12345);
        expect(saved.deadline, matches(RegExp(r'^[A-Z][a-z]+ \d{4}$')));
      },
    );

    testWidgets('creates a weekly/monthly habit in 3 steps with no deadline', (
      tester,
    ) async {
      final harness = await _mountWizard(tester);

      await _tapVisible(tester, 'Habit');
      expect(find.bySemanticsLabel('Use Gam3eya template'), findsNothing);
      for (final name in [
        'Spare change',
        'Coffee money',
        'Round-ups',
        'Future me',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      await _tapVisible(tester, 'Coffee money');
      await _tapVisible(tester, 'Continue');
      expect(find.text('PER-PERIOD AMOUNT'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '50');
      await tester.pump();
      expect(find.text(r'$50.00 every week'), findsWidgets);
      expect(find.textContaining(r'$2,600.00 a year'), findsOneWidget);

      await _tapVisible(tester, 'Continue');
      expect(find.text('CADENCE'), findsOneWidget);
      for (final label in ['Daily', 'Weekly', 'Every 2 weeks', 'Monthly']) {
        expect(find.text(label), findsOneWidget);
      }
      await _tapVisible(tester, 'Monthly');
      expect(find.text('Start the habit'), findsOneWidget);
      await _tapVisible(tester, 'Start the habit');

      expect(find.text('Created jar'), findsOneWidget);
      final saved = (await loadPersistedJars(harness.storage)).jars.single;
      expect(saved.name, 'Coffee money');
      expect(saved.kind, kindHabit);
      expect(saved.habitCadence, 'monthly');
      expect(saved.target, 5000);
      expect(saved.deadline, isNull);
      expect(saved.streak, 0);
    });
  });

  group('habit edits and progress copy', () {
    test('editing cadence recomputes the habit streak from history', () async {
      final storage = MemoryStorage({
        jarsKey: serializeJars([
          jar(
            id: 'h',
            kind: kindHabit,
            habitCadence: 'daily',
            target: 1000,
            balance: 2000,
            streak: 2,
            entries: [
              _deposit(_localIso(DateTime(2026, 1, 6, 9)), id: 'b'),
              _deposit(_localIso(DateTime(2026, 1, 5, 9)), id: 'a'),
            ],
          ),
        ]),
      });
      final container = ProviderContainer(
        overrides: [storageProvider.overrideWith((ref) async => storage)],
      );
      addTearDown(container.dispose);
      await container.read(savingsProvider.future);
      expect(container.read(savingsProvider).value!.jars.single.streak, 2);
      await container
          .read(savingsProvider.notifier)
          .editJar(
            'h',
            const JarEdit(kind: kindHabit, habitCadence: 'monthly'),
          );
      expect(container.read(savingsProvider).value!.jars.single.streak, 1);
    });

    testWidgets('Progress headline uses the habit cadence unit', (
      tester,
    ) async {
      final habit = jar(
        id: 'habit',
        name: 'Coffee money',
        kind: kindHabit,
        habitCadence: 'weekly',
        target: 1000,
        balance: 2000,
        streak: 2,
      );
      await _mountApp(tester, jars: [habit], route: '/progress');
      expect(
        find.textContaining('2-week streak', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('habit detail visuals', () {
    testWidgets('renders period progress without goal milestone lines', (
      tester,
    ) async {
      final habit = jar(
        id: 'habit',
        name: 'Coffee money',
        kind: kindHabit,
        habitCadence: 'weekly',
        target: 1000,
        balance: 1000,
        entries: [_deposit(_localIso(DateTime.now()), amount: 1000)],
      );
      await _mountApp(tester, jars: [habit], route: '/jar/habit');
      expect(find.textContaining('Habit jar'), findsOneWidget);
      expect(find.textContaining('to goal'), findsNothing);
      expect(find.textContaining('% complete'), findsNothing);
      expect(find.textContaining(r'$10.00 every week'), findsWidgets);
      final mainVessel = tester
          .widgetList<JarVessel>(find.byType(JarVessel))
          .where((vessel) => vessel.size == JarVesselSize.large);
      expect(mainVessel, isNotEmpty);
      expect(mainVessel.every((vessel) => !vessel.showMilestones), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('habit shelf card shows a Habit tag and period progress', (
      tester,
    ) async {
      final habit = jar(
        id: 'habit',
        name: 'Spare change',
        kind: kindHabit,
        habitCadence: 'daily',
        target: 1000,
        balance: 500,
        streak: 2,
        entries: [_deposit(_localIso(DateTime.now()), amount: 500)],
      );
      await _mountApp(tester, jars: [habit]);
      expect(find.text('Spare change'), findsWidgets);
      expect(find.text('Habit'), findsOneWidget);
      expect(find.textContaining('today'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
