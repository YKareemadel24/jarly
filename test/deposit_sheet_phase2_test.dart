import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/savings_storage.dart';
import 'package:jarly/domain/domain.dart';
import 'package:jarly/state/providers.dart';
import 'package:jarly/ui/screens/jar_detail_screen.dart';
import 'package:jarly/ui/widgets/amount_keypad.dart';
import 'package:jarly/ui/widgets/app_toast.dart';
import 'package:jarly/ui/widgets/confetti_overlay.dart';
import 'package:jarly/ui/widgets/savings_plan_card.dart';
import 'package:jarly/ui/widgets/sheet_scaffold.dart';

import 'helpers.dart';

Finder get _openSheet => find.byWidgetPredicate(
  (widget) => widget is SheetScaffold && widget.visible,
);

Future<void> _mountDetail(
  WidgetTester tester,
  MemoryStorage storage, {
  String jarId = 'trip',
  bool disableAnimations = true,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final router = GoRouter(
    initialLocation: '/jar/$jarId',
    routes: [
      GoRoute(
        path: '/jar/:id',
        builder: (context, state) =>
            JarDetailScreen(jarId: state.pathParameters['id']!),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [storageProvider.overrideWith((ref) async => storage)],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('applyKeypadKey', () {
    test('handles digits, decimal point, max 2 decimals, and backspace', () {
      expect(applyKeypadKey('', '1'), '1');
      expect(applyKeypadKey('0', '5'), '5');
      expect(applyKeypadKey('', '.'), '0.');
      expect(applyKeypadKey('12', '.'), '12.');
      expect(applyKeypadKey('12.3', '.'), '12.3');
      expect(applyKeypadKey('12.34', '5'), '12.34');
      expect(applyKeypadKey('12.34', keypadBackspace), '12.3');
      expect(applyKeypadKey('', keypadBackspace), '');
      expect(applyKeypadKey('12345678901234', '5'), '12345678901234');
    });
  });

  group('Phase 2 deposit and rollover flows', () {
    testWidgets(
      'goal overflow caps deposit and rolls excess atomically into chosen jar',
      (tester) async {
        final storage = MemoryStorage({
          jarsKey: serializeJars([
            jar(id: 'trip', name: 'Trip', balance: 8000, target: 10000),
            jar(id: 'phone', name: 'Phone', balance: 1000, target: 50000),
          ]),
        });
        await _mountDetail(tester, storage);

        await tester.ensureVisible(find.text('Deposit'));
        await tester.tap(find.text('Deposit'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find
              .descendant(of: _openSheet, matching: find.byType(TextField))
              .first,
          '50',
        );
        await tester.pump();
        expect(find.text('Completes your Trip goal!'), findsOneWidget);
        expect(
          find.textContaining('over target — roll into another jar'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Add to jar'));
        await tester.tap(find.text('Add to jar'));
        await tester.pumpAndSettle();

        expect(find.text('Goal full — roll excess?'), findsOneWidget);
        await tester.tap(
          find.descendant(of: _openSheet, matching: find.text('Phone')),
        );
        await tester.pumpAndSettle();

        final saved = (await loadPersistedJars(storage)).jars;
        final trip = saved.singleWhere((j) => j.id == 'trip');
        final phone = saved.singleWhere((j) => j.id == 'phone');
        expect(trip.balance, 10000);
        expect(phone.balance, 4000);
        expect(phone.entries.single.note, 'Rolled from Trip');

        // Auto-dismiss celebration after 2.5s.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 9));
      },
    );

    testWidgets('large withdrawal asks for confirmation before committing', (
      tester,
    ) async {
      final storage = MemoryStorage({
        jarsKey: serializeJars([
          jar(id: 'trip', name: 'Trip', balance: 10000, target: 20000),
        ]),
      });
      await _mountDetail(tester, storage);

      await tester.ensureVisible(find.text('Withdraw'));
      await tester.tap(find.text('Withdraw'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Withdraw all'));
      await tester.pump();
      await tester.ensureVisible(find.text('Confirm withdrawal'));
      await tester.tap(find.text('Confirm withdrawal'));
      await tester.pump();

      expect(find.textContaining('Large withdrawal:'), findsOneWidget);
      expect((await loadPersistedJars(storage)).jars.single.balance, 10000);

      await tester.ensureVisible(find.text('Confirm withdrawal'));
      await tester.tap(find.text('Confirm withdrawal'));
      await tester.pumpAndSettle();

      expect((await loadPersistedJars(storage)).jars.single.balance, 0);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is AppToast && widget.visible,
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets(
      'tapping weekly plan suggestion opens deposit sheet prefilled',
      (tester) async {
        final now = DateTime.now();
        final deadline = DateTime(now.year, now.month, now.day + 28);
        final storage = MemoryStorage({
          jarsKey: serializeJars([
            jar(
              id: 'trip',
              name: 'Trip',
              balance: 2000,
              target: 10000,
              deadline: toIso(deadline),
            ),
          ]),
        });
        await _mountDetail(tester, storage);

        final addBtn = find.text(r'Add $20.00');
        await tester.ensureVisible(addBtn);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        expect(find.text('Brings Trip to 40%'), findsOneWidget);
        final field = tester.widget<TextField>(
          find
              .descendant(of: _openSheet, matching: find.byType(TextField))
              .first,
        );
        expect(field.controller?.text, '20.00');
      },
    );

    testWidgets('funded jar can roll balance into another jar', (tester) async {
      final storage = MemoryStorage({
        jarsKey: serializeJars([
          jar(id: 'trip', name: 'Trip', balance: 10000, target: 10000),
          jar(id: 'home', name: 'Home', balance: 5000, target: 50000),
        ]),
      });
      await _mountDetail(tester, storage);

      final roll = find.descendant(
        of: find.byType(SavingsPlanCard),
        matching: find.text('Roll into another jar'),
      );
      await tester.ensureVisible(roll);
      await tester.tap(roll);
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(of: _openSheet, matching: find.text('Home')),
      );
      await tester.pumpAndSettle();

      final saved = (await loadPersistedJars(storage)).jars;
      expect(saved.singleWhere((j) => j.id == 'trip').balance, 0);
      expect(saved.singleWhere((j) => j.id == 'home').balance, 15000);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('confetti overlay renders nothing under reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: ConfettiOverlay(active: true, accent: '#159A7C'),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(ConfettiOverlay),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });
  });
}
