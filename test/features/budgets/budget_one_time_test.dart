import 'package:budgetwise/app.dart';
import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

/// Pumps the full app on a fresh in-memory database and returns it.
///
/// The caller owns the returned database: close it after unmounting the
/// widget tree.
Future<AppDatabase> _pumpSeededApp(WidgetTester tester) async {
  final db = openTestDatabase();
  await SetupSettings(db.settingsDao).setSetupComplete();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const BudgetWiseApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _openBudgetsTab(WidgetTester tester) async {
  await tester.tap(find.text('Budgets'));
  await tester.pumpAndSettle();
}

/// Seeds one budget through [BudgetService] and returns its id.
Future<String> _seedBudget(AppDatabase db, BudgetDraft draft) {
  return BudgetService(db).createBudget(draft);
}

BudgetDraft _monthlyDraft({required String name, required DateTime anchor}) {
  return BudgetDraft(
    name: name,
    scope: BudgetScope.overall,
    amountMinor: 50000,
    currencyCode: 'USD',
    periodType: BudgetPeriodType.monthly,
    anchorStartDate: anchor,
  );
}

/// Taps the date-picker row [rowKey], selects [day] in the opened calendar
/// dialog, and confirms with OK.
Future<void> _pickDay(WidgetTester tester, Key rowKey, String day) async {
  await tester.ensureVisible(find.byKey(rowKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(rowKey));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Opens the date picker on [rowKey] and confirms without changing the
/// date (so the picked date equals the row's initial date).
Future<void> _confirmPickerUnchanged(WidgetTester tester, Key rowKey) async {
  await tester.ensureVisible(find.byKey(rowKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(rowKey));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _tapSave(WidgetTester tester) async {
  final saveButton = find.byKey(const Key('budgetSaveButton'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('one-time budgets', () {
    testWidgets(
      'creating a one-time budget shows its explicit range in the list',
      (tester) async {
        final db = await _pumpSeededApp(tester);
        try {
          await _openBudgetsTab(tester);
          await tester.tap(find.byKey(const Key('addBudgetButton')));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const Key('budgetNameField')),
            'Trip',
          );
          await tester.enterText(
            find.byKey(const Key('budgetAmountField')),
            '1000',
          );
          await tester.pump();
          await tester.pump();

          // Switching to the one-time period type reveals the end-date
          // row; the start-date row gains the one-time hint.
          await tester.ensureVisible(find.text('One-time'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('One-time'));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('budgetEndDateRow')), findsOneWidget);

          // Explicit range: the 1st to the 10th of the picker's month.
          await _pickDay(tester, const Key('budgetStartDateRow'), '1');
          await _pickDay(tester, const Key('budgetEndDateRow'), '10');
          await _tapSave(tester);

          final now = DateTime.now();
          final fmt = DateFormat.MMMd('en');
          final startLabel = fmt.format(DateTime(now.year, now.month));
          final endLabel = fmt.format(DateTime(now.year, now.month, 10));
          expect(
            find.text('One-time · $startLabel – $endLabel'),
            findsOneWidget,
          );
        } finally {
          await _unmount(tester, db);
        }
      },
    );

    testWidgets('one-time budgets require an end date after the start date', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      try {
        await _openBudgetsTab(tester);
        await tester.tap(find.byKey(const Key('addBudgetButton')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('budgetNameField')),
          'Trip',
        );
        await tester.enterText(
          find.byKey(const Key('budgetAmountField')),
          '100',
        );
        await tester.pump();
        await tester.pump();

        await tester.ensureVisible(find.text('One-time'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('One-time'));
        await tester.pumpAndSettle();

        // No end date at all.
        await _tapSave(tester);
        expect(
          find.text('The end date must be after the start date.'),
          findsOneWidget,
        );

        // End equal to the start (single-day range) is also rejected.
        await _confirmPickerUnchanged(tester, const Key('budgetEndDateRow'));
        await _tapSave(tester);
        expect(
          find.text('The end date must be after the start date.'),
          findsOneWidget,
        );
        expect(await db.budgetsDao.getBudgets(), isEmpty);
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets(
      'copy to next period shifts the dates and leaves the source active',
      (tester) async {
        final db = await _pumpSeededApp(tester);
        final sourceId = await _seedBudget(
          db,
          _monthlyDraft(name: 'Groceries', anchor: DateTime(2026, 10, 15)),
        );
        try {
          await _openBudgetsTab(tester);
          await tester.tap(find.byKey(Key('budgetRow-$sourceId')));
          await tester.pumpAndSettle();

          expect(
            tester
                .widget<Text>(find.byKey(const Key('budgetDetailPeriod')))
                .data,
            'Oct 2026',
          );

          await tester.tap(find.byKey(const Key('budgetMenu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Start next period'));
          await tester.pumpAndSettle();

          expect(find.text('Next period started'), findsOneWidget);
          // Navigated to the new budget: November's window.
          expect(
            tester
                .widget<Text>(find.byKey(const Key('budgetDetailPeriod')))
                .data,
            'Nov 2026',
          );

          // The source is untouched: still active, still October.
          final source = await db.budgetsDao.getBudget(sourceId);
          expect(source!.isActive, isTrue);
          expect(source.anchorStartDate, DateTime(2026, 10, 15));
          expect(await db.budgetsDao.getBudgets(), hasLength(2));
        } finally {
          await _unmount(tester, db);
        }
      },
    );

    testWidgets('copy to next period is blocked when the copy already exists', (
      tester,
    ) async {
      final db = await _pumpSeededApp(tester);
      final sourceId = await _seedBudget(
        db,
        _monthlyDraft(name: 'Groceries', anchor: DateTime(2026, 10, 15)),
      );
      try {
        await _openBudgetsTab(tester);
        await tester.tap(find.byKey(Key('budgetRow-$sourceId')));
        await tester.pumpAndSettle();

        // First copy: succeeds and navigates to the new budget.
        await tester.tap(find.byKey(const Key('budgetMenu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start next period'));
        await tester.pumpAndSettle();
        expect(find.text('Next period started'), findsOneWidget);

        // Back to the source budget and copy again: blocked.
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('budgetRow-$sourceId')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('budgetMenu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start next period'));
        await tester.pumpAndSettle();

        expect(
          find.text('A budget for the next period already exists'),
          findsOneWidget,
        );
        expect(await db.budgetsDao.getBudgets(), hasLength(2));
        // Still on the source budget's detail (October, not November).
        expect(
          tester.widget<Text>(find.byKey(const Key('budgetDetailPeriod'))).data,
          'Oct 2026',
        );
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets(
      'use as template opens the editor prefilled from the one-time budget',
      (tester) async {
        final db = await _pumpSeededApp(tester);
        final sourceId = await _seedBudget(
          db,
          BudgetDraft(
            name: 'Trip',
            scope: BudgetScope.overall,
            amountMinor: 100000,
            currencyCode: 'USD',
            periodType: BudgetPeriodType.custom,
            anchorStartDate: DateTime(2026, 9),
            customEndDate: DateTime(2026, 9, 10),
          ),
        );
        try {
          await _openBudgetsTab(tester);
          await tester.tap(find.byKey(Key('budgetRow-$sourceId')));
          await tester.pumpAndSettle();

          // The detail header shows the explicit one-time range.
          expect(
            tester
                .widget<Text>(find.byKey(const Key('budgetDetailPeriod')))
                .data,
            'One-time · Sep 1 – Sep 10',
          );

          await tester.tap(find.byKey(const Key('budgetMenu')));
          await tester.pumpAndSettle();
          // One-time budgets offer the template action instead of copy.
          expect(find.text('Use as template'), findsOneWidget);
          expect(find.text('Start next period'), findsNothing);

          await tester.tap(find.text('Use as template'));
          await tester.pumpAndSettle();

          // The editor is prefilled with the source's values.
          expect(
            tester
                .widget<TextField>(find.byKey(const Key('budgetNameField')))
                .controller!
                .text,
            'Trip',
          );
          expect(
            tester
                .widget<TextField>(find.byKey(const Key('budgetAmountField')))
                .controller!
                .text,
            '1000.00',
          );
          expect(find.byKey(const Key('budgetEndDateRow')), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const Key('budgetStartDateRow')),
              matching: find.text('9/1/2026'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const Key('budgetEndDateRow')),
              matching: find.text('9/10/2026'),
            ),
            findsOneWidget,
          );

          // Saving creates a second budget from the template.
          await _tapSave(tester);
          final budgets = await db.budgetsDao.getBudgets();
          expect(budgets, hasLength(2));
          expect(budgets.every((b) => b.name == 'Trip'), isTrue);
        } finally {
          await _unmount(tester, db);
        }
      },
    );
  });
}
