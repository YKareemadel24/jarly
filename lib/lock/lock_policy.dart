/// Whether the app gate blocks access and can prompt OS authentication,
/// derived from settings and platform.
library;

class LockPolicyInput {
  const LockPolicyInput({
    required this.ready,
    required this.biometricLockEnabled,
    required this.biometricAvailable,
    required this.native,
  });
  final bool ready;
  final bool biometricLockEnabled;
  final bool biometricAvailable;
  final bool native;
}

class LockPolicy {
  const LockPolicy({required this.required, required this.canBiometrics});
  final bool required;
  final bool canBiometrics;
}

LockPolicy lockPolicy(LockPolicyInput input) {
  return LockPolicy(
    required: !input.ready || input.biometricLockEnabled,
    canBiometrics:
        input.ready &&
        input.biometricLockEnabled &&
        input.biometricAvailable &&
        input.native,
  );
}
