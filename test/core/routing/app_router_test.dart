import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/routing/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps the full app inside a [ProviderScope].
Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(const ProviderScope(child: BudgetWiseApp()));
  await tester.pumpAndSettle();
}

void main() {
  group('AppRouter', () {
    testWidgets('shows the dashboard tab initially', (tester) async {
      await pumpApp(tester);

      // App bar title + bottom-nav label.
      expect(find.text('Dashboard'), findsWidgets);
    });

    testWidgets('navigates between bottom-nav tabs', (tester) async {
      await pumpApp(tester);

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
    });

    testWidgets('center + opens the quick-add sheet modally', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Quick add'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Quick add'), findsNothing);

      // Still on the dashboard tab after dismissing.
      expect(find.text('Dashboard'), findsWidgets);
    });

    testWidgets('redirects to onboarding when it is incomplete', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [onboardingCompleteProvider.overrideWithValue(false)],
          child: const BudgetWiseApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Onboarding'), findsWidgets);
      expect(find.text('Dashboard'), findsNothing);
    });

    testWidgets('redirects to the lock screen when locked', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appLockedProvider.overrideWithValue(true)],
          child: const BudgetWiseApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Locked'), findsWidgets);
      expect(find.text('Dashboard'), findsNothing);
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
  });
}
