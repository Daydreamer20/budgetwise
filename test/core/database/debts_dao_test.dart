import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = openTestDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> createDebt({
    DebtDirection direction = DebtDirection.lent,
    String counterparty = 'Marco',
    int amountMinor = 50000,
    String currencyCode = 'PHP',
    DateTime? date,
    DateTime? dueDate,
    DebtStatus status = DebtStatus.open,
    String? note,
  }) => db.debtsDao.createDebt(
    direction: direction,
    counterparty: counterparty,
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    date: date ?? DateTime(2026, 9, 20),
    dueDate: dueDate,
    status: status,
    note: note,
  );

  Future<String> createTransaction(String accountId) =>
      db.transactionsDao.createTransaction(
        type: TransactionType.expense,
        amountMinor: 5000,
        currencyCode: 'PHP',
        accountId: accountId,
        occurredAt: DateTime(2026, 10, 5),
      );

  group('DebtsDao debts', () {
    test('createDebt round-trips the row with defaults', () async {
      final id = await createDebt(
        dueDate: DateTime(2026, 12, 31),
        note: 'Dinner split',
      );
      final debt = await db.debtsDao.getDebt(id);

      expect(debt, isNotNull);
      expect(debt!.id, id);
      expect(debt.direction, DebtDirection.lent);
      expect(debt.counterparty, 'Marco');
      expect(debt.amountMinor, 50000);
      expect(debt.currencyCode, 'PHP');
      expect(debt.date, DateTime(2026, 9, 20));
      expect(debt.dueDate, DateTime(2026, 12, 31));
      expect(debt.status, DebtStatus.open);
      expect(debt.note, 'Dinner split');
      expect(debt.createdAt, isNotNull);
      expect(debt.updatedAt, isNotNull);
    });

    test('nullable fields default to null', () async {
      final id = await createDebt();
      final debt = await db.debtsDao.getDebt(id);

      expect(debt!.dueDate, isNull);
      expect(debt.note, isNull);
    });

    test('getDebt returns null for unknown ids', () async {
      expect(await db.debtsDao.getDebt('nope'), isNull);
    });

    test('updateDebt rewrites fields and refreshes updatedAt', () async {
      final id = await createDebt();
      final before = (await db.debtsDao.getDebt(id))!.updatedAt;

      await db.debtsDao.updateDebt(
        id,
        const DebtsCompanion(counterparty: Value('Marco P.')),
      );

      final debt = await db.debtsDao.getDebt(id);
      expect(debt!.counterparty, 'Marco P.');
      expect(debt.updatedAt.isBefore(before), isFalse);
    });

    test('closeDebt and reopenDebt flip the status', () async {
      final id = await createDebt();

      await db.debtsDao.closeDebt(id);
      expect((await db.debtsDao.getDebt(id))!.status, DebtStatus.closed);

      await db.debtsDao.reopenDebt(id);
      expect((await db.debtsDao.getDebt(id))!.status, DebtStatus.open);
    });

    test('setDebtStatus sets the status directly', () async {
      final id = await createDebt();
      await db.debtsDao.setDebtStatus(id, DebtStatus.closed);
      expect((await db.debtsDao.getDebt(id))!.status, DebtStatus.closed);
    });

    test(
      'watchDebts orders newest first and filters by status/direction',
      () async {
        final lentOpen = await createDebt(
          counterparty: 'Lent open',
          date: DateTime(2026, 10),
        );
        final borrowedOpen = await createDebt(
          counterparty: 'Borrowed open',
          direction: DebtDirection.borrowed,
          date: DateTime(2026, 9),
        );
        final lentClosed = await createDebt(
          counterparty: 'Lent closed',
          date: DateTime(2026, 8),
          status: DebtStatus.closed,
        );

        final all = await db.debtsDao.watchDebts().first;
        expect(all.map((d) => d.id).toList(), [
          lentOpen,
          borrowedOpen,
          lentClosed,
        ]);

        final open = await db.debtsDao
            .watchDebts(status: DebtStatus.open)
            .first;
        expect(open.map((d) => d.id).toList(), [lentOpen, borrowedOpen]);

        final lent = await db.debtsDao
            .watchDebts(direction: DebtDirection.lent)
            .first;
        expect(lent.map((d) => d.id).toList(), [lentOpen, lentClosed]);

        final lentClosedOnly = await db.debtsDao
            .watchDebts(status: DebtStatus.closed)
            .first;
        expect(lentClosedOnly.map((d) => d.id).toList(), [lentClosed]);
      },
    );

    test('watchDebtById emits null for unknown ids', () async {
      expect(await db.debtsDao.watchDebtById('nope').first, isNull);
    });

    test('deleteDebt removes the debt and cascades its payments', () async {
      final id = await createDebt();
      final otherId = await createDebt(counterparty: 'Other');
      await db.debtsDao.addPayment(
        debtId: id,
        amountMinor: 10000,
        date: DateTime(2026, 10, 5),
      );
      await db.debtsDao.addPayment(
        debtId: otherId,
        amountMinor: 20000,
        date: DateTime(2026, 10, 5),
      );

      await db.debtsDao.deleteDebt(id);

      expect(await db.debtsDao.getDebt(id), isNull);
      expect(await db.debtsDao.getPayments(id), isEmpty);
      // The other debt and its payment survive.
      expect(await db.debtsDao.getDebt(otherId), isNotNull);
      expect((await db.debtsDao.getPayments(otherId)).length, 1);
    });
  });

  group('DebtsDao payments', () {
    test('addPayment round-trips and strips the time component', () async {
      final debtId = await createDebt();
      final id = await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 15000,
        date: DateTime(2026, 10, 5, 18, 45),
        note: 'First installment',
      );

      final payment = await db.debtsDao.getPayment(id);
      expect(payment, isNotNull);
      expect(payment!.debtId, debtId);
      expect(payment.amountMinor, 15000);
      expect(payment.date, DateTime(2026, 10, 5));
      expect(payment.note, 'First installment');
      expect(payment.linkedTransactionId, isNull);
    });

    test('getPayment returns null for unknown ids', () async {
      expect(await db.debtsDao.getPayment('nope'), isNull);
    });

    test('watchPayments orders by date descending', () async {
      final debtId = await createDebt();
      await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 1000,
        date: DateTime(2026, 10),
      );
      await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 2000,
        date: DateTime(2026, 10, 15),
      );
      await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 3000,
        date: DateTime(2026, 9, 20),
      );

      final payments = await db.debtsDao.watchPayments(debtId).first;
      expect(payments.map((p) => p.amountMinor).toList(), [2000, 1000, 3000]);
    });

    test('payments are scoped to their debt', () async {
      final debtId = await createDebt();
      final otherId = await createDebt(counterparty: 'Other');
      await db.debtsDao.addPayment(
        debtId: otherId,
        amountMinor: 9000,
        date: DateTime(2026, 10, 5),
      );

      expect(await db.debtsDao.getPayments(debtId), isEmpty);
    });

    test('updatePayment and deletePayment', () async {
      final debtId = await createDebt();
      final id = await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 1000,
        date: DateTime(2026, 10, 5),
      );

      await db.debtsDao.updatePayment(
        id,
        const DebtPaymentsCompanion(amountMinor: Value(1200)),
      );
      expect((await db.debtsDao.getPayment(id))!.amountMinor, 1200);

      await db.debtsDao.deletePayment(id);
      expect(await db.debtsDao.getPayment(id), isNull);
    });

    test('detachTransaction nulls the link but keeps the payment', () async {
      final debtId = await createDebt();
      final accountId = await db.accountsDao.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currencyCode: 'PHP',
      );
      final transactionId = await createTransaction(accountId);
      final id = await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 5000,
        date: DateTime(2026, 10, 5),
        linkedTransactionId: transactionId,
      );

      await db.debtsDao.detachTransaction(transactionId);

      final payment = await db.debtsDao.getPayment(id);
      expect(payment, isNotNull);
      expect(payment!.linkedTransactionId, isNull);
      expect(payment.amountMinor, 5000);

      // Detaching an unknown transaction id is a no-op.
      await db.debtsDao.detachTransaction('nope');
    });
  });

  group('DebtsDao watchDebtsWithRemaining', () {
    test('sums payments per debt; debts without payments read 0', () async {
      final partialId = await createDebt(counterparty: 'Partial');
      final untouchedId = await createDebt(
        counterparty: 'Untouched',
        amountMinor: 30000,
        date: DateTime(2026, 9, 10),
      );
      await db.debtsDao.addPayment(
        debtId: partialId,
        amountMinor: 20000,
        date: DateTime(2026, 10, 5),
      );
      await db.debtsDao.addPayment(
        debtId: partialId,
        amountMinor: 10000,
        date: DateTime(2026, 10, 6),
      );

      final views = await db.debtsDao.watchDebtsWithRemaining().first;
      final byId = {for (final v in views) v.debt.id: v};

      expect(byId[partialId]!.paidMinor, 30000);
      expect(byId[partialId]!.remainingMinor, 20000);
      expect(byId[untouchedId]!.paidMinor, 0);
      expect(byId[untouchedId]!.remainingMinor, 30000);
    });

    test('remaining goes negative on overpayment', () async {
      final debtId = await createDebt(amountMinor: 10000);
      await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 12000,
        date: DateTime(2026, 10, 5),
      );

      final view = (await db.debtsDao.watchDebtsWithRemaining().first).single;
      expect(view.remainingMinor, -2000);
    });

    test('emits updates when payments change', () async {
      final debtId = await createDebt();

      final stream = db.debtsDao.watchDebtsWithRemaining();
      expect((await stream.first).single.remainingMinor, 50000);

      await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 5000,
        date: DateTime(2026, 10, 5),
      );
      expect((await stream.first).single.remainingMinor, 45000);
    });

    test('filters by status and direction', () async {
      final lentOpen = await createDebt(counterparty: 'Lent open');
      await createDebt(
        counterparty: 'Borrowed open',
        direction: DebtDirection.borrowed,
        date: DateTime(2026, 9),
      );
      final lentClosed = await createDebt(
        counterparty: 'Lent closed',
        date: DateTime(2026, 8),
        status: DebtStatus.closed,
      );
      await db.debtsDao.addPayment(
        debtId: lentOpen,
        amountMinor: 1000,
        date: DateTime(2026, 10, 5),
      );
      await db.debtsDao.addPayment(
        debtId: lentClosed,
        amountMinor: 2000,
        date: DateTime(2026, 10, 5),
      );

      final open = await db.debtsDao
          .watchDebtsWithRemaining(status: DebtStatus.open)
          .first;
      expect(open.length, 2);
      expect(
        open.singleWhere((v) => v.debt.id == lentOpen).remainingMinor,
        49000,
      );

      final lent = await db.debtsDao
          .watchDebtsWithRemaining(direction: DebtDirection.lent)
          .first;
      expect(lent.map((v) => v.debt.id).toList(), [lentOpen, lentClosed]);
    });
  });
}
