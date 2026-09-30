import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/features/accounts/presentation/accounts_screen.dart';
import 'package:budgetwise/features/accounts/presentation/archived_accounts_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Pumps [AccountsScreen] with an in-memory database; returns the database.
Future<AppDatabase> pumpAccountsScreen(WidgetTester tester) async {
  final db = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AccountsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

/// Runs a widget test against [AccountsScreen], releasing the database when
/// the test body finishes.
///
/// Cleanup must happen inside the test body, in this order: unmount the
/// widget tree (so Riverpod cancels its drift subscriptions, which makes
/// drift schedule an internal zero-duration timer), elapse the fake clock
/// (so that timer fires), then close the database. The test binding
/// unmounts the tree again and checks for pending timers after the body
/// returns, so leaving any of these steps out fails the test.
void testAccountsScreen(
  String description,
  Future<void> Function(WidgetTester tester, AppDatabase db) body,
) {
  testWidgets(description, (tester) async {
    final db = await pumpAccountsScreen(tester);
    try {
      await body(tester, db);
    } finally {
      await tester.pumpWidget(Container());
      await tester.pump(const Duration(milliseconds: 10));
      await db.close();
    }
  });
}

Future<String> _createAccount(
  AppDatabase db,
  String name, {
  int openingBalanceMinor = 0,
}) {
  return db.accountsDao.createAccount(
    name: name,
    type: AccountType.cash,
    currencyCode: 'PHP',
    openingBalanceMinor: openingBalanceMinor,
  );
}

void main() {
  group('AccountsScreen', () {
    testAccountsScreen('shows the empty state with no accounts', (
      tester,
      db,
    ) async {
      expect(find.text('Accounts'), findsWidgets);
      expect(find.text('No accounts yet'), findsOneWidget);
      expect(
        find.text('Add your first account to start tracking your money.'),
        findsOneWidget,
      );
    });

    testAccountsScreen('creates an account via the editor sheet', (
      tester,
      db,
    ) async {
      await tester.tap(find.byTooltip('Add account'));
      await tester.pumpAndSettle();
      expect(find.text('Add account'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('accountNameField')),
        'Wallet',
      );
      await tester.enterText(
        find.byKey(const Key('accountCurrencyField')),
        'PHP',
      );
      await tester.enterText(
        find.byKey(const Key('accountBalanceField')),
        '1000',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Wallet'), findsOneWidget);
      // Tile balance + net-worth header show the same total.
      expect(find.text('₱1,000.00'), findsWidgets);
      expect(find.text('Net worth'), findsOneWidget);
    });

    testAccountsScreen('rejects an unknown currency code', (tester, db) async {
      await tester.tap(find.byTooltip('Add account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('accountNameField')),
        'Wallet',
      );
      await tester.enterText(
        find.byKey(const Key('accountCurrencyField')),
        'XX1',
      );
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.text('Enter a valid 3-letter currency code'), findsOneWidget);
      // Sheet stays open; nothing was created.
      expect(find.text('Add account'), findsOneWidget);
    });

    testAccountsScreen('edits an account name', (tester, db) async {
      await _createAccount(db, 'Wallet', openingBalanceMinor: 100000);
      await tester.pumpAndSettle();
      expect(find.text('Wallet'), findsOneWidget);

      await tester.tap(find.text('Wallet'));
      await tester.pumpAndSettle();
      expect(find.text('Edit account'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('accountNameField')),
        'Petty cash',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Petty cash'), findsOneWidget);
      expect(find.text('Wallet'), findsNothing);
    });

    testAccountsScreen('archiving hides the account from the list', (
      tester,
      db,
    ) async {
      await _createAccount(db, 'Wallet');
      await tester.pumpAndSettle();
      expect(find.text('Wallet'), findsOneWidget);

      await tester.tap(find.byTooltip('Archive'));
      await tester.pumpAndSettle();

      expect(find.text('Wallet'), findsNothing);
      expect(find.text('No accounts yet'), findsOneWidget);
    });

    // Reorder persistence (sortOrder rewrite) is covered at the DAO level by
    // the reorderAccounts test. A widget-level reorder is not exercised
    // here: driving ReorderableListView items to new positions (by drag or
    // by invoking onReorderItem and pumping the stream update) makes
    // SliverReorderableList's keep-alive bookkeeping race with test
    // unmounting, hanging the test run. The drag gesture itself is
    // framework behavior; this verifies the list is wired for reordering.
    testAccountsScreen('offers drag handles for reordering', (
      tester,
      db,
    ) async {
      await _createAccount(db, 'First');
      await _createAccount(db, 'Second');
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.drag_handle), findsNWidgets(2));
      final listView = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      expect(listView.onReorderItem, isNotNull);
    });

    testAccountsScreen('net worth totals balances across accounts', (
      tester,
      db,
    ) async {
      await _createAccount(db, 'Wallet', openingBalanceMinor: 100000);
      await _createAccount(db, 'Savings', openingBalanceMinor: 50000);
      await tester.pumpAndSettle();

      expect(find.text('Net worth'), findsOneWidget);
      // The net-worth total derives from a nested stream (accounts ->
      // transactions); allow extra pump cycles for the isolate round-trip.
      for (
        var i = 0;
        i < 10 && find.text('₱1,500.00').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('₱1,500.00'), findsOneWidget);
    });
  });

  group('ArchivedAccountsScreen', () {
    testWidgets('lists archived accounts and unarchives them', (tester) async {
      final db = openTestDatabase();
      try {
        final id = await _createAccount(db, 'Old wallet');
        await db.accountsDao.setAccountArchived(id, archived: true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: ArchivedAccountsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Archived'), findsWidgets);
        expect(find.text('Old wallet'), findsOneWidget);

        await tester.tap(find.byTooltip('Unarchive'));
        await tester.pumpAndSettle();

        expect(find.text('Old wallet'), findsNothing);
      } finally {
        // Release in the order documented on testAccountsScreen: unmount,
        // elapse, close.
        await tester.pumpWidget(Container());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
