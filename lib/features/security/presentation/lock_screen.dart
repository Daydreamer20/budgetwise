import 'dart:async';

import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:budgetwise/features/security/presentation/forgot_pin_wipe.dart';
import 'package:budgetwise/features/security/presentation/pin_pad.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The app-lock screen at `/lock`.
///
/// The router's redirect gate funnels every route here while the app is
/// locked, so deep links cannot bypass the lock. A 6-digit PIN (hashed
/// with PBKDF2, see `pin_crypto.dart`) is the primary credential;
/// biometrics is an opt-in shortcut when the device supports it; "Forgot
/// PIN" is the documented wipe-data escape hatch.
class LockScreen extends ConsumerStatefulWidget {
  /// Creates the lock screen.
  const new({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  bool _checking = false;
  bool _wrongPin = false;
  bool _biometricPrompted = false;

  /// Offers the biometric shortcut once per lock-screen appearance, but
  /// only after the cold-start resolution finished
  /// ([AppLockState.initialized]).
  ///
  /// While uninitialized the screen is a transient flash (the lock is
  /// still resolving) and must not instantiate the biometric/settings
  /// streams — they would outlive the screen and break teardown. Called
  /// from [build] via a microtask once initialized.
  Future<void> _maybePromptBiometrics() async {
    if (_biometricPrompted || !mounted) return;
    _biometricPrompted = true;
    if (!ref.read(appLockProvider).locked) return;
    final enabled = await ref.read(biometricUnlockEnabledProvider.future);
    if (!enabled || !mounted) return;
    final available = await ref.read(biometricAvailableProvider.future);
    if (!available || !mounted) return;
    if (!ref.read(appLockProvider).locked || !mounted) return;
    await _unlockWithBiometrics();
  }

  void _onDigit(String digit) {
    if (_checking || _pin.length >= pinLength) return;
    setState(() {
      _pin += digit;
      _wrongPin = false;
    });
    if (_pin.length == pinLength) {
      unawaited(_submitPin());
    }
  }

  void _onBackspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _wrongPin = false;
    });
  }

  Future<void> _submitPin() async {
    setState(() => _checking = true);
    final ok = await ref.read(appLockProvider.notifier).verifyPin(_pin);
    if (!mounted) return;
    setState(() => _checking = false);
    if (ok) {
      _goToPostUnlockLocation();
    } else {
      setState(() {
        _wrongPin = true;
        _pin = '';
      });
    }
  }

  Future<void> _unlockWithBiometrics() async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await ref
        .read(appLockProvider.notifier)
        .authenticateBiometric(l10n.lockBiometricReason);
    if (ok && mounted) {
      _goToPostUnlockLocation();
    }
  }

  /// Navigates to the location the user originally requested (stored by
  /// the router redirect), falling back to the dashboard.
  void _goToPostUnlockLocation() {
    final pending = ref.read(postUnlockLocationProvider);
    ref.read(postUnlockLocationProvider.notifier).state = null;
    if (mounted) {
      context.go(pending ?? '/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lockState = ref.watch(appLockProvider);
    if (!lockState.initialized) {
      // Cold-start resolution still running: neutral splash, no
      // credential UI and no provider reads beyond the lock state
      // itself (see _maybePromptBiometrics).
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (lockState.locked && !_biometricPrompted) {
      _biometricPrompted = true;
      unawaited(Future.microtask(_maybePromptBiometrics));
    }
    final showBiometrics =
        ref.watch(biometricAvailableProvider).value == true &&
        ref.watch(biometricUnlockEnabledProvider).value == true;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const Spacer(),
              Icon(
                Icons.lock_outline,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.screenLocked,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.lockSubtitle,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              PinDots(entered: _pin.length),
              SizedBox(
                height: 28,
                child: _wrongPin
                    ? Text(
                        l10n.lockWrongPin,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: PinPad(onDigit: _onDigit, onBackspace: _onBackspace),
              ),
              if (showBiometrics)
                TextButton.icon(
                  key: const Key('lockBiometricsButton'),
                  onPressed: _unlockWithBiometrics,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(l10n.lockUseBiometrics),
                ),
              TextButton(
                key: const Key('lockForgotPinButton'),
                onPressed: () => showForgotPinWipeFlow(context, ref),
                child: Text(l10n.lockForgotPin),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
