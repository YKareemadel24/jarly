import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarly/activity/jar_reminders.dart';
import 'package:jarly/app.dart';
import 'package:jarly/core/theme/palette.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/savings_storage.dart';
import 'package:jarly/data/settings_repository.dart';
import 'package:jarly/domain/domain.dart';
import 'package:jarly/notifications/due_notifications.dart';
import 'package:jarly/state/providers.dart';
import 'package:jarly/state/settings_controller.dart';
import 'package:jarly/transfer/backup.dart';
import 'package:jarly/transfer/merge.dart';
import 'package:jarly/transfer/transfer.dart';
import 'package:jarly/ui/router.dart';
import 'package:jarly/ui/widgets/app_toast.dart';
import 'package:jarly/ui/widgets/sheet_scaffold.dart';

import 'helpers.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

class _Settings extends SettingsController {
  @override
  Future<SettingsState> build() async =>
      SettingsState.initial.copyWith(ready: true);
}

class _LiveSalarySettings extends SettingsController {
  _LiveSalarySettings(this._mem);
  final MemoryStorage _mem;

  @override
  Future<SettingsState> build() async =>
      SettingsState.initial.copyWith(ready: true);

  @override
  Future<bool> setSalaryReminderEnabled(bool next) async {
    await _mem.setItem(salaryReminderKey, next.toString());
    state = AsyncData(
      (state.value ?? SettingsState.initial).copyWith(
        salaryReminderEnabled: next,
      ),
    );
    return true;
  }

  @override
  Future<bool> setSalaryDay(int day) async {
    if (!isValidSalaryDay(day)) return false;
    await _mem.setItem(salaryDayKey, day.toString());
    state = AsyncData(
      (state.value ?? SettingsState.initial).copyWith(salaryDay: day),
    );
    return true;
  }
}

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  required List<Jar> jars,
  String route = '/',
  Size size = const Size(412, 915),
  Brightness brightness = Brightness.light,
  MemoryStorage? customStorage,
  bool useSalarySettings = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  final storage =
      customStorage ?? MemoryStorage({jarsKey: serializeJars(jars)});
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWith((ref) async => storage),
      settingsProvider.overrideWith(
        useSalarySettings ? () => _LiveSalarySettings(storage) : _Settings.new,
      ),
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

Jar _gam3eyaJar({
  String id = 'gam',
  String name = 'Office Gam3eya',
  int memberCount = 10,
  int yourTurn = 5,
  int instalment = 10000,
  String cadence = 'monthly',
  String startDate = '2026-09-01',
  int balance = 20000,
}) => Jar(
  id: id,
  name: name,
  target: memberCount * instalment,
  balance: balance,
  accent: 'amber',
  icon: '🤝',
  kind: kindGam3eya,
  gam3eya: Gam3eyaConfig(
    memberCount: memberCount,
    yourTurn: yourTurn,
    instalmentAmount: instalment,
    cadence: cadence,
    startDate: startDate,
  ),
  createdAt: '2026-09-01T00:00:00.000Z',
  milestonesHit: const [],
  entries: balance > 0
      ? [
          Entry(
            id: 'e1',
            amount: balance,
            direction: directionDeposit,
            at: '2026-09-01T10:00:00.000Z',
          ),
        ]
      : const [],
);

void main() {
  group('Phase 5 — Gam3eya domain & transfer', () {
    test('validates Gam3eyaConfig bounds and overflow safety', () {
      const valid = Gam3eyaConfig(
        memberCount: 6,
        yourTurn: 3,
        instalmentAmount: 50000,
        cadence: 'monthly',
        startDate: '2026-01-31',
      );
      expect(isValidGam3eyaConfig(valid), isTrue);
      expect(isValidGam3eyaConfig(valid.copyWith(memberCount: 1)), isFalse);
      expect(isValidGam3eyaConfig(valid.copyWith(memberCount: 101)), isFalse);
      expect(isValidGam3eyaConfig(valid.copyWith(yourTurn: 0)), isFalse);
      expect(isValidGam3eyaConfig(valid.copyWith(yourTurn: 7)), isFalse);
      expect(
        isValidGam3eyaConfig(valid.copyWith(instalmentAmount: 0)),
        isFalse,
      );
      expect(isValidGam3eyaConfig(valid.copyWith(cadence: 'daily')), isFalse);
      expect(
        isValidGam3eyaConfig(valid.copyWith(startDate: '2026-02-30')),
        isFalse,
      );
      expect(
        isValidGam3eyaConfig(valid.copyWith(instalmentAmount: maxSafeInteger)),
        isFalse,
      );
    });

    test('monthly round dates clamp without drifting across short months', () {
      const config = Gam3eyaConfig(
        memberCount: 4,
        yourTurn: 4,
        instalmentAmount: 10000,
        cadence: 'monthly',
        startDate: '2026-01-31',
      );
      expect(gam3eyaDateForRound(config, 1), DateTime(2026, 1, 31));
      expect(gam3eyaDateForRound(config, 2), DateTime(2026, 2, 28));
      expect(gam3eyaDateForRound(config, 3), DateTime(2026, 3, 31));
      expect(gam3eyaDateForRound(config, 4), DateTime(2026, 4, 30));

      const leap = Gam3eyaConfig(
        memberCount: 2,
        yourTurn: 2,
        instalmentAmount: 10000,
        cadence: 'monthly',
        startDate: '2028-01-31',
      );
      expect(gam3eyaDateForRound(leap, 2), DateTime(2028, 2, 29));
    });

    test('computes missed rounds, catch-up, payout, and shelf urgency', () {
      final gam = _gam3eyaJar(
        startDate: '2026-09-01',
        balance: 20000, // 2 of 4 due rounds paid as of Dec 20
      );
      final now = DateTime(2026, 12, 20);
      final status = gam3eyaStatus(gam, now)!;
      expect(status.totalPoolMinor, 100000);
      expect(status.dueRounds, 4);
      expect(status.paidRounds, 2);
      expect(status.missedRounds, 2);
      expect(status.catchUpMinor, 20000);
      expect(status.payoutDate, DateTime(2027, 1, 1));
      expect(status.daysUntilPayout, 12);
      expect(status.nextDueDate, DateTime(2026, 11, 1));
      expect(status.isComplete, isFalse);

      expect(shelfTag(gam, now)?.kind, shelfOverdue);
      final ordered = shelfOrder([
        jar(id: 'other', name: 'Other', target: 10000, balance: 8000),
        gam,
      ], now);
      expect(ordered.first.id, gam.id);

      final reminders = jarReminders([gam], now, 'EGP');
      expect(reminders.first.detail, contains('2 missed instalments'));

      final notifications = dueNotifications([gam], now, 'EGP');
      expect(notifications.first.title, contains('instalment missed'));
    });

    test('round-trips Gam3eya through JSON, QR transfer, and v3 backup', () {
      final gam = _gam3eyaJar();
      final decodedJar = normaliseJar(
        jsonDecode(jsonEncode(gam.toJson())) as Map<String, dynamic>,
      );
      expect(decodedJar.gam3eya, gam.gam3eya);
      expect(decodedJar.kind, kindGam3eya);

      final frames = encodeTransferFrames(
        TransferSnapshot(
          version: transferVersion,
          exportedAt: '2026-12-20T00:00:00.000Z',
          currency: 'EGP',
          jars: [gam],
        ),
      );
      final backupText = createBackup(frames);
      final envelope = jsonDecode(backupText) as Map<String, dynamic>;
      expect(envelope['version'], 3);
      final parsed = parseBackup(backupText);
      expect(parsed.snapshot.jars.single.gam3eya, gam.gam3eya);

      // Ordinary jars still emit v2 backup envelopes
      final plainFrames = encodeTransferFrames(
        TransferSnapshot(
          version: transferVersion,
          exportedAt: '2026-12-20T00:00:00.000Z',
          currency: 'USD',
          jars: [jar(id: 'plain', target: 1000, balance: 0)],
        ),
      );
      final plainEnvelope =
          jsonDecode(createBackup(plainFrames)) as Map<String, dynamic>;
      expect(plainEnvelope['version'], 2);

      // Conflicting Gam3eya config is refused atomically by merge
      final conflict = mergeTransferJars(
        [gam],
        [gam.copyWith(gam3eya: gam.gam3eya!.copyWith(yourTurn: 8))],
        'EGP',
        'EGP',
      );
      expect(conflict.error, isNotNull);
    });
  });

  group('Phase 5 — Gam3eya UI flows', () {
    testWidgets('creates a Gam3eya jar via 3-step wizard', (tester) async {
      final container = await _mount(tester, jars: const [], route: '/jar/new');
      await tester.tap(find.text('Gam3eya').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '500');
      await tester.pumpAndSettle();
      expect(find.textContaining('Total pool:'), findsOneWidget);
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Schedule &\npayout date'), findsOneWidget);
      await tester.ensureVisible(find.text('Start the Gam3eya'));
      await tester.tap(find.text('Start the Gam3eya'));
      await tester.pumpAndSettle();

      final jars = container.read(savingsProvider).value!.jars;
      expect(jars.length, 1);
      expect(jars.single.kind, kindGam3eya);
      expect(jars.single.target, 500000); // 500.00 * 10 members
      expect(jars.single.gam3eya?.memberCount, 10);
      expect(find.textContaining('TURN 5 OF 10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home shows Missed badge and Detail catch-up prefills sheet', (
      tester,
    ) async {
      final gam = _gam3eyaJar(startDate: '2026-09-01', balance: 20000);
      await _mount(tester, jars: [gam]);
      expect(find.text('Missed'), findsOneWidget);

      await tester.tap(find.text('Office Gam3eya'));
      await tester.pumpAndSettle();
      expect(find.textContaining('TURN 5 OF 10'), findsOneWidget);

      final catchUp = find.textContaining('Catch up');
      await tester.scrollUntilVisible(
        catchUp,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(catchUp);
      await tester.pumpAndSettle();
      final sheet = find.byWidgetPredicate(
        (w) => w is SheetScaffold && w.visible,
      );
      expect(sheet, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 6 — salary-day reminder & accessibility', () {
    test('nextSalaryReminderDate clamps short months and leap years', () {
      expect(
        nextSalaryReminderDate(31, DateTime(2026, 2, 1, 8, 0)),
        DateTime(2026, 2, 28, 9, 0),
      );
      expect(
        nextSalaryReminderDate(31, DateTime(2028, 2, 1, 8, 0)),
        DateTime(2028, 2, 29, 9, 0),
      );
      expect(
        nextSalaryReminderDate(salaryDayLast, DateTime(2026, 4, 15, 8, 0)),
        DateTime(2026, 4, 30, 9, 0),
      );
      expect(
        nextSalaryReminderDate(25, DateTime(2026, 12, 25, 10, 0)),
        DateTime(2027, 1, 25, 9, 0),
      );
      expect(salaryDayLabel(1), '1st');
      expect(salaryDayLabel(2), '2nd');
      expect(salaryDayLabel(3), '3rd');
      expect(salaryDayLabel(11), '11th');
      expect(salaryDayLabel(25), '25th');
      expect(salaryDayLabel(salaryDayLast), 'Last day');
    });

    test('SettingsController persists salary-day preferences', () async {
      final storage = MemoryStorage();
      final container = ProviderContainer(
        overrides: [storageProvider.overrideWith((ref) async => storage)],
      );
      addTearDown(container.dispose);
      await container.read(settingsProvider.future);

      final notifier = container.read(settingsProvider.notifier);
      expect(await notifier.setSalaryReminderEnabled(true), isTrue);
      expect(await notifier.setSalaryDay(25), isTrue);
      expect(await notifier.setSalaryDay(32), isFalse);

      expect(await storage.getItem(salaryReminderKey), 'true');
      expect(await storage.getItem(salaryDayKey), '25');
      expect(container.read(settingsProvider).value!.salaryDay, 25);
    });

    testWidgets('Profile exposes Salary-day prompt and picker', (tester) async {
      final storage = MemoryStorage();
      final container = await _mount(
        tester,
        jars: const [],
        route: '/profile',
        customStorage: storage,
        useSalarySettings: true,
      );
      expect(find.text('Salary-day prompt'), findsOneWidget);
      await container
          .read(settingsProvider.notifier)
          .setSalaryReminderEnabled(true);
      await tester.pumpAndSettle();
      final dayRow = find.text('Salary day');
      await tester.scrollUntilVisible(
        dayRow,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(dayRow);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '25th of the month'));
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).value!.salaryDay, 25);
      expect(await storage.getItem(salaryDayKey), '25');
      expect(tester.takeException(), isNull);
    });

    test('Light and Night shelf palette meet WCAG AA contrast', () {
      for (final palette in [Palette.light, Palette.dark]) {
        expect(
          _contrast(palette.foreground, palette.background),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(palette.foreground, palette.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(palette.muted, palette.background),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(palette.muted, palette.surface),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    testWidgets('AppToast Undo stays legible and >= 48dp in dark mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Stack(
              children: [
                AppToast(
                  visible: true,
                  message: 'Saved \$10',
                  actionLabel: 'Undo',
                  onAction: () {},
                  onDismiss: () {},
                  durationMs: 0,
                ),
              ],
            ),
          ),
        ),
      );
      final undoText = tester.widget<Text>(find.text('Undo'));
      expect(
        _contrast(undoText.style!.color!, Palette.dark.foreground),
        greaterThanOrEqualTo(4.5),
      );
      final undoTarget = find
          .ancestor(
            of: find.text('Undo'),
            matching: find.byType(ConstrainedBox),
          )
          .first;
      final undoSize = tester.getSize(undoTarget);
      expect(undoSize.height, greaterThanOrEqualTo(48));
      expect(undoSize.width, greaterThanOrEqualTo(48));
    });
  });
}
