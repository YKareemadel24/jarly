import 'package:flutter_test/flutter_test.dart';
import 'package:jarly/lock/lock_policy.dart';

void main() {
  group('lock policy', () {
    test('keeps the app gated while lock settings are loading', () {
      expect(
        lockPolicy(
          const LockPolicyInput(
            ready: false,
            biometricLockEnabled: false,
            biometricAvailable: false,
            native: true,
          ),
        ).required,
        isTrue,
      );
    });

    test('keeps an enabled lock active when device auth is unavailable', () {
      final policy = lockPolicy(
        const LockPolicyInput(
          ready: true,
          biometricLockEnabled: true,
          biometricAvailable: false,
          native: true,
        ),
      );
      expect(policy.required, isTrue);
      expect(policy.canBiometrics, isFalse);
    });

    test('allows unlocking on native when lock is enabled and supported', () {
      final policy = lockPolicy(
        const LockPolicyInput(
          ready: true,
          biometricLockEnabled: true,
          biometricAvailable: true,
          native: true,
        ),
      );
      expect(policy.required, isTrue);
      expect(policy.canBiometrics, isTrue);
    });

    test('keeps lock closed on web even if flag is enabled', () {
      final policy = lockPolicy(
        const LockPolicyInput(
          ready: true,
          biometricLockEnabled: true,
          biometricAvailable: true,
          native: false,
        ),
      );
      expect(policy.required, isTrue);
      expect(policy.canBiometrics, isFalse);
    });

    test('leaves the app unlocked when ready and lock is disabled', () {
      final policy = lockPolicy(
        const LockPolicyInput(
          ready: true,
          biometricLockEnabled: false,
          biometricAvailable: true,
          native: true,
        ),
      );
      expect(policy.required, isFalse);
      expect(policy.canBiometrics, isFalse);
    });
  });
}
