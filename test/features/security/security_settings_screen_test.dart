import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/data/biometric_auth.dart';
import 'package:budgetwise/features/security/data/lock_settings.dart';
import 'package:budgetwise/features/security/data/pin_store.dart';
import 'package:budgetwise/features/security/presentation/pin_setup_sheet.dart';
import 'package:budgetwise/features/security/presentation/security_settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// An [AppLock] that starts unlocked and initialized.
class _UnlockedAppLock extends AppLock {
  @override
  AppLockState build() {
    return const AppLockState(locked: false, initialized: true);
  }
}

void main() {
  group('SecuritySettingsScreen', () {
    late ProviderContainer container;

    Future<void> pumpScreen(WidgetTester tester, AppDatabase db) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            pinStoreProvider.overrideWithValue(InMemoryPinStore()),
            biometricAuthProvider.overrideWithValue(FakeBiometricAuth()),
            appLockProvider.overrideWith(_UnlockedAppLock.new),
          ],
          child: Builder(
            builder: (context) {
              container = ProviderScope.containerOf(context);
              return const MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: SecuritySettingsScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('lock switch starts off and opens the PIN setup sheet', (
      tester,
    ) async {
      final db = openTestDatabase();
      // Use a tall viewport so the settings list lays out without overflow.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        await pumpScreen(tester, db);

        final switchTile = tester.widget<SwitchListTile>(
          find.byKey(const Key('securityLockSwitch')),
        );
        expect(switchTile.value, isFalse);
        // Auto-lock options are hidden while the lock is disabled.
        expect(find.byKey(const Key('securityAutoLock-5')), findsNothing);

        await tester.tap(find.byKey(const Key('securityLockSwitch')));
        await tester.pumpAndSettle();
        expect(find.byType(PinSetupSheet), findsOneWidget);

        // Note: completing the PIN setup (entering + confirming) runs
        // PBKDF2, which does not complete in the widget test's FakeAsync
        // zone. The PIN setup logic is covered in app_lock_test.dart.
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('auto-lock radio persists the chosen delay', (tester) async {
      final db = openTestDatabase();
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        await pumpScreen(tester, db);
        await container
            .read(lockSettingsProvider)
            .setLockEnabled(enabled: true);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('securityAutoLock-5')));
        await tester.pumpAndSettle();

        expect(await container.read(lockSettingsProvider).autoLockMinutes(), 5);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('biometric switch toggles the setting', (tester) async {
      final db = openTestDatabase();
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      try {
        await pumpScreen(tester, db);
        await container
            .read(lockSettingsProvider)
            .setLockEnabled(enabled: true);
        await tester.pumpAndSettle();

        final switchTile = tester.widget<SwitchListTile>(
          find.byKey(const Key('securityBiometricsSwitch')),
        );
        expect(switchTile.value, isFalse);

        await tester.tap(find.byKey(const Key('securityBiometricsSwitch')));
        await tester.pumpAndSettle();

        expect(
          await container.read(lockSettingsProvider).isBiometricUnlockEnabled(),
          isTrue,
        );
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
