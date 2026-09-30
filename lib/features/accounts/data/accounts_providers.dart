import 'dart:async';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/accounts_dao.dart';
import 'package:budgetwise/core/database/daos/transactions_dao.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// AccountsDao from the app database.
///
/// UI reads accounts through the stream providers below, never this
/// directly.
final Provider<AccountsDao> accountsDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).accountsDao,
);

/// TransactionsDao from the app database.
final Provider<TransactionsDao> transactionsDaoProvider = Provider(
  (ref) => ref.watch(appDatabaseProvider).transactionsDao,
);

/// Active accounts, ordered by sortOrder then name.
final accountsStreamProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(accountsDaoProvider).watchAccounts();
});

/// Archived accounts, ordered by sortOrder then name.
final StreamProvider<List<Account>> archivedAccountsStreamProvider =
    StreamProvider<List<Account>>((ref) {
      return ref
          .watch(accountsDaoProvider)
          .watchAccounts(includeArchived: true)
          .map((accounts) => accounts.where((a) => a.isArchived).toList());
    });

/// Derived balance of one account, keyed by account ID.
///
/// Reactive to both account-row and transaction changes. Emits nothing
/// until the account row exists.
final StreamProviderFamily<Money, String> accountBalanceProvider =
    StreamProvider.family<Money, String>((ref, accountId) {
      final db = ref.watch(appDatabaseProvider);
      return db.accountsDao.watchAccountById(accountId).asyncExpand((account) {
        if (account == null) return const Stream<Money>.empty();
        return db.transactionsDao
            .watchTransactionsForAccount(accountId)
            .map((txs) => AccountBalance.of(account, txs));
      });
    });

/// Net worth grouped by currency across active accounts.
///
/// Per-currency totals: without exchange-rate data a single mixed-currency
/// number would be meaningless, so each currency gets its own total.
///
/// The accounts and transactions streams are combined manually (not with
/// asyncExpand): rapidly switching the inner subscription when accounts
/// change can lose emissions from drift's watch queries.
final netWorthProvider = StreamProvider<Map<String, Money>>((ref) {
  final db = ref.watch(appDatabaseProvider);

  Map<String, Money> totalsFor(List<Account> accounts, List<Transaction> txs) {
    final totals = <String, Money>{};
    for (final account in accounts) {
      final legs = txs.where(
        (t) => t.accountId == account.id || t.toAccountId == account.id,
      );
      final balance = AccountBalance.of(account, legs);
      totals.update(
        account.currencyCode,
        (m) => m + balance,
        ifAbsent: () => balance,
      );
    }
    return totals;
  }

  final controller = StreamController<Map<String, Money>>();
  List<Account>? latestAccounts;
  List<Transaction>? latestTxs;

  void emitIfReady() {
    final accounts = latestAccounts;
    final txs = latestTxs;
    if (accounts != null && txs != null) {
      controller.add(totalsFor(accounts, txs));
    }
  }

  final accountsSub = db.accountsDao.watchAccounts().listen((accounts) {
    latestAccounts = accounts;
    emitIfReady();
  });
  final txsSub = db.transactionsDao.watchTransactions().listen((txs) {
    latestTxs = txs;
    emitIfReady();
  });

  ref.onDispose(() async {
    await accountsSub.cancel();
    await txsSub.cancel();
    await controller.close();
  });

  return controller.stream;
});
