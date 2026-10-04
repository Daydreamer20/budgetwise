import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/budgets/presentation/archived_budgets_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Pumps [ArchivedBudgetsScreen] on [db].
Future<void> _pumpScreen(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ArchivedBudgetsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<String> _seedArchivedBudget(AppDatabase db) async {
  final service = BudgetService(db);
  final id = await service.createBudget(
    BudgetDraft(
      name: 'Groceries',
      scope: BudgetScope.overall,
      amountMinor: 50000,
      currencyCode: 'PHP',
      periodType: BudgetPeriodType.monthly,
      anchorStartDate: DateTime(2026, 9),
    ),
  );
  await service.setBudgetArchived(id, archived: true);
  return id;
}

void main() {
  group('ArchivedBudgetsScreen', () {
    testWidgets('lists the archived budget', (tester) async {
      final db = openTestDatabase();
      try {
        final id = await _seedArchivedBudget(db);
        await _pumpScreen(tester, db);
        expect(find.byKey(Key('archivedBudget-$id')), findsOneWidget);
        expect(find.text('Groceries'), findsOneWidget);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('empty state when nothing is archived', (tester) async {
      final db = openTestDatabase();
      try {
        await _pumpScreen(tester, db);
        final context = tester.element(find.byType(ArchivedBudgetsScreen));
        final l10n = AppLocalizations.of(context)!;
        expect(find.text(l10n.budgetArchivedEmpty), findsOneWidget);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('unarchive removes the row live', (tester) async {
      final db = openTestDatabase();
      try {
        final id = await _seedArchivedBudget(db);
        await _pumpScreen(tester, db);
        expect(find.byKey(Key('archivedBudget-$id')), findsOneWidget);
        await tester.tap(find.byKey(Key('unarchiveBudget-$id')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('archivedBudget-$id')), findsNothing);
        final context = tester.element(find.byType(ArchivedBudgetsScreen));
        final l10n = AppLocalizations.of(context)!;
        expect(find.text(l10n.budgetArchivedEmpty), findsOneWidget);
      } finally {
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
