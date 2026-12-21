/// Settings persistence: storage keys, supported currencies, and one-time
/// cleanup for legacy PIN lock storage keys.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'key_value_storage.dart';

const String remindersKey = 'saving-jar:reminders';
const String salaryReminderKey = 'saving-jar:salary-reminder';
const String salaryDayKey = 'saving-jar:salary-day';
const String biometricKey = 'saving-jar:biometric-lock';
const String currencyKey = 'saving-jar:currency';
const String appearanceKey = 'saving-jar:appearance';

// Legacy PIN lock keys retained only so upgrades can migrate and remove them.
const String legacyPinLockKey = 'saving-jar:pin-lock';
const String legacySecurePinKey = 'saving-jar.app-lock.pin';
const String legacyPinAttemptsKey = 'saving-jar:pin-attempts';

class SupportedCurrency {
  const SupportedCurrency(this.code, this.name, this.symbol);
  final String code;
  final String name;
  final String symbol;
}

const List<SupportedCurrency> supportedCurrencies = [
  SupportedCurrency('USD', 'US Dollar', r'$'),
  SupportedCurrency('EUR', 'Euro', '€'),
  SupportedCurrency('GBP', 'British Pound', '£'),
  SupportedCurrency('EGP', 'Egyptian Pound', 'E£'),
  SupportedCurrency('SAR', 'Saudi Riyal', 'SR'),
  SupportedCurrency('AED', 'UAE Dirham', 'AED'),
  SupportedCurrency('JPY', 'Japanese Yen', '¥'),
  SupportedCurrency('INR', 'Indian Rupee', '₹'),
  SupportedCurrency('CAD', 'Canadian Dollar', r'C$'),
  SupportedCurrency('AUD', 'Australian Dollar', r'A$'),
];

/// Best-effort removal of legacy PIN lock records after upgrading to
/// biometric / device-credential lock.
Future<void> clearLegacyPinData(
  KeyValueStorage storage, {
  FlutterSecureStorage? secure,
}) async {
  try {
    await storage.removeItem(legacyPinLockKey);
  } catch (_) {}
  try {
    await storage.removeItem(legacyPinAttemptsKey);
  } catch (_) {}
  try {
    if (kIsWeb) {
      await storage.removeItem(legacySecurePinKey);
    } else {
      await (secure ?? const FlutterSecureStorage()).delete(
        key: legacySecurePinKey,
      );
    }
  } catch (_) {}
}
