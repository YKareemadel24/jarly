/// Regression coverage for route privacy and focus across application locking.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jarly/app.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/savings_storage.dart';
import 'package:jarly/state/providers.dart';
import 'package:jarly/state/settings_controller.dart';
import 'package:jarly/ui/router.dart';

import 'helpers.dart';

class _BiometricSettings extends SettingsController {
  final prompts = <Completer<bool>>[];

  @override
  Future<SettingsState> build() async => SettingsState.initial.copyWith(
    ready: true,
    biometricLockEnabled: true,
    biometricAvailable: true,
  );

  @override
  Future<bool> authenticateWithBiometrics() {
    final result = Completer<bool>();
    prompts.add(result);
    return result.future;
  }
}

Future<void> _mount(
  WidgetTester tester, {
  GoRouter? router,
  required _BiometricSettings settings,
}) async {
  final storage = MemoryStorage({
    jarsKey: serializeJars([jar(name: 'Private trip', balance: 1234)]),
  });
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWith((ref) async => storage),
      settingsProvider.overrideWith(() => settings),
      if (router != null) routerProvider.overrideWithValue(router),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(container.read(routerProvider).dispose);
  await container.read(savingsProvider.future);
  await container.read(settingsProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const JarlyApp()),
  );
  await tester.pump();
}

Future<void> _unlock(WidgetTester tester, _BiometricSettings settings) async {
  settings.prompts.last.complete(true);
  await tester.pumpAndSettle();
}

Future<void> _resume(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

void main() {
  testWidgets(
    'biometric dismissal keeps the result and backgrounding relocks',
    (tester) async {
      final settings = _BiometricSettings();
      await _mount(tester, settings: settings);
      final gate = find.text('Your Saving Jar is locked');
      expect(gate, findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      settings.prompts.single.complete(true);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(gate, findsNothing);
      expect(settings.prompts, hasLength(1));

      await _resume(tester);
      expect(gate, findsOneWidget);
      expect(settings.prompts, hasLength(2));
      await _resume(tester);
      settings.prompts.last.complete(true);
      await tester.pumpAndSettle();
      expect(gate, findsOneWidget);
      await tester.tap(find.text('Try again'));
      settings.prompts.last.complete(false);
      await tester.pumpAndSettle();
      expect(gate, findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    },
  );

  testWidgets(
    'locked launch and resume hide savings and actions from semantics',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final settings = _BiometricSettings();
        await _mount(tester, settings: settings);
        final private = RegExp(r'Private trip|\$12\.34');
        Iterable<String> exposedLabels() => tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.getSemanticsData().label)
            .where(private.hasMatch);
        expect(find.text('Your Saving Jar is locked'), findsOneWidget);
        expect(exposedLabels(), isEmpty);
        await _unlock(tester, settings);
        expect(exposedLabels(), isNotEmpty);
        await _resume(tester);
        expect(find.text('Your Saving Jar is locked'), findsOneWidget);
        expect(exposedLabels(), isEmpty);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'route controls cannot focus while locked and regain focus after unlock',
    (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var activations = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: TextButton(
                  focusNode: node,
                  onPressed: () => activations++,
                  child: const Text('Private action'),
                ),
              ),
            ),
          ),
        ],
      );
      final settings = _BiometricSettings();
      await _mount(tester, router: router, settings: settings);
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isFalse);
      await tester.tapAt(tester.getCenter(find.text('Private action')));
      expect(activations, 0);

      await _unlock(tester, settings);
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await _resume(tester);
      expect(node.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(activations, 0);
      await _unlock(tester, settings);
      expect(node.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(activations, 1);
    },
  );
}
