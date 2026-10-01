import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/routing/app_router.dart';
import 'package:budgetwise/features/recurring/presentation/upcoming_bills_screen.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/security/presentation/lock_screen.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// An [AppLock] whose locked state the test controls directly.
class _ControllableAppLock extends AppLock {
  @override
  AppLockState build() {
    return const AppLockState(locked: true, initialized: true);
  }
}

void main() {
  group('app lock router gate', () {
    testWidgets('deep link while locked bounces to /lock and remembers it', (
      tester,
    ) async {
      final db = openTestDatabase();
      late ProviderContainer container;
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              appLockProvider.overrideWith(_ControllableAppLock.new),
            ],
            child: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const BudgetWiseApp();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Sanity: the controllable lock starts locked, so we land on /lock.
        expect(find.byType(LockScreen), findsOneWidget);

        container.read(appRouterProvider).go('/bills');
        await tester.pumpAndSettle();

        expect(find.byType(LockScreen), findsOneWidget);
        expect(find.byType(UpcomingBillsScreen), findsNothing);
        expect(container.read(postUnlockLocationProvider), '/bills');
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('unlocking clears the gate (redirect to /)', (tester) async {
      final db = openTestDatabase();
      late ProviderContainer container;
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              appLockProvider.overrideWith(_ControllableAppLock.new),
            ],
            child: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const BudgetWiseApp();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(LockScreen), findsOneWidget);
        // The cold-start '/' → '/lock' bounce remembers '/'.
        expect(container.read(postUnlockLocationProvider), '/');

        container.read(appLockProvider.notifier).unlock();
        await tester.pumpAndSettle();

        // The router gate opens; the LockScreen itself consumes the stored
        // deep link (covered in lock_screen_test.dart via PIN entry).
        expect(find.byType(LockScreen), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
