import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Biometric authentication seam.
///
/// The PIN is always the fallback: biometrics is an unlock shortcut, and
/// devices without enrolled biometrics degrade to PIN-only (the UI hides
/// the biometric option when [canCheckBiometrics] is false).
abstract class BiometricAuth {
  /// Whether the device can do biometric auth right now (hardware
  /// present and at least one biometric enrolled).
  Future<bool> canCheckBiometrics();

  /// Prompts the OS biometric dialog with [reason] shown to the user.
  ///
  /// Returns true when the user authenticated; false on cancel, failure,
  /// or lockout.
  Future<bool> authenticate({required String reason});
}

/// [BiometricAuth] backed by `local_auth`.
///
/// Uses biometric-only prompts (`biometricOnly: true` — no device-PIN
/// fallback inside the OS dialog; the app's own PIN is the fallback) and
/// `stickyAuth` so the dialog survives brief backgrounding. Platform
/// errors degrade to false — a failing biometric stack must never crash
/// the lock screen.
class LocalAuthBiometricAuth implements BiometricAuth {
  /// Creates the wrapper on [auth] (a default instance when omitted).
  new([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> canCheckBiometrics() async {
    try {
      return await _auth.canCheckBiometrics;
    } on PlatformException catch (e) {
      debugPrint('BiometricAuth: canCheckBiometrics failed: $e');
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      // biometricOnly: no device-PIN/pattern fallback inside the OS
      // dialog — the app PIN is the explicit fallback, offered by the
      // lock screen itself. persistAcrossBackgrounding: retry the auth
      // on foreground instead of failing when backgrounded mid-prompt.
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException catch (e) {
      debugPrint('BiometricAuth: authenticate failed: $e');
      return false;
    }
  }
}

/// Controllable [BiometricAuth] for tests.
class FakeBiometricAuth implements BiometricAuth {
  /// Creates the fake with canned results.
  new({this.canCheckResult = true, this.authenticateResult = true});

  /// Result of [canCheckBiometrics].
  bool canCheckResult;

  /// Result of [authenticate].
  bool authenticateResult;

  /// How many times [authenticate] was called.
  int authenticateCalls = 0;

  @override
  Future<bool> canCheckBiometrics() async => canCheckResult;

  @override
  Future<bool> authenticate({required String reason}) async {
    authenticateCalls++;
    return authenticateResult;
  }
}

/// The app's [BiometricAuth].
///
/// Override with [FakeBiometricAuth] in tests — the real plugin has no
/// implementation on the test VM.
final Provider<BiometricAuth> biometricAuthProvider = Provider<BiometricAuth>(
  (ref) => LocalAuthBiometricAuth(),
);
