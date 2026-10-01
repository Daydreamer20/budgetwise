import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD account, one expense category, and expenses in the
/// current and previous month-start-day months (month-start day 1).
Future<void> _seedTwoMonths(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final food = await db.categoriesDao.createCategory(
    name: 'Food',
    kind: CategoryKind.expense,
  );

  final today = dateOnly(DateTime.now());
  final thisMonth = monthlyPeriod(today);
  final lastMonth = previousMonthlyPeriod(thisMonth);

  Future<void> expense({
    required int amountMinor,
    required DateTime occurredAt,
    String? payee,
  }) => db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: amountMinor,
    currencyCode: 'USD',
    accountId: accountId,
    categoryId: food,
    payee: payee,
    occurredAt: occurredAt,
  );

  await expense(
    amountMinor: 9000,
    occurredAt: thisMonth.start,
    payee: 'Big Spender',
  );
  await expense(amountMinor: 1000, occurredAt: dayAfter(thisMonth.start));
  await expense(
    amountMinor: 2000,
    occurredAt: lastMonth.start,
    payee: 'Small Spender',
  );
}

/// Pumps the full reports screen on the in-memory [db].
Future<void> _pumpReports(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        reportsMonthStartDayProvider.overrideWithValue(1),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ReportsScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Releases the database (unmount first so drift's stream teardown can't
/// hang fake-async cleanup).
Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// The insights tiles, found by key whether or not they are onstage.
/// The text finders nested inside the tile assertions below also pass
/// `skipOffstage: false`: cards added above the strip (e.g. the calendar
/// entry) can push tiles below the viewport, and the assertions are about
/// the strip's data, not its scroll position.
Finder _tile(String name) =>
    find.byKey(Key('insightTile-$name'), skipOffstage: false);

void main() {
  group('InsightsStripCard', () {
    testWidgets('strip recomputes when the report period changes', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await _seedTwoMonths(db);
        await _pumpReports(tester, db);

        // Default selection is the last 6 months: the biggest expense is
        // the 9000 'Big Spender' row, and Food totals 12000.
        expect(
          find.descendant(
            of: _tile('biggest'),
            matching: find.text('Big Spender', skipOffstage: false),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _tile('biggest'),
            matching: find.text(r'$90.00', skipOffstage: false),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _tile('topCategory'),
            matching: find.text(r'$120.00', skipOffstage: false),
          ),
          findsOneWidget,
        );

        // Switch to last month (tap before scrolling — the picker sits
        // at the top of the screen).
        await tester.tap(find.byKey(const Key('reportPeriodChip-lastMonth')));
        await tester.pumpAndSettle();

        // The strip recomputes for the new window: the biggest expense
        // is now the 2000 'Small Spender' row, and Food totals 2000.
        expect(
          find.descendant(
            of: _tile('biggest'),
            matching: find.text('Small Spender', skipOffstage: false),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _tile('biggest'),
            matching: find.text(r'$20.00', skipOffstage: false),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _tile('biggest'),
            matching: find.text('Big Spender', skipOffstage: false),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: _tile('topCategory'),
            matching: find.text(r'$20.00', skipOffstage: false),
          ),
          findsOneWidget,
        );
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets('strip shows the empty state with no transactions', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        // One account with no transactions: the currency list still
        // resolves, so the strip renders its empty state.
        await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        await _pumpReports(tester, db);

        expect(_tile('avgDaily'), findsNothing);
      } finally {
        await _unmount(tester, db);
      }
    });
  });
}
