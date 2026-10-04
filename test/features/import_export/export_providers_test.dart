import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/import_export/data/export_providers.dart';
import 'package:budgetwise/features/transactions/data/transaction_list_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercises the real [currentTransactionFilterProvider] derivation: the
/// filter spans exactly the loaded months (oldest start to newest end),
/// restricted to income + expense so every exported row re-imports.
void main() {
  test('derives the period from the loaded months', () {
    final months = [
      DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 29)),
      DatePeriod(start: DateTime(2026, 8), end: DateTime(2026, 8, 29)),
    ];
    final container = ProviderContainer(
      overrides: [
        loadedMonthsProvider.overrideWithBuild((ref, notifier) => months),
      ],
    );
    addTearDown(container.dispose);

    final filter = container.read(currentTransactionFilterProvider);
    expect(filter.period, isNotNull);
    expect(filter.period!.start, equals(DateTime(2026, 8)));
    expect(filter.period!.end, equals(DateTime(2026, 9, 29)));
  });

  test('defaults to income and expense types only', () {
    final container = ProviderContainer(
      overrides: [
        loadedMonthsProvider.overrideWithBuild(
          (ref, notifier) => [
            DatePeriod(start: DateTime(2026, 9), end: DateTime(2026, 9, 29)),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);

    final filter = container.read(currentTransactionFilterProvider);
    expect(
      filter,
      equals(
        ReportFilter(
          period: DatePeriod(
            start: DateTime(2026, 9),
            end: DateTime(2026, 9, 29),
          ),
        ),
      ),
    );
  });
}
