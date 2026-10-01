import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/debts/data/debts_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

void main() {
  late AppDatabase db;
  late DebtsService service;
  late String accountId;

  setUp(() async {
    db = openTestDatabase();
    service = DebtsService(db);
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
  });

  tearDown(() async {
    await db.close();
  });

  DebtDraft debtDraft({
    DebtDirection direction = DebtDirection.lent,
    String counterparty = 'Marco',
    int amountMinor = 100000,
    String currencyCode = 'PHP',
    DateTime? date,
    DateTime? dueDate,
    String? note,
  }) => DebtDraft(
    direction: direction,
    counterparty: counterparty,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    date: date ?? DateTime(2026, 9, 15),
    dueDate: dueDate,
    note: note,
  );

  Future<String> createDebt() => service.createDebt(debtDraft());

  PaymentDraft paymentDraft(
    String debtId, {
    int amountMinor = 25000,
    DateTime? date,
    String? note,
    String? linkedTransactionId,
  }) => PaymentDraft(
    debtId: debtId,
    amountMinor: amountMinor,
    date: date ?? DateTime(2026, 9, 20),
    note: note,
    linkedTransactionId: linkedTransactionId,
  );

  Future<String> createTransaction({
    String currencyCode = 'PHP',
    int amountMinor = 25000,
    bool softDeleted = false,
  }) async {
    final id = await db.transactionsDao.createTransaction(
      type: TransactionType.expense,
      amountMinor: amountMinor,
      currencyCode: currencyCode,
      accountId: accountId,
      occurredAt: DateTime(2026, 9, 20),
    );
    if (softDeleted) {
      await db.transactionsDao.softDeleteTransaction(id);
    }
    return id;
  }

  group('createDebt validation', () {
    test('rejects a blank counterparty', () async {
      await expectLater(
        service.createDebt(debtDraft(counterparty: '  ')),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects a zero or negative principal', () async {
      await expectLater(
        service.createDebt(debtDraft(amountMinor: 0)),
        throwsA(isA<DebtValidationException>()),
      );
      await expectLater(
        service.createDebt(debtDraft(amountMinor: -500)),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects an unsupported currency', () async {
      await expectLater(
        service.createDebt(debtDraft(currencyCode: 'XXX')),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test(
      'inserts with trimmed counterparty, date-only date, null note',
      () async {
        final id = await service.createDebt(
          debtDraft(
            counterparty: '  Marco  ',
            date: DateTime(2026, 9, 15, 14, 30),
            note: '  ',
          ),
        );
        final debt = (await db.debtsDao.getDebt(id))!;
        expect(debt.counterparty, 'Marco');
        expect(debt.date, DateTime(2026, 9, 15));
        expect(debt.note, isNull);
        expect(debt.status, DebtStatus.open);
        expect(debt.dueDate, isNull);
      },
    );

    test('stores the due date date-only', () async {
      final id = await service.createDebt(
        debtDraft(dueDate: DateTime(2026, 10, 5, 23, 59)),
      );
      final debt = (await db.debtsDao.getDebt(id))!;
      expect(debt.dueDate, DateTime(2026, 10, 5));
    });
  });

  group('updateDebt', () {
    test('rejects an unknown debt', () async {
      await expectLater(
        service.updateDebt('nope', debtDraft()),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects a currency change when payments exist', () async {
      final id = await createDebt();
      await service.addPayment(paymentDraft(id));
      await expectLater(
        service.updateDebt(id, debtDraft(currencyCode: 'USD')),
        throwsA(isA<DebtValidationException>()),
      );
      // The failed update left the row untouched.
      expect((await db.debtsDao.getDebt(id))!.currencyCode, 'PHP');
    });

    test('allows a currency change when there are no payments', () async {
      final id = await createDebt();
      await service.updateDebt(id, debtDraft(currencyCode: 'USD'));
      expect((await db.debtsDao.getDebt(id))!.currencyCode, 'USD');
    });

    test('rewrites the fields', () async {
      final id = await createDebt();
      await service.updateDebt(
        id,
        debtDraft(
          direction: DebtDirection.borrowed,
          counterparty: 'Ana',
          amountMinor: 50000,
        ),
      );
      final debt = (await db.debtsDao.getDebt(id))!;
      expect(debt.direction, DebtDirection.borrowed);
      expect(debt.counterparty, 'Ana');
      expect(debt.amountMinor, 50000);
    });
  });

  group('closeDebt / reopenDebt', () {
    test('rejects an unknown debt', () async {
      await expectLater(
        service.closeDebt('nope'),
        throwsA(isA<DebtValidationException>()),
      );
      await expectLater(
        service.reopenDebt('nope'),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('closes a partially paid debt and keeps the remainder', () async {
      final id = await createDebt();
      await service.addPayment(paymentDraft(id));
      await service.closeDebt(id);
      final debt = (await db.debtsDao.getDebt(id))!;
      expect(debt.status, DebtStatus.closed);
      // The remainder is still derived (principal − payments).
      final remaining = await db.debtsDao.watchDebtsWithRemaining().first;
      final entry = remaining.singleWhere((e) => e.debt.id == id);
      expect(entry.remainingMinor, 75000);
    });

    test('reopens a closed debt', () async {
      final id = await createDebt();
      await service.closeDebt(id);
      await service.reopenDebt(id);
      expect((await db.debtsDao.getDebt(id))!.status, DebtStatus.open);
    });
  });

  group('addPayment validation', () {
    test('rejects a zero or negative amount', () async {
      final id = await createDebt();
      await expectLater(
        service.addPayment(paymentDraft(id, amountMinor: 0)),
        throwsA(isA<DebtValidationException>()),
      );
      await expectLater(
        service.addPayment(paymentDraft(id, amountMinor: -100)),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects an unknown debt', () async {
      await expectLater(
        service.addPayment(paymentDraft('nope')),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects a linked transaction that does not exist', () async {
      final id = await createDebt();
      await expectLater(
        service.addPayment(paymentDraft(id, linkedTransactionId: 'nope')),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects a soft-deleted linked transaction', () async {
      final id = await createDebt();
      final txId = await createTransaction(softDeleted: true);
      await expectLater(
        service.addPayment(paymentDraft(id, linkedTransactionId: txId)),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects a linked transaction in another currency', () async {
      final id = await createDebt();
      final txId = await createTransaction(currencyCode: 'USD');
      await expectLater(
        service.addPayment(paymentDraft(id, linkedTransactionId: txId)),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test(
      'accepts a matching linked transaction and reduces remaining',
      () async {
        final id = await createDebt();
        final txId = await createTransaction();
        final paymentId = await service.addPayment(
          paymentDraft(id, linkedTransactionId: txId),
        );
        final payment = (await db.debtsDao.getPayment(paymentId))!;
        expect(payment.linkedTransactionId, txId);
        final remaining = await db.debtsDao.watchDebtsWithRemaining().first;
        expect(
          remaining.singleWhere((e) => e.debt.id == id).remainingMinor,
          75000,
        );
      },
    );

    test('allows an overpayment (remaining goes negative)', () async {
      final id = await createDebt();
      await service.addPayment(paymentDraft(id, amountMinor: 120000));
      final remaining = await db.debtsDao.watchDebtsWithRemaining().first;
      expect(
        remaining.singleWhere((e) => e.debt.id == id).remainingMinor,
        -20000,
      );
    });
  });

  group('updatePayment', () {
    test('rejects an unknown payment', () async {
      final id = await createDebt();
      await expectLater(
        service.updatePayment('nope', paymentDraft(id)),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rejects moving a payment to another debt', () async {
      final first = await createDebt();
      final second = await service.createDebt(debtDraft(counterparty: 'Ana'));
      final paymentId = await service.addPayment(paymentDraft(first));
      await expectLater(
        service.updatePayment(paymentId, paymentDraft(second)),
        throwsA(isA<DebtValidationException>()),
      );
    });

    test('rewrites amount, date, note, and the link', () async {
      final id = await createDebt();
      final txId = await createTransaction();
      final paymentId = await service.addPayment(paymentDraft(id));
      await service.updatePayment(
        paymentId,
        paymentDraft(
          id,
          amountMinor: 30000,
          date: DateTime(2026, 9, 25),
          note: 'Second installment',
          linkedTransactionId: txId,
        ),
      );
      final payment = (await db.debtsDao.getPayment(paymentId))!;
      expect(payment.amountMinor, 30000);
      expect(payment.date, DateTime(2026, 9, 25));
      expect(payment.note, 'Second installment');
      expect(payment.linkedTransactionId, txId);
    });

    test('validates the link on update too', () async {
      final id = await createDebt();
      final paymentId = await service.addPayment(paymentDraft(id));
      final txId = await createTransaction(currencyCode: 'USD');
      await expectLater(
        service.updatePayment(
          paymentId,
          paymentDraft(id, linkedTransactionId: txId),
        ),
        throwsA(isA<DebtValidationException>()),
      );
    });
  });

  group('deletePayment', () {
    test('removes the payment and restores the remaining balance', () async {
      final id = await createDebt();
      final paymentId = await service.addPayment(paymentDraft(id));
      await service.deletePayment(paymentId);
      expect(await db.debtsDao.getPayment(paymentId), isNull);
      final remaining = await db.debtsDao.watchDebtsWithRemaining().first;
      expect(
        remaining.singleWhere((e) => e.debt.id == id).remainingMinor,
        100000,
      );
    });
  });
}
