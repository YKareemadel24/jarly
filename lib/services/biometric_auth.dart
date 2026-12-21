/// Local biometric and device-credential authentication wrapper.
///
/// Keeps `local_auth` inside `lib/services/*` with a web no-op guard. Uses
/// `biometricOnly: false` so users unlock with fingerprint/face and fall back
/// automatically to their OS screen lock (PIN, pattern, or passcode).
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';

class BiometricAuthService {
  BiometricAuthService({LocalAuthentication? localAuth})
    : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  /// True when the device supports biometrics or a screen-lock credential
  /// (always false on web).
  Future<bool> isDeviceLockAvailable() async {
    if (kIsWeb) return false;
    try {
      if (await _localAuth.isDeviceSupported()) return true;
      final hardware = await _localAuth.canCheckBiometrics;
      final enrolled = (await _localAuth.getAvailableBiometrics()).isNotEmpty;
      return hardware && enrolled;
    } catch (_) {
      return false;
    }
  }

  /// Prompts OS biometrics with device-credential fallback.
  /// Returns true only after a successful verification.
  Future<bool> authenticateDevice({
    String reason = 'Unlock your Saving Jar',
  }) async {
    if (kIsWeb) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
      );
    } catch (_) {
      return false;
    }
  }
}
