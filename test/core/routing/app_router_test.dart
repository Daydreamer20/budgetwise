import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/routing/app_router.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_screen.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/recurring/presentation/upcoming_bills_screen.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/app_lock.dart';
import 'package:budgetwise/features/setup/data/setup_providers.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/setup/presentation/setup_wizard_screen.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../database/test_database.dart';

/// An [AppLock] that stays locked forever: it never schedules the initial
/// state resolution, so the lock gate never opens.
class _NeverUnlockingAppLock extends AppLock {
  @override
  AppLockState build() => const AppLockState(locked: true, initialized: true);
}

/// Pumps the full app inside a [ProviderScope] with an in-memory database.
///
/// The setup wizard is marked complete on the fixture database so the
/// router lands on the dashboard; the wizard flow itself is covered in
/// `test/features/setup/`.
Future<void> pumpApp(WidgetTester tester) async {
  final db = openTestDatabase();
  try {
    await SetupSettings(db.settingsDao).setSetupComplete();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const BudgetWiseApp(),
      ),
    );
    await tester.pumpAndSettle();
    // App bar title + bottom-nav label.
    expect(find.text('Dashboard'), findsWidgets);
  } finally {
    await tester.pumpWidget(Container());
    await tester.pump(const Duration(milliseconds: 10));
    await db.close();
  }
}

void main() {
  group('AppRouter', () {
    testWidgets('shows the dashboard tab initially', (tester) async {
      await pumpApp(tester);
    });

    testWidgets('navigates between bottom-nav tabs', (tester) async {
      // The transactions tab streams from the database; use an in-memory
      // one like the quick-add test does.
      final db = openTestDatabase();
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Transactions'));
        await tester.pumpAndSettle();
        expect(find.text('Transactions'), findsWidgets);

        await tester.tap(find.text('Budgets'));
        await tester.pumpAndSettle();
        expect(find.text('Budgets'), findsWidgets);

        await tester.tap(find.text('Reports'));
        await tester.pumpAndSettle();
        expect(find.text('Reports'), findsWidgets);

        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(find.text('Dashboard'), findsWidgets);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('center + opens the quick-add sheet modally', (tester) async {
      // The real sheet needs a database; use an in-memory one.
      final db = openTestDatabase();
      await SetupSettings(db.settingsDao).setSetupComplete();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const BudgetWiseApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsOneWidget);

      // Dismiss via the modal barrier.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsNothing);

      // Still on the dashboard tab after dismissing.
      expect(find.text('Dashboard'), findsWidgets);

      await tester.pumpWidget(Container());
      await tester.pump(const Duration(milliseconds: 10));
      await db.close();
    });

    testWidgets('redirects to the setup wizard when it is incomplete', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              setupCompleteProvider.overrideWith((ref) => Stream.value(false)),
            ],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SetupWizardScreen), findsOneWidget);
        expect(find.text('Dashboard'), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('shows the setup wizard on a fresh database', (tester) async {
      // No fixture writes: setupCompleted is unset, so the router must
      // land on the wizard.
      final db = openTestDatabase();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SetupWizardScreen), findsOneWidget);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('redirects to the lock screen when locked', (tester) async {
      final db = openTestDatabase();
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              // The router reads the AppLock state machine directly, so the
              // override targets appLockProvider (with a notifier that never
              // resolves, keeping the cold-start locked state).
              appLockProvider.overrideWith(_NeverUnlockingAppLock.new),
            ],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Locked'), findsWidgets);
        expect(find.text('Dashboard'), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    test('branch/destination index mapping is consistent', () {
      expect(ScaffoldWithNavBar.branchForDestination(0), 0);
      expect(ScaffoldWithNavBar.branchForDestination(1), 1);
      expect(ScaffoldWithNavBar.branchForDestination(3), 2);
      expect(ScaffoldWithNavBar.branchForDestination(4), 3);

      expect(ScaffoldWithNavBar.destinationForBranch(0), 0);
      expect(ScaffoldWithNavBar.destinationForBranch(1), 1);
      expect(ScaffoldWithNavBar.destinationForBranch(2), 3);
      expect(ScaffoldWithNavBar.destinationForBranch(3), 4);
    });

    testWidgets('reports calendar entry navigates to the calendar screen', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Reports'));
        await tester.pumpAndSettle();
        expect(find.byType(ReportsScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('reportsCalendarEntry')));
        await tester.pumpAndSettle();
        expect(find.byType(CalendarScreen), findsOneWidget);
        expect(find.byType(ReportsScreen), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('/bills deep link shows the upcoming bills screen', (
      tester,
    ) async {
      // A bill-reminder notification tap routes here (Task 8 wires the
      // payload → route mapping); the route itself must resolve.
      final db = openTestDatabase();
      try {
        await SetupSettings(db.settingsDao).setSetupComplete();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const BudgetWiseApp(),
          ),
        );
        await tester.pumpAndSettle();

        GoRouter.of(tester.element(find.byType(DashboardScreen))).go('/bills');
        await tester.pumpAndSettle();

        expect(find.byType(UpcomingBillsScreen), findsOneWidget);
        expect(find.text('Upcoming bills'), findsOneWidget);
        // The dashboard tab stays selected under the nested route.
        expect(find.byType(DashboardScreen), findsNothing);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
