/// Keyboard, semantics, contrast, and large-text regressions for core flows.
library;

import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarly/app.dart';
import 'package:jarly/core/theme/palette.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/savings_storage.dart';
import 'package:jarly/domain/domain.dart';
import 'package:jarly/state/providers.dart';
import 'package:jarly/state/settings_controller.dart';
import 'package:jarly/ui/router.dart';
import 'package:jarly/ui/widgets/pressable.dart';
import 'package:jarly/ui/widgets/sheet_scaffold.dart';

import 'helpers.dart';

class _Settings extends SettingsController {
  @override
  Future<SettingsState> build() async =>
      SettingsState.initial.copyWith(ready: true);
}

Future<MemoryStorage> _mount(
  WidgetTester tester,
  String route, {
  Size size = const Size(900, 1000),
  double scale = 1,
  Brightness brightness = Brightness.light,
  bool useLiveSettings = false,
  String? deadline,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  final storage = MemoryStorage({
    jarsKey: serializeJars([
      jar(
        name: 'Trip',
        accent: 'amber',
        balance: 2000,
        deadline: deadline,
        entries: [dep(2000, toIso(DateTime.now()))],
      ),
    ]),
  });
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWith((ref) async => storage),
      if (!useLiveSettings) settingsProvider.overrideWith(_Settings.new),
    ],
  );
  addTearDown(container.dispose);
  final router = container.read(routerProvider);
  addTearDown(router.dispose);
  router.go(route);
  await container.read(savingsProvider.future);
  if (useLiveSettings) {
    await tester.runAsync(() => container.read(settingsProvider.future));
  } else {
    await container.read(settingsProvider.future);
  }
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData.fromView(tester.view)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: UncontrolledProviderScope(
        container: container,
        child: const JarlyApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return storage;
}

bool _containsFocus(Finder target) {
  final primary = FocusManager.instance.primaryFocus;
  if (primary is FocusScopeNode) return false;
  final focus = primary?.context;
  if (focus == null) return false;
  for (final element in target.evaluate()) {
    var found = identical(element, focus);
    element.visitAncestorElements((parent) {
      if (identical(parent, focus)) found = true;
      return !found;
    });
    if (found) return true;
    focus.visitAncestorElements((parent) {
      if (identical(parent, element)) found = true;
      return !found;
    });
    if (found) return true;
  }
  return false;
}

Future<void> _tabTo(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  for (var i = 0; i < 30; i++) {
    if (_containsFocus(target)) return;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  fail('Keyboard traversal did not reach $target');
}

Future<void> _activate(
  WidgetTester tester,
  Finder target,
  LogicalKeyboardKey key,
) async {
  await _tabTo(tester, target);
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return first > second
      ? (first + .05) / (second + .05)
      : (second + .05) / (first + .05);
}

void main() {
  testWidgets('shared button supports Enter, Space, and a semantic tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      var activations = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Pressable(
              onTap: () => activations++,
              semantics: 'Test action',
              child: const Text('Activate'),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(Pressable),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).border != null,
          ),
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(activations, 2);
      final node = tester.semantics
          .simulatedAccessibilityTraversal()
          .singleWhere(
            (node) => node.getSemanticsData().label.contains('Test action'),
          );
      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(activations, 3);
      await tester.tap(find.text('Activate'));
      expect(activations, 4);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('keyboard traversal skips a hidden sheet action', (tester) async {
    var pageActions = 0;
    var sheetActions = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              TextButton(
                autofocus: true,
                onPressed: () => pageActions++,
                child: const Text('Page action'),
              ),
              SheetScaffold(
                visible: false,
                onDismiss: () {},
                palette: Palette.light,
                child: Pressable(
                  onTap: () => sheetActions++,
                  child: const Text('Hidden action'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(pageActions, 1);
    expect(sheetActions, 0);
  });

  testWidgets('the wizard can create a jar using keyboard navigation', (
    tester,
  ) async {
    final storage = await _mount(tester, '/jar/new');
    await _tabTo(tester, find.byType(TextField).first);
    tester.testTextInput.enterText('Keyboard jar');
    await tester.pump();
    expect(find.text('CHOOSE AN EMOJI'), findsOneWidget);
    await _activate(tester, find.text('Continue'), LogicalKeyboardKey.enter);
    expect(find.text('TARGET AMOUNT'), findsOneWidget);
    await _tabTo(tester, find.byType(TextField).first);
    tester.testTextInput.enterText('100');
    await tester.pump();
    expect(find.text('100'), findsOneWidget);
    await _activate(tester, find.text('Continue'), LogicalKeyboardKey.space);
    await _activate(
      tester,
      find.text('Put it on the shelf'),
      LogicalKeyboardKey.enter,
    );
    final saved = (await loadPersistedJars(storage)).jars;
    expect(saved.map((jar) => jar.name), contains('Keyboard jar'));
    expect(
      saved.singleWhere((jar) => jar.name == 'Keyboard jar').target,
      10000,
    );
  });

  testWidgets(
    'deposit and withdrawal can be entered and confirmed with the keyboard',
    (tester) async {
      final storage = await _mount(tester, '/jar/trip');
      final sheet = find.byWidgetPredicate(
        (widget) => widget is SheetScaffold && widget.visible,
      );
      for (final (opener, confirm, amount) in [
        ('Deposit', 'Add to jar', '2'),
        ('Withdraw', 'Confirm withdrawal', '1'),
      ]) {
        await _activate(tester, find.text(opener), LogicalKeyboardKey.enter);
        final field = find
            .descendant(of: sheet, matching: find.byType(TextField))
            .first;
        await _tabTo(tester, field);
        tester.testTextInput.enterText(amount);
        await tester.pump();
        await _activate(
          tester,
          find.descendant(of: sheet, matching: find.text(confirm)),
          LogicalKeyboardKey.enter,
        );
        expect(sheet, findsNothing);
        expect(_containsFocus(find.text(opener)), isTrue);
      }
      final saved = (await loadPersistedJars(storage)).jars.single;
      expect(saved.balance, 2100);
      expect(saved.entries.map((entry) => entry.direction), [
        directionWithdrawal,
        directionDeposit,
        directionDeposit,
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    },
  );

  testWidgets('Home shows its greeting and opens reminders on demand', (
    tester,
  ) async {
    await _mount(tester, '/', size: const Size(360, 640));
    final detail = find.textContaining('left to save.');
    expect(detail, findsNothing);
    expect(find.text('New jar').hitTestable(), findsOneWidget);
    expect(find.text('Give your goals\nsomewhere to grow.'), findsOneWidget);
    expect(find.text(r'$20.00'), findsWidgets);
    expect(find.bySemanticsLabel('Open You'), findsOneWidget);
    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    expect(detail, findsOneWidget);
    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    expect(detail, findsNothing);
    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    final reminder = find.ancestor(
      of: detail,
      matching: find.byType(Pressable),
    );
    final add = find.descendant(of: reminder, matching: find.text('+ Add'));
    expect(add, findsNothing);
    await tester.ensureVisible(reminder);
    await tester.pumpAndSettle();
    await tester.tap(reminder);
    await tester.pumpAndSettle();
    expect(find.text('Add to jar').hitTestable(), findsOneWidget);
  });

  testWidgets('Home keeps the jar logo visible at 200% text', (tester) async {
    await _mount(tester, '/', size: const Size(568, 320), scale: 2);
    final logo = find.image(const AssetImage('assets/images/home-logo.png'));
    expect(logo, findsOneWidget);
    expect(tester.getSize(logo), const Size(32, 32));
    expect(find.text('SAVING JAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home shows the weekly amount needed for a dated goal', (
    tester,
  ) async {
    final now = DateTime.now();
    final deadline = DateTime(now.year, now.month, now.day + 28);
    await _mount(tester, '/', deadline: toIso(deadline));
    expect(find.textContaining(r'$20.00/week by '), findsOneWidget);
  });

  testWidgets('Deposit preview celebrates only when it reaches the target', (
    tester,
  ) async {
    await _mount(tester, '/jar/trip?action=deposit');
    final amount = find.byType(TextField).first;
    await tester.enterText(amount, '79.99');
    await tester.pumpAndSettle();
    expect(find.text('Brings Trip to 99%'), findsOneWidget);
    await tester.enterText(amount, '80.00');
    await tester.pumpAndSettle();
    expect(find.text('Completes your Trip goal!'), findsOneWidget);
  });

  testWidgets(
    'App Lock saves only a confirmed PIN and verifies before disabling',
    (tester) async {
      const secure = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? pinRecord;
      messenger.setMockMethodCallHandler(secure, (call) async {
        switch (call.method) {
          case 'read':
            return pinRecord;
          case 'write':
            pinRecord = (call.arguments as Map)['value'] as String;
          case 'delete':
            pinRecord = null;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(secure, null));
      await _mount(tester, '/profile', useLiveSettings: true);
      final toggle = find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'App Lock',
        ),
        matching: find.byType(Switch),
      );
      final settings = ProviderScope.containerOf(tester.element(toggle));
      Future<void> submitPin(String label, {required bool enabled}) async {
        await tester.runAsync(() async {
          final saved = Completer<void>();
          final subscription = settings.listen(settingsProvider, (_, next) {
            if (next.value?.pinLockEnabled == enabled && !saved.isCompleted) {
              saved.complete();
            }
          });
          try {
            await tester.tap(find.text(label));
            await saved.future.timeout(const Duration(seconds: 5));
          } finally {
            subscription.close();
          }
        });
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Cancel PIN entry'));
      await tester.pumpAndSettle();
      expect(pinRecord, isNull);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final pin = find.byType(TextField);
      await tester.enterText(pin, '12345678');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm your new PIN'), findsOneWidget);
      expect(pinRecord, isNull);
      await tester.enterText(pin, '12345678');
      await submitPin('Save PIN', enabled: true);
      expect(pinRecord, isNotNull);
      expect(find.text('Change PIN'), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Verify your PIN'), findsOneWidget);
      await tester.enterText(pin, '12345678');
      await submitPin('Verify PIN', enabled: false);
      expect(pinRecord, isNull);
      expect(find.text('Change PIN'), findsNothing);
    },
  );

  for (final brightness in Brightness.values) {
    for (final size in [const Size(360, 800), const Size(412, 915)]) {
      testWidgets('all tabs fit $size in ${brightness.name} mode', (
        tester,
      ) async {
        tester.view.padding = const FakeViewPadding(top: 24);
        addTearDown(tester.view.resetPadding);
        await _mount(tester, '/', size: size, brightness: brightness);
        expect(
          tester.getTopLeft(find.text('SAVING JAR')).dy,
          greaterThanOrEqualTo(36),
        );
        for (final (tab, header) in [
          ('Progress', 'HOW AM I DOING?'),
          ('You', 'SETTINGS & SAFEKEEPING'),
        ]) {
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
          final title = find.text(header);
          expect(title, findsOneWidget);
          expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(36));
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets(
      'Progress shows the ledger and filters at 200% ${brightness.name} text',
      (tester) async {
        await _mount(
          tester,
          '/progress',
          size: const Size(360, 800),
          scale: 2,
          brightness: brightness,
        );
        final activityHeading = find.text('RECENT ACTIVITY');
        await tester.scrollUntilVisible(
          activityHeading,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        for (final (filter, option) in [
          ('All jars', 'Trip'),
          ('All time', '7 days'),
        ]) {
          final chip = find.text(filter);
          await tester.ensureVisible(chip);
          await tester.tap(chip);
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(ListTile, option));
          await tester.pumpAndSettle();
        }
        final firstTransaction = find.text('Money added');
        await tester.ensureVisible(firstTransaction);
        expect(firstTransaction, findsOneWidget);
        final types = find.text('All types');
        await tester.ensureVisible(types);
        await tester.tap(types);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Withdrawals'));
        await tester.pumpAndSettle();
        final emptyState = find.text('No matching activity.');
        await tester.ensureVisible(emptyState);
        expect(emptyState, findsOneWidget);
        final reset = find.text('Reset');
        await tester.ensureVisible(reset);
        await tester.tap(reset);
        await tester.pumpAndSettle();
        await tester.ensureVisible(firstTransaction);
        expect(firstTransaction, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    for (final (route, label) in [
      ('/progress', 'Monthly deposits'),
      ('/jar/trip', 'Withdraw'),
    ]) {
      testWidgets('$route reflows at 200% text in ${brightness.name} mode', (
        tester,
      ) async {
        await _mount(
          tester,
          route,
          size: const Size(320, 568),
          scale: 2,
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        final text = find.text(label).first;
        if (route == '/progress') {
          await tester.scrollUntilVisible(
            text,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
        }
        expect(text, findsOneWidget);
        expect(MediaQuery.textScalerOf(tester.element(text)).scale(14), 28);
        if (route == '/jar/trip') {
          await tester.ensureVisible(find.text('Deposit'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Deposit'));
          await tester.pumpAndSettle();
          final sheet = find.byWidgetPredicate(
            (widget) => widget is SheetScaffold && widget.visible,
          );
          await tester.enterText(
            find.descendant(of: sheet, matching: find.byType(TextField)).first,
            '2',
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.descendant(of: sheet, matching: find.text(r'$22.00')),
            findsOneWidget,
          );
        }
      });
    }
    for (final size in [const Size(568, 320), const Size(1024, 768)]) {
      testWidgets(
        'populated Progress reflows at $size with 200% ${brightness.name} text',
        (tester) async {
          await _mount(
            tester,
            '/progress',
            size: size,
            scale: 2,
            brightness: brightness,
          );
          expect(find.text('HOW AM I DOING?'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'detail progress and Deposit text meet contrast in ${brightness.name} mode',
      (tester) async {
        await _mount(tester, '/jar/trip', brightness: brightness);
        final palette = Palette.of(brightness);
        final progress = tester.widget<Text>(find.text('20% complete'));
        final deposit = tester.widget<Text>(find.text('Deposit'));
        expect(
          _contrast(progress.style!.color!, palette.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(deposit.style!.color!, palette.primary),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  }
}
