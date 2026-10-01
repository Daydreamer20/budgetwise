import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/data/recurring_engine.dart';
import 'package:budgetwise/features/recurring/data/recurring_providers.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Exercises [pendingRecurringConfirmationsProvider] end to end: the
/// notifier lists ask-first pendings, and its confirm/dismiss actions post
/// or skip, then refresh the list.
///
/// The rule is created *before* the [ProviderContainer], so the notifier's
/// first build observes it deterministically. (Reactive refresh when rules
/// change after the container exists is standard Riverpod `watch`
/// mechanics and is intentionally not exercised here — it is timing
/// sensitive and adds no coverage of the engine logic.)
void main() {
  late AppDatabase db;
  late RecurringService service;
  late String accountId;

  setUp(() async {
    db = openTestDatabase();
    service = RecurringService(db);
    accountId = await db.accountsDao.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currencyCode: 'PHP',
    );
  });

  tearDown(() async {
    await db.close();
  });

  /// Creates an ask-first daily rule with occurrences yesterday and today,
  /// then returns a container whose providers observe it on first build.
  Future<ProviderContainer> containerWithAskFirstRule() async {
    final start = dateOnly(DateTime.now()).subtract(const Duration(days: 1));
    await service.createRule(
      RecurringRuleDraft(
        name: 'Electricity',
        type: TransactionType.expense,
        amountMinor: 250000,
        currencyCode: 'PHP',
        accountId: accountId,
        frequency: RecurrenceFrequency.daily,
        startDate: start,
        mode: RecurringMode.askFirst,
      ),
    );
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    // Keep the notifier alive for `.future` reads.
    container.listen(pendingRecurringConfirmationsProvider, (_, _) {});
    return container;
  }

  Future<List<PendingRecurringConfirmation>> pendings(
    ProviderContainer container,
  ) => container.read(pendingRecurringConfirmationsProvider.future);

  test('lists pendings oldest first', () async {
    final container = await containerWithAskFirstRule();

    final result = await pendings(container);

    expect(result, hasLength(2));
    expect(result[0].dueDate.isBefore(result[1].dueDate), isTrue);
    expect(
      result[0].dueDate,
      dateOnly(DateTime.now()).subtract(const Duration(days: 1)),
    );
    expect(result[1].dueDate, dateOnly(DateTime.now()));
    expect(result[0].rule.name, 'Electricity');
  });

  test('confirm posts the transaction and refreshes the list', () async {
    final container = await containerWithAskFirstRule();
    final notifier = container.read(
      pendingRecurringConfirmationsProvider.notifier,
    );

    var result = await pendings(container);
    await notifier.confirm(result.first);
    result = await pendings(container);

    expect(result, hasLength(1));
    final rows = await db.transactionsDao.getTransactions();
    expect(rows, hasLength(1));
    expect(rows.single.recurringRuleId, isNotNull);
    expect(
      rows.single.dueDate,
      dateOnly(DateTime.now()).subtract(const Duration(days: 1)),
    );
  });

  test('dismiss skips permanently and refreshes the list', () async {
    final container = await containerWithAskFirstRule();
    final notifier = container.read(
      pendingRecurringConfirmationsProvider.notifier,
    );

    var result = await pendings(container);
    expect(result, hasLength(2));
    await notifier.dismiss(result.first);
    result = await pendings(container);

    expect(result, hasLength(1));
    expect(await db.transactionsDao.getTransactions(), isEmpty);
    // The engine does not resurface the dismissed occurrence either.
    await RecurringEngine(db).runCatchUp();
    expect(await pendings(container), hasLength(1));
  });

  test('no pendings when no ask-first rule is due', () async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    container.listen(pendingRecurringConfirmationsProvider, (_, _) {});

    expect(await pendings(container), isEmpty);
  });
}
