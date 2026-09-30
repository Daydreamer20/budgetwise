import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/transactions/data/transfer_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Simulates a crash after the write: thrown inside an outer transaction
/// to prove the transfer rolls back.
class SimulatedCrash implements Exception {
  /// Creates the marker exception.
  const new();
}

final _now = DateTime(2026, 10);

/// Opens a DB with a USD and a PHP cash account.
Future<({AppDatabase db, Account usd, Account php})>
_seedTwoCurrencies() async {
  final db = openTestDatabase();
  final usdId = await db.accountsDao.createAccount(
    name: 'USD Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final phpId = await db.accountsDao.createAccount(
    name: 'PHP Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  final accounts = await db.select(db.accounts).get();
  final usd = accounts.firstWhere((a) => a.id == usdId);
  final php = accounts.firstWhere((a) => a.id == phpId);
  return (db: db, usd: usd, php: php);
}

Future<List<Transaction>> _allTransactions(AppDatabase db) =>
    db.select(db.transactions).get();

void main() {
  group('TransferService', () {
    test('same-currency transfer writes one row with the fee', () async {
      final seeds = await _seedTwoCurrencies();
      final db = seeds.db;
      addTearDown(db.close);
      final service = TransferService(db);

      final id = await service.createTransfer(
        TransferRequest(
          amountMinor: 10000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '58.5',
          transferFeeMinor: 250,
          note: 'Top up',
        ),
      );

      final rows = await _allTransactions(db);
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.id, id);
      expect(row.type, TransactionType.transfer);
      expect(row.accountId, seeds.usd.id);
      expect(row.toAccountId, seeds.php.id);
      expect(row.amountMinor, 10000);
      expect(row.currencyCode, 'USD');
      expect(row.exchangeRate, '58.5');
      expect(row.transferFeeMinor, 250);
      expect(row.categoryId, isNull);
      expect(row.note, 'Top up');

      // Both derived balances reflect the transfer: the source loses
      // amount + fee, the destination gains amount × rate (exact math).
      final transactions = await _allTransactions(db);
      expect(
        AccountBalance.of(seeds.usd, transactions).minorUnits,
        -(10000 + 250),
      );
      expect(
        AccountBalance.of(seeds.php, transactions).minorUnits,
        585000, // 100.00 USD × 58.5 = 5850.00 PHP
      );
    });

    test('same-currency transfer needs no rate', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final firstId = await db.accountsDao.createAccount(
        name: 'Wallet',
        type: AccountType.cash,
        currencyCode: 'USD',
      );
      final secondId = await db.accountsDao.createAccount(
        name: 'Savings',
        type: AccountType.bank,
        currencyCode: 'USD',
      );
      final service = TransferService(db);

      await service.createTransfer(
        TransferRequest(
          amountMinor: 5000,
          fromAccountId: firstId,
          toAccountId: secondId,
          occurredAt: _now,
        ),
      );

      final rows = await _allTransactions(db);
      expect(rows, hasLength(1));
      expect(rows.single.exchangeRate, isNull);
      expect(rows.single.transferFeeMinor, isNull);

      final accounts = await db.select(db.accounts).get();
      final from = accounts.firstWhere((a) => a.id == firstId);
      final to = accounts.firstWhere((a) => a.id == secondId);
      expect(AccountBalance.of(from, rows).minorUnits, -5000);
      expect(AccountBalance.of(to, rows).minorUnits, 5000);
    });

    test(
      'cross-currency transfer rounds the received amount half-up',
      () async {
        final seeds = await _seedTwoCurrencies();
        final db = seeds.db;
        addTearDown(db.close);
        final service = TransferService(db);

        // 1 minor unit USD × 0.585 → 0.585 PHP minor units → rounds to 1.
        await service.createTransfer(
          TransferRequest(
            amountMinor: 1,
            fromAccountId: seeds.usd.id,
            toAccountId: seeds.php.id,
            occurredAt: _now,
            exchangeRate: '0.585',
          ),
        );

        final rows = await _allTransactions(db);
        expect(AccountBalance.of(seeds.php, rows).minorUnits, 1);
      },
    );

    test('validation failures write nothing', () async {
      final seeds = await _seedTwoCurrencies();
      final db = seeds.db;
      addTearDown(db.close);
      final service = TransferService(db);

      Future<void> expectRejected(TransferRequest request) async {
        await expectLater(
          () => service.createTransfer(request),
          throwsA(isA<TransferValidationException>()),
        );
      }

      await expectRejected(
        TransferRequest(
          amountMinor: 0,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '58.5',
        ),
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.usd.id,
          occurredAt: _now,
        ),
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: 'nope',
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '58.5',
        ),
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          // Missing rate on a cross-currency transfer.
        ),
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: 'not-a-number',
        ),
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '0',
        ),
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '58.5',
          transferFeeMinor: -1,
        ),
      );
      // Rate on a same-currency transfer is rejected too.
      final secondUsdId = await db.accountsDao.createAccount(
        name: 'USD Savings',
        type: AccountType.bank,
        currencyCode: 'USD',
      );
      await expectRejected(
        TransferRequest(
          amountMinor: 1000,
          fromAccountId: seeds.usd.id,
          toAccountId: secondUsdId,
          occurredAt: _now,
          exchangeRate: '1.0',
        ),
      );

      expect(await _allTransactions(db), isEmpty);
    });

    test('a crash after the write rolls the transfer back', () async {
      final seeds = await _seedTwoCurrencies();
      final db = seeds.db;
      addTearDown(db.close);
      final service = TransferService(db);
      final request = TransferRequest(
        amountMinor: 10000,
        fromAccountId: seeds.usd.id,
        toAccountId: seeds.php.id,
        occurredAt: _now,
        exchangeRate: '58.5',
      );

      // The service joins the ambient transaction (drift nests it as a
      // savepoint), so throwing before the outer commit must leave no row.
      await expectLater(
        () => db.transaction(() async {
          await service.createTransfer(request);
          throw const SimulatedCrash();
        }),
        throwsA(isA<SimulatedCrash>()),
      );

      expect(await _allTransactions(db), isEmpty);
      // Balances are untouched: no rows means opening balances only.
      expect(AccountBalance.of(seeds.usd, const <Transaction>[]).minorUnits, 0);
    });

    test('updateTransfer rewrites the row atomically', () async {
      final seeds = await _seedTwoCurrencies();
      final db = seeds.db;
      addTearDown(db.close);
      final service = TransferService(db);

      final id = await service.createTransfer(
        TransferRequest(
          amountMinor: 10000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '58.5',
        ),
      );
      await service.updateTransfer(
        id,
        TransferRequest(
          amountMinor: 20000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '59',
          transferFeeMinor: 100,
          note: 'edited',
        ),
      );

      final rows = await _allTransactions(db);
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.id, id);
      expect(row.amountMinor, 20000);
      expect(row.exchangeRate, '59');
      expect(row.transferFeeMinor, 100);
      expect(row.note, 'edited');
      expect(AccountBalance.of(seeds.usd, rows).minorUnits, -(20000 + 100));
      expect(AccountBalance.of(seeds.php, rows).minorUnits, 20000 * 59);
    });

    test('updateTransfer with invalid input keeps the old row', () async {
      final seeds = await _seedTwoCurrencies();
      final db = seeds.db;
      addTearDown(db.close);
      final service = TransferService(db);

      final id = await service.createTransfer(
        TransferRequest(
          amountMinor: 10000,
          fromAccountId: seeds.usd.id,
          toAccountId: seeds.php.id,
          occurredAt: _now,
          exchangeRate: '58.5',
        ),
      );

      await expectLater(
        () => service.updateTransfer(
          id,
          TransferRequest(
            amountMinor: 10000,
            fromAccountId: seeds.usd.id,
            toAccountId: seeds.php.id,
            occurredAt: _now,
            exchangeRate: 'bogus',
          ),
        ),
        throwsA(isA<TransferValidationException>()),
      );

      final rows = await _allTransactions(db);
      expect(rows, hasLength(1));
      expect(rows.single.amountMinor, 10000);
      expect(rows.single.exchangeRate, '58.5');
    });
  });
}
