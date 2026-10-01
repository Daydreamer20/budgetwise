import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../core/database/test_database.dart';

/// Pumps [child] on an in-memory database with the month-start day set to
/// [monthStartDay].
Future<AppDatabase> _pumpScreen(
  WidgetTester tester,
  Widget child, {
  required int monthStartDay,
}) async {
  final db = openTestDatabase();
  final setup = SetupSettings(db.settingsDao);
  await setup.setSetupComplete();
  await setup.setMonthStartDay(monthStartDay);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

/// Releases the database after the test body.
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Reads the dashboard total [kind] ('income'|'expense'|'net') value text
/// for USD from the totals card.
String _dashTotal(WidgetTester tester, String kind) {
  final row = find.byKey(Key('dashTotal-$kind-USD'));
  expect(row, findsOneWidget);
  final texts = find.descendant(of: row, matching: find.byType(Text));
  return tester.widget<Text>(texts.at(1)).data!;
}

void main() {
  group('month-start-day wiring', () {
    testWidgets('dashboard current period honors the month-start day', (
      tester,
    ) async {
      final db = await _pumpScreen(
        tester,
        const DashboardScreen(),
        monthStartDay: 15,
      );
      try {
        final accountId = await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        final now = DateTime.now();
        final period = monthlyPeriod(now, monthStartDay: 15);
        // A date inside the 15th-anchored period but outside the calendar
        // month containing today — only the wired period math includes it.
        final anchor = now.day < 15 ? period.start : period.end;
        expect(
          anchor.month == now.month,
          isFalse,
          reason: 'test fixture sanity: anchor must be outside the month',
        );
        await db.transactionsDao.createTransaction(
          type: TransactionType.income,
          amountMinor: 5000,
          currencyCode: 'USD',
          accountId: accountId,
          occurredAt: anchor,
        );
        await tester.pumpAndSettle();

        final expected = formatMoney(
          const Money(minorUnits: 5000, currencyCode: 'USD'),
          locale: 'en_US',
        );
        expect(_dashTotal(tester, 'income'), expected);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('transaction list month header honors the month-start day', (
      tester,
    ) async {
      final db = await _pumpScreen(
        tester,
        const TransactionsScreen(),
        monthStartDay: 15,
      );
      try {
        final period = monthlyPeriod(DateTime.now(), monthStartDay: 15);
        final expectedLabel = DateFormat.yMMM('en_US').format(period.start);
        expect(find.byKey(const Key('monthLabel')), findsOneWidget);
        expect(find.text(expectedLabel), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('month-start day change re-anchors the dashboard', (
      tester,
    ) async {
      final db = await _pumpScreen(
        tester,
        const DashboardScreen(),
        monthStartDay: 1,
      );
      try {
        final accountId = await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        final now = DateTime.now();
        final period = monthlyPeriod(now, monthStartDay: 15);
        final anchor = now.day < 15 ? period.start : period.end;
        expect(anchor.month == now.month, isFalse);
        await db.transactionsDao.createTransaction(
          type: TransactionType.income,
          amountMinor: 5000,
          currencyCode: 'USD',
          accountId: accountId,
          occurredAt: anchor,
        );
        await tester.pumpAndSettle();

        // With a calendar-month period the anchored income is excluded...
        final zero = formatMoney(
          const Money(minorUnits: 0, currencyCode: 'USD'),
          locale: 'en_US',
        );
        expect(_dashTotal(tester, 'income'), zero);

        // ...and flipping the setting to 15 re-anchors without a rebuild.
        await SetupSettings(db.settingsDao).setMonthStartDay(15);
        await tester.pumpAndSettle();
        final expected = formatMoney(
          const Money(minorUnits: 5000, currencyCode: 'USD'),
          locale: 'en_US',
        );
        expect(_dashTotal(tester, 'income'), expected);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
