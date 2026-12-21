# Replace PIN App Lock with Biometric + Device Lock

Date: 2026-12-21

## Intent & Why
Replace Jarly's custom 4–12 digit PIN app lock with the device's native biometric + OS device lock authentication (`local_auth` with `biometricOnly: false`). Users no longer create, remember, or store a separate app PIN; they unlock with fingerprint/face and fall back automatically to their phone's own screen lock (PIN, pattern, or passcode) when biometrics fail or aren't enrolled.

## Goals, Non-Goals & Anti-Goals
- **Goals:**
  - Single **App Lock** toggle in Profile backed by OS biometrics / device screen lock.
  - Auto-prompt OS authentication when opening or resuming the locked app; retry button on failure/cancel.
  - Fail-closed startup and unavailable-auth behavior (keep the gate closed while loading or when an active lock loses usable device auth).
  - Preserve existing privacy/focus/semantics isolation in `LockGate` and lifecycle re-lock on resume.
  - Wrap `local_auth` in `lib/services/biometric_auth.dart` with `kIsWeb` no-op guards per `AGENTS.md`.
  - Migrate any active legacy `saving-jar:pin-lock = 'true'` to `saving-jar:biometric-lock = 'true'` before deleting legacy PIN records.
- **Non-Goals:**
  - No web authentication (web stays a no-op; toggle disabled if off).
  - No backend/account sync.
- **Anti-Goals:**
  - Do not silently disable an active legacy lock during upgrade.
  - Do not leave unused PIN keypad, sheet, hashing, or throttle code behind.

## Constraints
- Follow `AGENTS.md`: platform plugins live in `lib/services/*`; update `README.md` and `design.md`; keep all data device-local; run `dart format`, `flutter analyze`, and `flutter test`; commit and push to `master`.
- Keep `flutter_secure_storage` in `pubspec.yaml` to delete legacy `saving-jar.app-lock.pin` entries on upgraded native devices.
- Android `MainActivity` already extends `FlutterFragmentActivity` and `AndroidManifest.xml` already declares `USE_BIOMETRIC`.

## Approaches Considered
1. **Clean replacement + fail-closed migration (chosen):** remove all PIN UI/logic/storage, wrap `local_auth` in `lib/services/biometric_auth.dart`, use `isDeviceSupported()` and `biometricOnly: false`, and migrate active legacy `pin-lock` flags to `biometric-lock` before deleting old PIN data.
2. **Keep PIN code dormant:** rejected because it leaves dead crypto/storage code with no active purpose.
3. **Reset legacy PIN locks to off:** rejected because it violates the app's fail-closed security contract.

## Detailed Changes
1. **`lib/services/biometric_auth.dart` (new):**
   - `BiometricAuthService` wrapping `LocalAuthentication` (`kIsWeb` returns `false`).
   - `isDeviceLockAvailable()` checks `isDeviceSupported()`.
   - `authenticateDevice()` calls `authenticate(localizedReason: 'Unlock your Saving Jar', biometricOnly: false)`.
   - Exposes `biometricAuthServiceProvider` (or injectable constructor) for clean unit/widget test overrides.
2. **`lib/lock/lock_policy.dart`:**
   - Simplify `LockPolicyInput` to `ready`, `biometricLockEnabled`, `biometricAvailable`, `native`.
   - Simplify `LockPolicy` to `required` (`!ready || biometricLockEnabled`) and `canBiometrics` (`ready && biometricLockEnabled && biometricAvailable && native`).
3. **`lib/data/settings_repository.dart`:**
   - Keep `biometricKey` (`saving-jar:biometric-lock`) and legacy key constants for one-time cleanup (`pinLockKey`, `securePinKey`, `pinAttemptsKey`).
   - Remove `minPinLength`, `maxPinLength`, `pinFreeAttempts`, `pinLockoutScheduleMs`, `lockoutMsFor`, `hashPin`, `makePinRecord`, `verifyPinRecord`, `pinLengthOf`, `PinAttemptState`, `parseAttempts`, `readAttempts`, `writeAttempts`, and `PinRepository`.
   - Add a small `clearLegacyPinData()` helper (best-effort deletes `securePinKey` via `FlutterSecureStorage` on native / `SharedPreferences` on web, plus `pinAttemptsKey` and `pinLockKey` from `KeyValueStorage`).
4. **`lib/state/settings_controller.dart`:**
   - Remove `pinLockEnabled`, `hasPin`, `pinLength`, `pinLockedUntil`, `setPin`, `enablePinLock`, `disablePinLock`, `tryUnlock`, `_clearPin`.
   - On `build()`:
     - Check `biometricAvailable` via `BiometricAuthService.isDeviceLockAvailable()`.
     - Read `biometricKey` and legacy `pinLockKey`.
     - If `pinLockRaw == 'true'` and `biometricRaw != 'true'`: write `biometricKey = 'true'` first; if that write throws, fall into the catch path keeping `ready: false` (fail-closed).
     - After lock policy is safely persisted (or if `pinLockRaw != 'true'` and legacy key exists), best-effort run `clearLegacyPinData()`.
   - Keep `setBiometricLockEnabled(bool next)`: verify with `authenticateDevice()` before changing (both enabling and disabling when available; disabling still requires verification). Keep `disableAppLock()` delegating to `setBiometricLockEnabled(false)`.
   - Keep `authenticateWithBiometrics()` delegating to `BiometricAuthService.authenticateDevice()`.
5. **`lib/ui/screens/profile_screen.dart`:**
   - Remove `_PinPromptMode`, `_PinSheet`, `_submitPin`, `_openPinPrompt`, `_closePinPrompt`, `_onBiometricLockChange`, and all PIN rows/labels.
   - Replace with a single **App Lock** `_Preference` switch:
     - Detail when available: `"Unlock with fingerprint, face, or device lock."`
     - Detail when unavailable: `"Set up a fingerprint, face, or screen lock in device settings to enable App Lock."` (on web: `"App Lock is available on mobile devices."`)
     - Disabled when busy, or when `!biometricAvailable && !appLockEnabled`.
     - Toggling on or off calls `setBiometricLockEnabled(next)` (which prompts OS verification first and shows a notice if verification fails or save fails).
6. **`lib/ui/screens/lock_gate.dart`:**
   - Remove `_pinShown`, `_pin`, `_pinError`, `_clock`, `_submitPin`, `_forgotPin`, `_handleKey`, `_erase`, `_pinPanel`, `_key`.
   - Always render `_bioPanel` (when `ready`) with icon `Icons.fingerprint`, copy `"Use your fingerprint, face, or device lock to keep saving."`, primary action button (`_bioError != null ? 'Try again' : 'Unlock'`, or `'Checking…'` while active), and fail-closed fallback text when `!_canBio`.
   - Preserve `_routeScope`, `ExcludeSemantics`, `IgnorePointer`, `_focusBeforeLock`, and `_biometricPromptActive` / `_resumeFromBiometricPrompt` lifecycle handling.
7. **Tests:**
   - Update `test/lock_policy_test.dart`, `test/lock_gate_test.dart`, `test/settings_controller_test.dart`, `test/accessibility_test.dart`, `test/app_storage_feedback_test.dart`.
   - Add legacy `pin-lock` migration coverage (migrates to `biometric-lock = 'true'`, clears legacy keys, stays fail-closed if write fails).
   - Delete `test/pin_repository_test.dart`.
8. **Docs:**
   - Update `README.md` (features, persistence keys, architecture tree, test descriptions, test count badge).
   - Update `design.md` ("Last updated" line + App Lock / overview / lock section).
   - Check `ios/Runner/Info.plist` for `NSFaceIDUsageDescription`.
   - Note: `AGENTS.md` still mentions the PIN storage rule; leave `AGENTS.md` untouched unless asked, or update only if appropriate (keeping user rules intact — we'll mention it in the final summary).

## Left to Builder
- Exact wording of notice/error strings and subtle spacing matching existing Profile/LockGate styling.
- Checking `ios/Runner/Info.plist` and adding `NSFaceIDUsageDescription` if missing.
