import 'dart:async';

import 'package:budgetwise/features/security/data/biometric_auth.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:meta/meta.dart';

/// Injectable clock for the auto-lock timer.
///
/// Tests override with a fake to control background/foreground timing
/// without waiting.
final Provider<DateTime Function()> appLockNowProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// The app-lock state: locked or not, plus whether the cold-start
/// resolution has finished.
///
/// The state starts as locked + uninitialized: on a cold start the lock
/// setting has not been read yet, so the safe default is locked (the
/// router shows `/lock`). Once [initialized] is true, [locked] reflects
/// the real state. The lock screen shows a neutral splash while
/// uninitialized and must not touch the biometric/settings providers
/// until then — when the lock is disabled the `/lock` route is only a
/// transient flash, and instantiating its streams would leave them
/// hanging past the screen's disposal.
@immutable
class AppLockState {
  /// Creates the state.
  const new({required this.locked, required this.initialized});

  /// Whether the app is currently locked.
  final bool locked;

  /// Whether the cold-start setting resolution has finished.
  final bool initialized;
}

/// Owns the app-lock state machine.
///
/// * Cold start begins locked; a microtask unlocks when the lock is not
///   enabled, so an enabled lock never flashes content.
/// * Backgrounding records the time; with an immediate auto-lock the app
///   locks at once, otherwise foregrounding locks when the configured
///   delay has elapsed.
/// * PIN is the primary credential; biometrics is an opt-in shortcut.
///   All credential checks are async and fail closed (false).
class AppLock extends Notifier<AppLockState> {
  @override
  AppLockState build() {
    unawaited(Future.microtask(_resolveInitialState));
    return const AppLockState(locked: true, initialized: false);
  }

  LockSettings get _settings => ref.read(lockSettingsProvider);
  PinStore get _pinStore => ref.read(pinStoreProvider);
  BiometricAuth get _biometrics => ref.read(biometricAuthProvider);
  DateTime get _now => ref.read(appLockNowProvider)();

  DateTime? _backgroundedAt;

  Future<void> _resolveInitialState() async {
    final enabled = await _settings.isLockEnabled();
    if (!ref.mounted) return;
    state = AppLockState(locked: enabled, initialized: true);
  }

  /// Locks the app immediately.
  void lock() {
    if (state.locked) return;
    state = AppLockState(locked: true, initialized: state.initialized);
  }

  /// Unlocks the app.
  void unlock() {
    if (!state.locked) return;
    state = AppLockState(locked: false, initialized: state.initialized);
  }

  /// Sets a new PIN and enables the lock.
  ///
  /// Throws [PinValidationException] for a malformed PIN.
  Future<void> setPin(String pin) async {
    final hash = await PinHash.hashPin(pin);
    await _pinStore.writePinHash(hash);
    await _settings.setLockEnabled(enabled: true);
    unlock();
  }

  /// Verifies [pin] against the stored hash; unlocks on success.
  ///
  /// Returns false when no PIN is stored or the PIN is wrong — never
  /// throws for a malformed candidate.
  Future<bool> verifyPin(String pin) async {
    final stored = await _pinStore.readPinHash();
    if (stored == null) return false;
    final ok = await stored.verify(pin);
    if (ok) unlock();
    return ok;
  }

  /// Disables the lock after verifying [pin].
  ///
  /// Returns false when the PIN is wrong; the lock stays on.
  Future<bool> disableLock(String pin) async {
    if (!await verifyPin(pin)) return false;
    await _pinStore.clearPinHash();
    await _settings.setLockEnabled(enabled: false);
    unlock();
    return true;
  }

  /// Changes the PIN after verifying [currentPin].
  ///
  /// Returns false when the current PIN is wrong.
  Future<bool> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!await verifyPin(currentPin)) return false;
    await setPin(newPin);
    return true;
  }

  /// Attempts a biometric unlock with [reason] shown in the OS dialog.
  ///
  /// Returns false when biometric unlock is disabled, the device cannot
  /// do biometrics, or authentication fails. The PIN remains the
  /// fallback in all cases.
  Future<bool> authenticateBiometric(String reason) async {
    if (!await _settings.isBiometricUnlockEnabled()) return false;
    if (!await _biometrics.canCheckBiometrics()) return false;
    final ok = await _biometrics.authenticate(reason: reason);
    if (ok) unlock();
    return ok;
  }

  /// Resets in-memory state after the forgot-PIN wipe erased all data.
  ///
  /// The lock is gone with the data: nothing to verify against anymore.
  void handleDataWipe() {
    _backgroundedAt = null;
    unlock();
  }

  /// Records the backgrounding time; locks immediately when the
  /// auto-lock delay is immediate (0 minutes).
  Future<void> onBackgrounded() async {
    _backgroundedAt = _now;
    if (await _settings.isLockEnabled() &&
        await _settings.autoLockMinutes() == 0) {
      lock();
    }
  }

  /// Locks when the app was backgrounded longer than the auto-lock
  /// delay. No-op when already locked or the lock is disabled.
  Future<void> onForegrounded() async {
    if (state.locked) return;
    if (!await _settings.isLockEnabled()) return;
    final backgroundedAt = _backgroundedAt;
    if (backgroundedAt == null) return;
    final minutes = await _settings.autoLockMinutes();
    if (_now.difference(backgroundedAt) >= Duration(minutes: minutes)) {
      lock();
    }
  }
}

/// The app-lock state machine.
final NotifierProvider<AppLock, AppLockState> appLockProvider =
    NotifierProvider<AppLock, AppLockState>(AppLock.new);

/// Whether the app is currently locked.
///
/// The router's redirect gate reads this (reserved as a stub since
/// Phase 0, wired for real in Phase 7).
final Provider<bool> appLockedProvider = Provider<bool>(
  (ref) => ref.watch(appLockProvider).locked,
);

/// Whether the app lock is enabled; false while the setting is missing.
final StreamProvider<bool> lockEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(lockSettingsProvider).watchLockEnabled(),
);

/// The auto-lock delay in minutes; the default while the setting is
/// missing.
final StreamProvider<int> autoLockMinutesProvider = StreamProvider<int>(
  (ref) => ref.watch(lockSettingsProvider).watchAutoLockMinutes(),
);

/// Whether biometric unlock is enabled; false while the setting is
/// missing.
final StreamProvider<bool> biometricUnlockEnabledProvider =
    StreamProvider<bool>(
      (ref) => ref.watch(lockSettingsProvider).watchBiometricUnlockEnabled(),
    );

/// Whether the device can do biometric auth right now (hardware present
/// and at least one biometric enrolled).
///
/// The settings UI hides the biometric toggle when this is false.
final FutureProvider<bool> biometricAvailableProvider = FutureProvider<bool>(
  (ref) => ref.watch(biometricAuthProvider).canCheckBiometrics(),
);

/// Where to navigate after a successful unlock.
///
/// The router redirect stores the originally requested location here when
/// it bounces a deep link to `/lock`; the lock screen consumes it on
/// unlock so deep links land where they were headed.
final StateProvider<String?> postUnlockLocationProvider =
    StateProvider<String?>((ref) => null);
