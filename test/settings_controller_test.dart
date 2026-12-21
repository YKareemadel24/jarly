/// Regression tests for biometric/device-lock policy, legacy migration, and
/// ordinary preferences.
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarly/data/key_value_storage.dart';
import 'package:jarly/data/settings_repository.dart';
import 'package:jarly/services/biometric_auth.dart';
import 'package:jarly/state/providers.dart';

class _FaultyPreferences extends MemoryStorage {
  _FaultyPreferences(super.initial);

  String? failKey;

  @override
  Future<void> setItem(String key, String value) async {
    if (key == failKey) throw StateError('Injected preference write failure');
    await super.setItem(key, value);
  }
}

class _FakeBiometricAuth extends BiometricAuthService {
  bool available = true;
  bool match = true;
  int prompts = 0;

  @override
  Future<bool> isDeviceLockAvailable() async => available;

  @override
  Future<bool> authenticateDevice({
    String reason = 'Unlock your Saving Jar',
  }) async {
    prompts++;
    return match;
  }
}

Future<ProviderContainer> _open(
  KeyValueStorage storage, {
  required _FakeBiometricAuth auth,
}) async {
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWith((ref) async => storage),
      biometricAuthServiceProvider.overrideWithValue(auth),
    ],
  );
  addTearDown(container.dispose);
  await container.read(settingsProvider.future);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const secure = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? legacySecurePin;
  late _FakeBiometricAuth auth;

  setUp(() {
    legacySecurePin = null;
    auth = _FakeBiometricAuth();
    messenger.setMockMethodCallHandler(secure, (call) async {
      if (call.method == 'delete') legacySecurePin = null;
      if (call.method == 'read') return legacySecurePin;
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(secure, null);
  });

  test(
    'migrates active legacy pin lock to biometric lock and clears legacy keys',
    () async {
      legacySecurePin = 'v1:4:salt:hash';
      final storage = _FaultyPreferences({
        legacyPinLockKey: 'true',
        legacyPinAttemptsKey: '{"failures":2,"lockedUntil":0}',
      });
      final container = await _open(storage, auth: auth);
      final settings = container.read(settingsProvider).value!;
      expect(settings.ready, isTrue);
      expect(settings.biometricLockEnabled, isTrue);
      expect(storage.values[biometricKey], 'true');
      expect(storage.values[legacyPinLockKey], isNull);
      expect(storage.values[legacyPinAttemptsKey], isNull);
      expect(legacySecurePin, isNull);
    },
  );

  test(
    'failed legacy pin migration keeps the app gate closed (fail-closed)',
    () async {
      legacySecurePin = 'v1:4:salt:hash';
      final storage = _FaultyPreferences({legacyPinLockKey: 'true'})
        ..failKey = biometricKey;
      final container = await _open(storage, auth: auth);
      final settings = container.read(settingsProvider).value!;
      expect(settings.ready, isFalse);
      expect(storage.values[legacyPinLockKey], 'true');
      expect(legacySecurePin, isNotNull);
    },
  );

  test('failed lock policy writes leave the displayed and restarted policy unchanged', () async {
    final storage = _FaultyPreferences({})..failKey = biometricKey;
    final container = await _open(storage, auth: auth);
    expect(container.read(settingsProvider).value!.biometricAvailable, isTrue);
    expect(
      await container
          .read(settingsProvider.notifier)
          .setBiometricLockEnabled(true),
      isFalse,
    );
    expect(
      container.read(settingsProvider).value!.biometricLockEnabled,
      isFalse,
    );
    final reopened = await _open(storage, auth: auth);
    expect(
      reopened.read(settingsProvider).value!.biometricLockEnabled,
      isFalse,
    );
  });

  test(
    'an unsuccessful verification does not enable or disable App Lock',
    () async {
      final storage = _FaultyPreferences({});
      final container = await _open(storage, auth: auth);
      auth.match = false;
      expect(
        await container
            .read(settingsProvider.notifier)
            .setBiometricLockEnabled(true),
        isFalse,
      );
      expect(storage.values[biometricKey], isNull);
      expect(
        container.read(settingsProvider).value!.biometricLockEnabled,
        isFalse,
      );

      auth.match = true;
      expect(
        await container
            .read(settingsProvider.notifier)
            .setBiometricLockEnabled(true),
        isTrue,
      );
      expect(storage.values[biometricKey], 'true');

      auth.match = false;
      expect(
        await container.read(settingsProvider.notifier).disableAppLock(),
        isFalse,
      );
      expect(storage.values[biometricKey], 'true');
      expect(
        container.read(settingsProvider).value!.biometricLockEnabled,
        isTrue,
      );

      auth.match = true;
      expect(
        await container.read(settingsProvider.notifier).disableAppLock(),
        isTrue,
      );
      expect(storage.values[biometricKey], 'false');
    },
  );

  test('enabling App Lock fails when device lock is unavailable', () async {
    auth.available = false;
    final storage = _FaultyPreferences({});
    final container = await _open(storage, auth: auth);
    expect(
      await container
          .read(settingsProvider.notifier)
          .setBiometricLockEnabled(true),
      isFalse,
    );
    expect(auth.prompts, 0);
    expect(storage.values[biometricKey], isNull);
  });

  test('ordinary preference failure preserves the displayed value and allows a retry', () async {
    final storage = _FaultyPreferences({currencyKey: 'USD'})
      ..failKey = currencyKey;
    final container = await _open(storage, auth: auth);
    final controller = container.read(settingsProvider.notifier);
    expect(await controller.setCurrency('EUR'), isFalse);
    expect(container.read(settingsProvider).value!.currency, 'USD');
    expect(container.read(settingsProvider).value!.storageError, isNotNull);
    storage.failKey = null;
    expect(await controller.setCurrency('EUR'), isTrue);
    expect(container.read(settingsProvider).value!.currency, 'EUR');
    expect(container.read(settingsProvider).value!.storageError, isNull);
    expect(
      (await _open(storage, auth: auth)).read(settingsProvider).value!.currency,
      'EUR',
    );
  });
}
