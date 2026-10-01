import 'dart:typed_data';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/biometric_auth.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:budgetwise/features/security/domain/pin_crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Test harness: a real [LockSettings] on an in-memory DB, an in-memory
/// PIN store, a controllable biometric fake, and a mutable fake clock.
class AppLockHarness {
  late final ProviderContainer container;
  late final InMemoryPinStore pinStore;
  late final FakeBiometricAuth biometrics;
  DateTime now = DateTime(2026, 10, 2, 12);

  Future<void> setUp() async {
    final db = openTestDatabase();
    pinStore = InMemoryPinStore();
    biometrics = FakeBiometricAuth();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        pinStoreProvider.overrideWithValue(pinStore),
        biometricAuthProvider.overrideWithValue(biometrics),
        appLockNowProvider.overrideWithValue(() => now),
      ],
    );
  }

  Future<void> tearDown() async {
    final db = container.read(appDatabaseProvider);
    container.dispose();
    await db.close();
  }

  AppLock get notifier => container.read(appLockProvider.notifier);
  AppLockState get state => container.read(appLockProvider);

  LockSettings get settings => container.read(lockSettingsProvider);

  /// Waits for the cold-start microtask to finish resolving.
  Future<void> waitForInit() async {
    for (var i = 0; i < 100 && !state.initialized; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(state.initialized, isTrue);
  }

  /// Stores a PIN directly (skips the slow KDF) for tests that do not
  /// exercise [AppLock.setPin] itself.
  Future<void> storePin(String pin) async {
    final hash = await PinHash.hashPin(
      pin,
      salt: Uint8List.fromList(List<int>.generate(16, (i) => i)),
    );
    await pinStore.writePinHash(hash);
    await settings.setLockEnabled(enabled: true);
  }
}

void main() {
  group('AppLock', () {
    late AppLockHarness h;

    setUp(() async {
      h = AppLockHarness();
      await h.setUp();
    });
    tearDown(() => h.tearDown());

    test('cold start unlocks when the lock is disabled', () async {
      expect(h.state.locked, isTrue);
      expect(h.state.initialized, isFalse);
      await h.waitForInit();
      expect(h.state.locked, isFalse);
    });

    test('cold start stays locked when the lock is enabled', () async {
      // The AppLock microtask runs on first read; set the flag first.
      await h.settings.setLockEnabled(enabled: true);
      expect(h.state.locked, isTrue);
      expect(h.state.initialized, isFalse);
      await h.waitForInit();
      expect(h.state.locked, isTrue);
    });

    test('setPin enables the lock and unlocks', () async {
      await h.waitForInit();
      h.notifier.lock();
      await h.notifier.setPin('123456');
      expect(h.state.locked, isFalse);
      expect(await h.settings.isLockEnabled(), isTrue);
      expect(await h.pinStore.hasPin(), isTrue);
    });

    test('setPin rejects a malformed PIN', () async {
      await h.waitForInit();
      expect(
        () => h.notifier.setPin('123'),
        throwsA(isA<PinValidationException>()),
      );
      expect(await h.settings.isLockEnabled(), isFalse);
    });

    test('verifyPin unlocks on the correct PIN', () async {
      await h.storePin('123456');
      await h.waitForInit();
      h.notifier.lock();
      expect(await h.notifier.verifyPin('123456'), isTrue);
      expect(h.state.locked, isFalse);
    });

    test('verifyPin returns false for a wrong PIN and stays locked', () async {
      await h.storePin('123456');
      await h.waitForInit();
      h.notifier.lock();
      expect(await h.notifier.verifyPin('000000'), isFalse);
      expect(h.state.locked, isTrue);
    });

    test('verifyPin returns false when no PIN is stored', () async {
      await h.waitForInit();
      expect(await h.notifier.verifyPin('123456'), isFalse);
    });

    test('disableLock clears the PIN and disables the lock', () async {
      await h.storePin('123456');
      await h.waitForInit();
      expect(await h.notifier.disableLock('123456'), isTrue);
      expect(await h.settings.isLockEnabled(), isFalse);
      expect(await h.pinStore.hasPin(), isFalse);
      expect(h.state.locked, isFalse);
    });

    test('disableLock keeps the lock on a wrong PIN', () async {
      await h.storePin('123456');
      await h.waitForInit();
      expect(await h.notifier.disableLock('000000'), isFalse);
      expect(await h.settings.isLockEnabled(), isTrue);
      expect(await h.pinStore.hasPin(), isTrue);
    });

    test('changePin swaps the PIN after verifying the current one', () async {
      await h.storePin('123456');
      await h.waitForInit();
      expect(
        await h.notifier.changePin(currentPin: '123456', newPin: '654321'),
        isTrue,
      );
      h.notifier.lock();
      expect(await h.notifier.verifyPin('654321'), isTrue);
      h.notifier.lock();
      expect(await h.notifier.verifyPin('123456'), isFalse);
    });

    test('changePin returns false for a wrong current PIN', () async {
      await h.storePin('123456');
      await h.waitForInit();
      expect(
        await h.notifier.changePin(currentPin: '000000', newPin: '654321'),
        isFalse,
      );
      expect(await h.notifier.verifyPin('123456'), isTrue);
    });

    test(
      'backgrounding locks immediately when auto-lock is immediate',
      () async {
        await h.storePin('123456');
        await h.settings.setAutoLockMinutes(0);
        await h.waitForInit();
        h.notifier.unlock();
        await h.notifier.onBackgrounded();
        expect(h.state.locked, isTrue);
      },
    );

    test('foregrounding locks after the configured delay elapses', () async {
      await h.storePin('123456');
      await h.settings.setAutoLockMinutes(5);
      await h.waitForInit();
      h.notifier.unlock();

      await h.notifier.onBackgrounded();
      expect(h.state.locked, isFalse);

      h.now = h.now.add(const Duration(minutes: 6));
      await h.notifier.onForegrounded();
      expect(h.state.locked, isTrue);
    });

    test('foregrounding before the delay keeps the app unlocked', () async {
      await h.storePin('123456');
      await h.settings.setAutoLockMinutes(5);
      await h.waitForInit();
      h.notifier.unlock();

      await h.notifier.onBackgrounded();
      h.now = h.now.add(const Duration(minutes: 4));
      await h.notifier.onForegrounded();
      expect(h.state.locked, isFalse);
    });

    test('foregrounding is a no-op when the lock is disabled', () async {
      await h.waitForInit();
      h.notifier.unlock();
      await h.notifier.onBackgrounded();
      h.now = h.now.add(const Duration(hours: 1));
      await h.notifier.onForegrounded();
      expect(h.state.locked, isFalse);
    });

    test(
      'biometric unlock succeeds when enabled and the fake approves',
      () async {
        await h.storePin('123456');
        await h.settings.setBiometricUnlockEnabled(enabled: true);
        await h.waitForInit();
        h.notifier.lock();
        expect(await h.notifier.authenticateBiometric('reason'), isTrue);
        expect(h.state.locked, isFalse);
        expect(h.biometrics.authenticateCalls, 1);
      },
    );

    test('biometric unlock fails closed when the fake rejects', () async {
      await h.storePin('123456');
      await h.settings.setBiometricUnlockEnabled(enabled: true);
      h.biometrics.authenticateResult = false;
      await h.waitForInit();
      h.notifier.lock();
      expect(await h.notifier.authenticateBiometric('reason'), isFalse);
      expect(h.state.locked, isTrue);
    });

    test('biometric unlock is skipped when disabled', () async {
      await h.storePin('123456');
      await h.waitForInit();
      h.notifier.lock();
      expect(await h.notifier.authenticateBiometric('reason'), isFalse);
      expect(h.state.locked, isTrue);
      expect(h.biometrics.authenticateCalls, 0);
    });

    test('biometric unlock is skipped when the device cannot do it', () async {
      await h.storePin('123456');
      await h.settings.setBiometricUnlockEnabled(enabled: true);
      h.biometrics.canCheckResult = false;
      await h.waitForInit();
      h.notifier.lock();
      expect(await h.notifier.authenticateBiometric('reason'), isFalse);
      expect(h.biometrics.authenticateCalls, 0);
    });

    test('handleDataWipe unlocks after the forgot-PIN wipe', () async {
      await h.storePin('123456');
      await h.waitForInit();
      h.notifier.lock();
      h.notifier.handleDataWipe();
      expect(h.state.locked, isFalse);
    });
  });
}
