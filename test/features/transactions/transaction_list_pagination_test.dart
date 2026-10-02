import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds [count] same-day expenses and pumps the transactions screen.
///
/// The list's rows are month-paginated by the loaded-months notifier, but a
/// single heavy month (e.g. a large import) can hold thousands of rows — the
/// rows must build lazily so the first frame doesn't jank, while tiles stay
/// tappable and the trailing "load older" button stays reachable.
Future<(AppDatabase, List<String>)> _pumpHeavyMonth(
  WidgetTester tester, {
  int count = 150,
}) async {
  final db = openTestDatabase();
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  final today = dateOnly(DateTime.now());
  final ids = <String>[];
  await db.transaction(() async {
    for (var i = 0; i < count; i++) {
      ids.add(
        await db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 100 + i,
          currencyCode: 'USD',
          accountId: accountId,
          occurredAt: today,
          categoryId: categoryId,
          payee: 'bulk-$i',
        ),
      );
    }
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TransactionsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db, ids);
}

/// Releases the database after the test body (unmount first so drift's
/// stream teardown can't hang fake-async cleanup).
Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('transaction list pagination', () {
    testWidgets('heavy month renders; lazily built tiles stay tappable', (
      tester,
    ) async {
      final (db, ids) = await _pumpHeavyMonth(tester);
      try {
        expect(find.text('Today'), findsOneWidget);

        // A tile built on demand by the lazy list still opens its sheet.
        final tile = find.byKey(Key('txTile-${ids.last}'));
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();

        expect(find.byType(TransactionDetailSheet), findsOneWidget);
        expect(find.text('bulk-149'), findsWidgets);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('load-older button stays reachable at the end of the list', (
      tester,
    ) async {
      final (db, _) = await _pumpHeavyMonth(tester);
      try {
        await tester.scrollUntilVisible(
          find.byKey(const Key('loadOlderButton')),
          500,
        );
        expect(find.byKey(const Key('loadOlderButton')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
