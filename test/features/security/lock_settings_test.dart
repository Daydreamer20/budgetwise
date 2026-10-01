import 'dart:async';
import 'dart:convert';

import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  group('LockSettings', () {
    late ProviderContainer container;
    late LockSettings settings;

    setUp(() {
      final db = openTestDatabase();
      addTearDown(db.close);
      container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      settings = container.read(lockSettingsProvider);
    });

    /// Collects the first data emission of a stream provider.
    Future<bool> firstBool(StreamProvider<bool> provider) {
      final completer = Completer<bool>();
      container
        ..listen(provider, (_, next) {
          if (!completer.isCompleted) {
            switch (next) {
              case AsyncData(:final value):
                completer.complete(value);
              case _:
                break;
            }
          }
        })
        ..read(provider);
      return completer.future.timeout(const Duration(seconds: 5));
    }

    /// Collects the first data emission of an int stream provider.
    Future<int> firstInt(StreamProvider<int> provider) {
      final completer = Completer<int>();
      container
        ..listen(provider, (_, next) {
          if (!completer.isCompleted) {
            switch (next) {
              case AsyncData(:final value):
                completer.complete(value);
              case _:
                break;
            }
          }
        })
        ..read(provider);
      return completer.future.timeout(const Duration(seconds: 5));
    }

    test('lock defaults to disabled', () async {
      expect(await settings.isLockEnabled(), isFalse);
      expect(await firstBool(lockEnabledProvider), isFalse);
    });

    test('lock enabled flag round-trips', () async {
      await settings.setLockEnabled(enabled: true);
      expect(await settings.isLockEnabled(), isTrue);
      expect(await firstBool(lockEnabledProvider), isTrue);

      await settings.setLockEnabled(enabled: false);
      expect(await settings.isLockEnabled(), isFalse);
    });

    test('corrupt lock-enabled value falls back to false', () async {
      await container
          .read(appDatabaseProvider)
          .settingsDao
          .setValue(LockSettingKeys.lockEnabled, 'not-json');
      expect(await settings.isLockEnabled(), isFalse);
    });

    test('auto-lock defaults to immediate (0)', () async {
      expect(await settings.autoLockMinutes(), defaultAutoLockMinutes);
      expect(defaultAutoLockMinutes, 0);
      expect(await firstInt(autoLockMinutesProvider), defaultAutoLockMinutes);
    });

    test('auto-lock accepts only the supported options', () async {
      for (final minutes in autoLockMinuteOptions) {
        await settings.setAutoLockMinutes(minutes);
        expect(await settings.autoLockMinutes(), minutes);
      }
      expect(
        () => settings.setAutoLockMinutes(2),
        throwsA(isA<LockSettingsException>()),
      );
      expect(
        () => settings.setAutoLockMinutes(-1),
        throwsA(isA<LockSettingsException>()),
      );
    });

    test('invalid stored auto-lock value falls back to the default', () async {
      final dao = container.read(appDatabaseProvider).settingsDao;
      await dao.setValue(LockSettingKeys.autoLockMinutes, jsonEncode(42));
      expect(await settings.autoLockMinutes(), defaultAutoLockMinutes);

      await dao.setValue(LockSettingKeys.autoLockMinutes, 'corrupt');
      expect(await settings.autoLockMinutes(), defaultAutoLockMinutes);
    });

    test('biometric unlock defaults to disabled and round-trips', () async {
      expect(await settings.isBiometricUnlockEnabled(), isFalse);

      await settings.setBiometricUnlockEnabled(enabled: true);
      expect(await settings.isBiometricUnlockEnabled(), isTrue);
      expect(await firstBool(biometricUnlockEnabledProvider), isTrue);

      await settings.setBiometricUnlockEnabled(enabled: false);
      expect(await settings.isBiometricUnlockEnabled(), isFalse);
    });
  });
}
