/// Full-screen gate that unlocks the app via OS biometrics or device
/// credential (PIN, pattern, or passcode). Renders nothing when App Lock is
/// off, and re-locks whenever the app returns to the foreground.
///
/// Port of `components/lock-screen.tsx`.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/hex_color.dart';
import '../../core/theme/palette.dart';
import '../../lock/lock_policy.dart';
import '../../state/providers.dart';

class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  bool _shown = true;
  bool _bioPromptedThisShow = false;
  bool _unlocking = false;
  bool _biometricPromptActive = false;
  bool _resumeFromBiometricPrompt = false;
  String? _bioError;
  final _routeScope = FocusScopeNode(debugLabel: 'Savings routes');
  FocusNode? _focusBeforeLock;
  bool _routeBlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _routeScope.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget _withRoute([Widget? gate]) {
    final blocked = gate != null;
    if (blocked != _routeBlocked) {
      _routeBlocked = blocked;
      if (blocked) {
        final current = FocusManager.instance.primaryFocus;
        _focusBeforeLock =
            current != null && current.ancestors.contains(_routeScope)
            ? current
            : null;
      } else {
        final previous = _focusBeforeLock;
        _focusBeforeLock = null;
        if (previous != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                !_routeBlocked &&
                previous.context?.mounted == true &&
                previous.canRequestFocus) {
              previous.requestFocus();
            }
          });
        }
      }
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        FocusScope(
          node: _routeScope,
          canRequestFocus: !blocked,
          descendantsAreFocusable: !blocked,
          child: ExcludeSemantics(
            excluding: blocked,
            child: IgnorePointer(ignoring: blocked, child: widget.child),
          ),
        ),
        ?gate,
      ],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The native dialog can take focus without sending the app to the background.
    if (state == AppLifecycleState.inactive && _biometricPromptActive) {
      _resumeFromBiometricPrompt = true;
    }
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _biometricPromptActive = false;
      _resumeFromBiometricPrompt = false;
    }
    if (state == AppLifecycleState.resumed && _resumeFromBiometricPrompt) {
      _resumeFromBiometricPrompt = false;
      return;
    }
    if (state == AppLifecycleState.resumed && _anyLock) {
      setState(() {
        _shown = true;
        _bioPromptedThisShow = false;
      });
    }
  }

  bool get _anyLock => _policy.required;
  bool get _canBio => _policy.canBiometrics;

  LockPolicy get _policy {
    final settings = ref.read(settingsProvider).value;
    return lockPolicy(
      LockPolicyInput(
        ready: settings?.ready ?? false,
        biometricLockEnabled: settings?.biometricLockEnabled ?? false,
        biometricAvailable: settings?.biometricAvailable ?? false,
        native: !kIsWeb,
      ),
    );
  }

  Future<void> _promptBio() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!_canBio ||
        _unlocking ||
        lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.paused) {
      return;
    }
    setState(() {
      _unlocking = true;
      _biometricPromptActive = true;
      _bioError = null;
    });
    bool ok = false;
    try {
      ok = await ref
          .read(settingsProvider.notifier)
          .authenticateWithBiometrics();
    } catch (_) {
      if (mounted) {
        setState(() {
          _unlocking = false;
          _biometricPromptActive = false;
          _bioError = 'Biometrics are unavailable right now.';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _unlocking = false;
      if (ok && _biometricPromptActive) {
        _shown = false;
      } else {
        _bioError = 'We couldn\'t verify it. Try again.';
      }
      _biometricPromptActive = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final ready = settings?.ready ?? false;
    final settingsError = settings?.storageError;
    final palette = ref.watch(paletteProvider);

    final anyLock = _anyLock;
    if (!anyLock) {
      if (_shown) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _shown = false);
        });
      }
      return _withRoute();
    }
    if (!_shown && ready) return _withRoute();

    // Auto-prompt once per show — a failed or cancelled attempt offers a
    // visible retry button rather than re-summoning the system dialog in a loop.
    if (_canBio && !_bioPromptedThisShow) {
      _bioPromptedThisShow = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _promptBio();
      });
    }

    return _withRoute(
      Positioned.fill(
        child: Material(
          color: palette.background,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!ready) _notReady(palette) else _bioPanel(palette),
                    if (settingsError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            settingsError,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: palette.error),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notReady(Palette palette) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(color: palette.primary),
        const SizedBox(height: 16),
        Text(
          'Security settings could not be loaded. Restart the app to try again.',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _bioPanel(Palette palette) {
    final buttonLabel = _unlocking
        ? 'Checking…'
        : _bioError != null
        ? 'Try again'
        : 'Unlock';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _mark(palette, Icons.fingerprint),
        const SizedBox(height: 18),
        Text(
          'Your Saving Jar is locked',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.foreground, fontSize: 24),
        ),
        const SizedBox(height: 7),
        Text(
          'Use your fingerprint, face, or device lock to keep saving.',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
        if (_bioError != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _bioError!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.error,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        const SizedBox(height: 22),
        if (_canBio)
          GestureDetector(
            onTap: _unlocking ? null : _promptBio,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: hexAlpha(toRrggbb(palette.primary), '14'),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: hexAlpha(toRrggbb(palette.primary), '44'),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_unlocking)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: palette.primary),
                    )
                  else
                    Icon(Icons.fingerprint, size: 20, color: palette.primary),
                  const SizedBox(width: 8),
                  Text(
                    buttonLabel,
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              'Authentication is unavailable. The lock stays active; restart the app or restore device authentication to continue.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _mark(Palette palette, IconData icon) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: hexAlpha(toRrggbb(palette.primary), '18'),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Icon(icon, size: 30, color: palette.primary),
    );
  }
}
