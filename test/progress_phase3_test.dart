import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarly/app.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/savings_storage.dart';
import 'package:jarly/domain/domain.dart';
import 'package:jarly/state/providers.dart';
import 'package:jarly/state/settings_controller.dart';
import 'package:jarly/ui/router.dart';

import 'helpers.dart';

class _Settings extends SettingsController {
  @override
  Future<SettingsState> build() async =>
      SettingsState.initial.copyWith(ready: true);
}

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  required List<Jar> jars,
  String route = '/',
  Size size = const Size(412, 915),
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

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
  return container;
}

void main() {
  group('depositHeatmap', () {
    test('returns 98 days oldest-first ending today', () {
      final now = DateTime(2026, 12, 20, 15, 30);
      final result = depositHeatmap(const [], now);
      expect(result.length, 98);
      expect(result.last.isToday, isTrue);
      expect(result.last.date, DateTime(2026, 12, 20));
      expect(result.first.date, DateTime(2026, 9, 14));
      expect(result.where((d) => d.isToday).length, 1);
      expect(result.every((d) => d.level == 0 && d.totalMinor == 0), isTrue);
    });

    test('returns empty list when days <= 0', () {
      expect(depositHeatmap(const [], DateTime(2026, 12, 20), 0), isEmpty);
      expect(depositHeatmap(const [], DateTime(2026, 12, 20), -5), isEmpty);
    });

    test(
      'buckets daily totals and ignores archived, withdrawals, and undone',
      () {
        final now = DateTime(2026, 12, 20, 12, 0);
        final day1 = DateTime(2026, 12, 18, 9, 0).toIso8601String();
        final day2 = DateTime(2026, 12, 19, 10, 0).toIso8601String();
        final today = DateTime(2026, 12, 20, 8, 0).toIso8601String();
        final jars = [
          jar(
            id: 'active',
            name: 'Trip',
            target: 100000,
            balance: 5500,
            accent: 'ocean',
            entries: [
              Entry(
                id: 'e1',
                amount: 1000,
                direction: directionDeposit,
                at: day1,
              ),
              Entry(
                id: 'e2',
                amount: 2000,
                direction: directionDeposit,
                at: day2,
              ),
              Entry(
                id: 'e3',
                amount: 3000,
                direction: directionDeposit,
                at: today,
              ),
              // Undone deposit should be excluded
              Entry(
                id: 'e4',
                amount: 5000,
                direction: directionDeposit,
                at: day1,
              ),
              Entry(
                id: 'e5',
                amount: 5000,
                direction: directionWithdrawal,
                at: day1,
                undoOf: 'e4',
              ),
              // Normal withdrawal should be excluded
              Entry(
                id: 'e6',
                amount: 500,
                direction: directionWithdrawal,
                at: today,
              ),
            ],
          ),
          jar(
            id: 'archived',
            name: 'Old',
            target: 10000,
            balance: 9000,
            accent: 'amber',
            archived: true,
            entries: [
              Entry(
                id: 'ea',
                amount: 9000,
                direction: directionDeposit,
                at: today,
              ),
            ],
          ),
        ];

        final result = depositHeatmap(jars, now, 5);
        expect(result.length, 5);
        // [16, 17, 18, 19, 20]
        expect(result[0].totalMinor, 0);
        expect(result[0].level, 0);
        expect(result[2].totalMinor, 1000);
        expect(result[2].level, 1);
        expect(result[3].totalMinor, 2000);
        expect(result[3].level, 2);
        expect(result[4].totalMinor, 3000);
        expect(result[4].level, 3);
      },
    );

    test('uses safe integer scaling for very large minor units', () {
      final now = DateTime(2026, 12, 20, 12, 0);
      const large = 9000000000000;
      final jars = [
        jar(
          id: 'big',
          name: 'House',
          target: large * 2,
          balance: large,
          accent: 'mint',
          entries: [
            Entry(
              id: 'b1',
              amount: large,
              direction: directionDeposit,
              at: DateTime(2026, 12, 20, 9).toIso8601String(),
            ),
          ],
        ),
      ];
      final result = depositHeatmap(jars, now, 3);
      expect(result.last.totalMinor, large);
      expect(result.last.level, 3);
    });
  });

  group('ProgressScreen & 3-tab navigation', () {
    List<Jar> sampleJars() {
      final today = DateTime.now().toIso8601String();
      return [
        jar(
          id: 'funded',
          name: 'Headphones',
          target: 10000,
          balance: 10000,
          accent: 'mint',
          entries: [
            Entry(
              id: 'f1',
              amount: 10000,
              direction: directionDeposit,
              at: today,
            ),
          ],
        ),
        jar(
          id: 'trip',
          name: 'Trip',
          target: 10000,
          balance: 6000,
          accent: 'ocean',
          streak: 5,
          entries: [
            Entry(
              id: 't1',
              amount: 6000,
              direction: directionDeposit,
              at: today,
            ),
          ],
        ),
      ];
    }

    testWidgets('shows 3 tabs: Jars, Progress, You', (tester) async {
      await _mount(tester, jars: sampleJars());
      expect(find.text('Jars'), findsOneWidget);
      expect(find.text('Progress'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Activity'), findsNothing);
      expect(find.text('Insights'), findsNothing);
    });

    testWidgets('renders merged Progress sections and opens spotlight jar', (
      tester,
    ) async {
      await _mount(tester, jars: sampleJars(), route: '/progress');
      expect(find.text('HOW AM I DOING?'), findsOneWidget);
      expect(
        find.textContaining('5-day streak', findRichText: true),
        findsOneWidget,
      );
      // Prefers highest-percent unfinished jar (Trip 60%) over funded Headphones (100%)
      expect(find.text('Closest to full: Trip'), findsOneWidget);
      expect(find.text('Deposit streak'), findsOneWidget);
      expect(find.text('Monthly deposits'), findsOneWidget);
      expect(find.text('Medal shelf'), findsOneWidget);
      expect(find.text('RECENT ACTIVITY'), findsOneWidget);

      await tester.tap(find.text('Closest to full: Trip'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping a medal opens detail bottom sheet', (tester) async {
      await _mount(tester, jars: sampleJars(), route: '/progress');
      final medal = find.text('First Light');
      await tester.scrollUntilVisible(
        medal,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(medal);
      await tester.pumpAndSettle();
      expect(find.text('Log your first deposit'), findsOneWidget);
      expect(find.text('Earned'), findsOneWidget);
    });

    testWidgets('legacy /activity and /stats redirect to /progress', (
      tester,
    ) async {
      final container = await _mount(
        tester,
        jars: sampleJars(),
        route: '/stats',
      );
      expect(find.text('HOW AM I DOING?'), findsOneWidget);
      container.read(routerProvider).go('/activity');
      await tester.pumpAndSettle();
      expect(find.text('RECENT ACTIVITY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('legacy /profile redirects to the You tab', (tester) async {
      final container = await _mount(
        tester,
        jars: sampleJars(),
        route: '/profile',
      );
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/you',
      );
      expect(find.text('SETTINGS & SAFEKEEPING'), findsOneWidget);
      expect(find.text('Your money, your phone.'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Night'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Progress handles no goal jars without a spotlight crash', (
      tester,
    ) async {
      final habit = jar(
        id: 'habit',
        name: 'Spare change',
        kind: kindHabit,
        habitCadence: 'daily',
        target: 1000,
        balance: 500,
        entries: [
          Entry(
            id: 'h1',
            amount: 500,
            direction: directionDeposit,
            at: DateTime.now().toIso8601String(),
          ),
        ],
      );
      await _mount(tester, jars: [habit], route: '/progress');
      expect(find.text('Your progress starts small.'), findsOneWidget);
      expect(find.textContaining('0 to go'), findsNothing);
      expect(find.text('Completed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Progress handles all-full goals without showing zero to go', (
      tester,
    ) async {
      final funded = jar(
        id: 'funded',
        name: 'Headphones',
        target: 10000,
        balance: 10000,
        entries: [
          Entry(
            id: 'f1',
            amount: 10000,
            direction: directionDeposit,
            at: DateTime.now().toIso8601String(),
          ),
        ],
      );
      await _mount(tester, jars: [funded], route: '/progress');
      expect(find.text('Funded: Headphones'), findsOneWidget);
      expect(find.textContaining('to go'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('large ledgers are capped until View all activity is tapped', (
      tester,
    ) async {
      final now = DateTime.now();
      final entries = [
        for (var i = 0; i < 60; i++)
          Entry(
            id: 'entry-$i',
            amount: 100,
            direction: directionDeposit,
            at: now.subtract(Duration(minutes: i)).toIso8601String(),
          ),
      ];
      final active = jar(
        id: 'busy',
        name: 'Busy jar',
        target: 100000,
        balance: 6000,
        entries: entries,
      );
      await _mount(tester, jars: [active], route: '/progress');
      final viewAll = find.text('View all activity');
      await tester.scrollUntilVisible(
        viewAll,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(viewAll, findsOneWidget);
      await tester.tap(viewAll);
      await tester.pumpAndSettle();
      expect(find.text('View all activity'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
