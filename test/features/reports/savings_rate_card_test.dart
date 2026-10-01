import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/presentation/savings_rate_card.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

/// Seeds one USD account and one income + one expense transaction in each
/// of the current and previous month-start-day months (month-start day 1).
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
  final salary = await db.categoriesDao.createCategory(
    name: 'Salary',
    kind: CategoryKind.income,
  );

  final today = dateOnly(DateTime.now());
  final thisMonth = monthlyPeriod(today);
  final lastMonth = previousMonthlyPeriod(thisMonth);

  Future<void> tx({
    required TransactionType type,
    required int amountMinor,
    required DateTime occurredAt,
    required String categoryId,
  }) => db.transactionsDao.createTransaction(
    type: type,
    amountMinor: amountMinor,
    currencyCode: 'USD',
    accountId: accountId,
    categoryId: categoryId,
    occurredAt: occurredAt,
  );

  // This month: 40000/50000 = 80.0%.
  await tx(
    type: TransactionType.income,
    amountMinor: 50000,
    occurredAt: thisMonth.start,
    categoryId: salary,
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 10000,
    occurredAt: thisMonth.start,
    categoryId: food,
  );
  // Last month: -15000/30000 = -50.0%.
  await tx(
    type: TransactionType.income,
    amountMinor: 30000,
    occurredAt: lastMonth.start,
    categoryId: salary,
  );
  await tx(
    type: TransactionType.expense,
    amountMinor: 45000,
    occurredAt: lastMonth.start,
    categoryId: food,
  );
}

/// Pumps just the savings-rate card on the in-memory [db].
Future<void> _pumpCard(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        // The card's provider derives from the reports providers, which
        // read the month-start day through this provider.
        reportsMonthStartDayProvider.overrideWithValue(1),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SavingsRateCard()),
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

void main() {
  group('SavingsRateCard', () {
    testWidgets('shows the overall rate and per-month rows', (tester) async {
      final db = openTestDatabase();
      try {
        await _seedTwoMonths(db);
        await _pumpCard(tester, db);

        expect(find.text('Net savings rate'), findsOneWidget);
        // Overall: 25000/80000 = 31.25% -> "31.2%".
        final overall = find.byKey(const Key('savingsRateOverall'));
        expect(overall, findsOneWidget);
        expect(tester.widget<Text>(overall).data, '31.2%');

        final today = dateOnly(DateTime.now());
        final thisMonth = monthlyPeriod(today);
        final lastMonth = previousMonthlyPeriod(thisMonth);

        final thisRow = find.byKey(
          Key(
            'savingsRateMonth-${thisMonth.start.year}-${thisMonth.start.month}',
          ),
        );
        expect(thisRow, findsOneWidget);
        expect(
          find.descendant(
            of: thisRow,
            matching: find.text(DateFormat.yMMM('en').format(thisMonth.start)),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: thisRow, matching: find.text('80.0%')),
          findsOneWidget,
        );

        final lastRow = find.byKey(
          Key(
            'savingsRateMonth-${lastMonth.start.year}-${lastMonth.start.month}',
          ),
        );
        expect(lastRow, findsOneWidget);
        expect(
          find.descendant(of: lastRow, matching: find.text('-50.0%')),
          findsOneWidget,
        );
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets('zero-income months render the undefined placeholder', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        final accountId = await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        final food = await db.categoriesDao.createCategory(
          name: 'Food',
          kind: CategoryKind.expense,
        );
        final thisMonth = monthlyPeriod(dateOnly(DateTime.now()));
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 4000,
          currencyCode: 'USD',
          accountId: accountId,
          categoryId: food,
          occurredAt: thisMonth.start,
        );
        await _pumpCard(tester, db);

        // Overall and the active month are undefined: "—".
        final overall = find.byKey(const Key('savingsRateOverall'));
        expect(tester.widget<Text>(overall).data, '—');
        final row = find.byKey(
          Key(
            'savingsRateMonth-${thisMonth.start.year}-${thisMonth.start.month}',
          ),
        );
        expect(
          find.descendant(of: row, matching: find.text('—')),
          findsOneWidget,
        );
      } finally {
        await _unmount(tester, db);
      }
    });

    testWidgets('shows the empty state with no data', (tester) async {
      final db = openTestDatabase();
      try {
        await _pumpCard(tester, db);

        expect(find.text('Net savings rate'), findsOneWidget);
        expect(find.text('No data for this period yet.'), findsOneWidget);
        expect(find.byKey(const Key('savingsRateOverall')), findsNothing);
      } finally {
        await _unmount(tester, db);
      }
    });
  });
}
