/// Settings store: gentle-support toggles, biometric/device-lock app lock,
/// and the active currency.
///
/// Settings changes publish after their writes complete. Failed lock preference
/// reads keep the app gate closed.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/key_value_storage.dart';
import '../data/settings_repository.dart';
import '../domain/domain.dart' show isValidSalaryDay;
import '../services/biometric_auth.dart';
import 'providers.dart';

class SettingsState {
  const SettingsState({
    required this.ready,
    required this.remindersEnabled,
    this.salaryReminderEnabled = false,
    this.salaryDay = 1,
    required this.biometricAvailable,
    required this.biometricLockEnabled,
    required this.currency,
    this.storageError,
  });

  static const initial = SettingsState(
    ready: false,
    remindersEnabled: false,
    biometricAvailable: false,
    biometricLockEnabled: false,
    currency: 'USD',
  );

  final bool ready;

  /// Whether gentle support (reminders) is enabled.
  final bool remindersEnabled;

  /// Whether the monthly salary-day prompt notification is enabled.
  final bool salaryReminderEnabled;

  /// Day of month for salary-day prompt (`0` = last day of month, `1..31`).
  final int salaryDay;

  /// Whether the device offers biometrics or an OS screen lock (native only).
  final bool biometricAvailable;

  /// Whether biometric / device-lock unlock gates the app.
  final bool biometricLockEnabled;

  /// Active currency code (ISO 4217).
  final String currency;
  final String? storageError;

  SettingsState copyWith({
    bool? ready,
    bool? remindersEnabled,
    bool? salaryReminderEnabled,
    int? salaryDay,
    bool? biometricAvailable,
    bool? biometricLockEnabled,
    String? currency,
    String? storageError,
    bool clearStorageError = false,
  }) => SettingsState(
    ready: ready ?? this.ready,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    salaryReminderEnabled: salaryReminderEnabled ?? this.salaryReminderEnabled,
    salaryDay: salaryDay ?? this.salaryDay,
    biometricAvailable: biometricAvailable ?? this.biometricAvailable,
    biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
    currency: currency ?? this.currency,
    storageError: clearStorageError ? null : storageError ?? this.storageError,
  );
}

class SettingsController extends AsyncNotifier<SettingsState> {
  KeyValueStorage? _storage;
  BiometricAuthService get _biometricAuth =>
      ref.read(biometricAuthServiceProvider);
  Future<void> _writes = Future.value();

  SettingsState get _current => state.value ?? SettingsState.initial;

  @override
  Future<SettingsState> build() async {
    final storage = await ref.watch(storageProvider.future);
    _storage = storage;

    // Detect whether the device offers usable biometrics or screen lock
    // (native only). Always false on web.
    final biometricAvailable = await _biometricAuth.isDeviceLockAvailable();

    try {
      final remindersRaw = await storage.getItem(remindersKey);
      final salaryReminderRaw = await storage.getItem(salaryReminderKey);
      final salaryDayRaw = int.tryParse(
        await storage.getItem(salaryDayKey) ?? '',
      );
      final restoredSalaryDay =
          salaryDayRaw != null && isValidSalaryDay(salaryDayRaw)
          ? salaryDayRaw
          : 1;
      final biometricRaw = await storage.getItem(biometricKey);
      final legacyPinLockRaw = await storage.getItem(legacyPinLockKey);
      final currencyRaw = await storage.getItem(currencyKey);

      var biometricLockEnabled = biometricRaw == 'true';
      if (legacyPinLockRaw == 'true' && !biometricLockEnabled) {
        // Fail-closed upgrade: persist the new lock flag before clearing any
        // legacy PIN data. If this write throws, ready stays false.
        await storage.setItem(biometricKey, 'true');
        biometricLockEnabled = true;
      }
      if (legacyPinLockRaw != null) {
        await clearLegacyPinData(storage);
      }

      final validCodes = supportedCurrencies.map((c) => c.code).toSet();
      final restoredCurrency =
          currencyRaw != null && validCodes.contains(currencyRaw)
          ? currencyRaw
          : 'USD';

      return SettingsState(
        ready: true,
        remindersEnabled: remindersRaw == 'true',
        salaryReminderEnabled: salaryReminderRaw == 'true',
        salaryDay: restoredSalaryDay,
        biometricAvailable: biometricAvailable,
        biometricLockEnabled: biometricLockEnabled,
        currency: restoredCurrency,
      );
    } catch (_) {
      // Keep the app gate closed if lock preferences could not be read.
      return SettingsState.initial.copyWith(
        biometricAvailable: biometricAvailable,
      );
    }
  }

  Future<bool> _saveSettings(
    String failure,
    Future<SettingsState> Function(KeyValueStorage storage) save,
  ) {
    final operation = _writes.then((_) async {
      final storage = _storage;
      if (!ref.mounted ||
          storage == null ||
          state.isLoading ||
          state.hasError ||
          !_current.ready) {
        return false;
      }
      try {
        final next = await save(storage);
        if (ref.mounted) state = AsyncData(next);
        return true;
      } catch (_) {
        if (ref.mounted) {
          state = AsyncData(_current.copyWith(storageError: failure));
        }
        return false;
      }
    });
    _writes = operation.then<void>((_) {});
    return operation;
  }

  Future<bool> setRemindersEnabled(bool next) => _saveSettings(
    'Saving reminders could not be updated. Try again.',
    (storage) async {
      await storage.setItem(remindersKey, next.toString());
      return _current.copyWith(remindersEnabled: next, clearStorageError: true);
    },
  );

  Future<bool> setSalaryReminderEnabled(bool next) => _saveSettings(
    'Salary-day reminder could not be updated. Try again.',
    (storage) async {
      await storage.setItem(salaryReminderKey, next.toString());
      return _current.copyWith(
        salaryReminderEnabled: next,
        clearStorageError: true,
      );
    },
  );

  Future<bool> setSalaryDay(int day) async {
    if (!isValidSalaryDay(day)) return false;
    return _saveSettings('Salary day could not be updated. Try again.', (
      storage,
    ) async {
      await storage.setItem(salaryDayKey, day.toString());
      return _current.copyWith(salaryDay: day, clearStorageError: true);
    });
  }

  Future<bool> setBiometricLockEnabled(bool next) => _saveSettings(
    'App Lock could not be updated. Verify your device and try again.',
    (storage) async {
      if (!_current.biometricAvailable || !await authenticateWithBiometrics()) {
        throw StateError('Device verification did not succeed.');
      }
      await storage.setItem(biometricKey, next.toString());
      return _current.copyWith(
        biometricLockEnabled: next,
        clearStorageError: true,
      );
    },
  );

  /// Turn off App Lock after OS biometric / device-credential verification.
  Future<bool> disableAppLock() => setBiometricLockEnabled(false);

  Future<bool> setCurrency(String next) =>
      _saveSettings('Currency could not be saved. Try again.', (storage) async {
        if (!supportedCurrencies.any((currency) => currency.code == next)) {
          throw StateError('Unsupported currency.');
        }
        await storage.setItem(currencyKey, next);
        return _current.copyWith(currency: next, clearStorageError: true);
      });

  /// Prompt OS biometrics with device-credential fallback.
  /// Resolves true on a successful verification.
  Future<bool> authenticateWithBiometrics() =>
      _biometricAuth.authenticateDevice();
}
