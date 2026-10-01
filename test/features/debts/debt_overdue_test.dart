import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/features/debts/domain/debt_overdue.dart';
import 'package:flutter_test/flutter_test.dart';

Debt debtFixture({DebtStatus status = DebtStatus.open, DateTime? dueDate}) =>
    Debt(
      id: 'debt-1',
      direction: DebtDirection.lent,
      counterparty: 'Marco',
      amountMinor: 100000,
      currencyCode: 'PHP',
      date: DateTime(2026, 9, 15),
      dueDate: dueDate,
      status: status,
      createdAt: DateTime(2026, 9, 15),
      updatedAt: DateTime(2026, 9, 15),
    );

void main() {
  final now = DateTime(2026, 10, 1, 12);

  group('isDebtOverdue', () {
    test('an open debt past its due date is overdue', () {
      expect(
        isDebtOverdue(debtFixture(dueDate: DateTime(2026, 9, 30)), now: now),
        isTrue,
      );
    });

    test('an open debt due today is not overdue', () {
      expect(
        isDebtOverdue(debtFixture(dueDate: DateTime(2026, 10)), now: now),
        isFalse,
      );
    });

    test('an open debt with a future due date is not overdue', () {
      expect(
        isDebtOverdue(debtFixture(dueDate: DateTime(2026, 10, 2)), now: now),
        isFalse,
      );
    });

    test('an open debt without a due date is never overdue', () {
      expect(isDebtOverdue(debtFixture(), now: now), isFalse);
    });

    test('a closed debt past its due date is not overdue', () {
      expect(
        isDebtOverdue(
          debtFixture(status: DebtStatus.closed, dueDate: DateTime(2026, 9)),
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('debtOverdueDays', () {
    test('counts whole days past the due date', () {
      expect(
        debtOverdueDays(debtFixture(dueDate: DateTime(2026, 9, 28)), now: now),
        3,
      );
    });

    test('is 0 for a debt that is not overdue', () {
      expect(
        debtOverdueDays(debtFixture(dueDate: DateTime(2026, 10, 5)), now: now),
        0,
      );
      expect(
        debtOverdueDays(
          debtFixture(status: DebtStatus.closed, dueDate: DateTime(2026, 9)),
          now: now,
        ),
        0,
      );
    });
  });
}
