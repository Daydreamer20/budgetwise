import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/debts_dao.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/features/debts/domain/debt_summary.dart';
import 'package:flutter_test/flutter_test.dart';

DebtWithRemaining entry({
  required DebtDirection direction,
  required String currencyCode,
  required int amountMinor,
  required int paidMinor,
}) => DebtWithRemaining(
  debt: Debt(
    id: 'debt-${direction.name}-$currencyCode-$amountMinor',
    direction: direction,
    counterparty: 'Marco',
    amountMinor: amountMinor,
    currencyCode: currencyCode,
    date: DateTime(2026, 9, 15),
    status: DebtStatus.open,
    createdAt: DateTime(2026, 9, 15),
    updatedAt: DateTime(2026, 9, 15),
  ),
  paidMinor: paidMinor,
);

void main() {
  group('summarizeDebtsOutstanding', () {
    test('is empty for no debts', () {
      expect(summarizeDebtsOutstanding(const []), isEmpty);
    });

    test('splits lent and borrowed per currency', () {
      final summary = summarizeDebtsOutstanding([
        entry(
          direction: DebtDirection.lent,
          currencyCode: 'PHP',
          amountMinor: 100000,
          paidMinor: 25000,
        ),
        entry(
          direction: DebtDirection.borrowed,
          currencyCode: 'PHP',
          amountMinor: 50000,
          paidMinor: 0,
        ),
        entry(
          direction: DebtDirection.lent,
          currencyCode: 'USD',
          amountMinor: 20000,
          paidMinor: 0,
        ),
      ]);
      expect(summary['PHP']!.lentMinor, 75000);
      expect(summary['PHP']!.borrowedMinor, 50000);
      expect(summary['USD']!.lentMinor, 20000);
      expect(summary['USD']!.borrowedMinor, 0);
    });

    test('clamps overpaid remainders to 0', () {
      final summary = summarizeDebtsOutstanding([
        entry(
          direction: DebtDirection.lent,
          currencyCode: 'PHP',
          amountMinor: 100000,
          paidMinor: 120000,
        ),
      ]);
      // An overpaid debt contributes nothing to outstanding.
      expect(summary, isEmpty);
    });

    test('skips fully paid debts', () {
      final summary = summarizeDebtsOutstanding([
        entry(
          direction: DebtDirection.borrowed,
          currencyCode: 'PHP',
          amountMinor: 50000,
          paidMinor: 50000,
        ),
        entry(
          direction: DebtDirection.lent,
          currencyCode: 'PHP',
          amountMinor: 10000,
          paidMinor: 0,
        ),
      ]);
      expect(summary['PHP']!.lentMinor, 10000);
      expect(summary['PHP']!.borrowedMinor, 0);
    });
  });
}
