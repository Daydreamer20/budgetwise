import 'dart:math';

import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/seed/seed_service.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/budgets/data/budget_service.dart';
import 'package:budgetwise/features/debts/data/debts_service.dart';
import 'package:budgetwise/features/demo/domain/demo_seed.dart';
import 'package:budgetwise/features/goals/data/goals_service.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/transactions/data/transfer_service.dart';

/// Deterministic demo-data seeder: six months of realistic Philippine
/// personal-finance data for the demo sandbox, onboarding screenshots,
/// and tests.
///
/// Determinism comes from two fixed inputs (see `domain/demo_seed.dart`):
/// [demoReferenceDate] (never `DateTime.now()`) and [demoRandomSeed]; a
/// fresh `Random(demoRandomSeed)` is created on every [seed] call, so two
/// seeds — in one run or across runs — produce identical datasets
/// (modulo UUIDs and `createdAt` timestamps, which are excluded from the
/// canonical test projection).
///
/// Everything is written through the existing DAOs and services
/// (accounts, transactions, transfers, budgets, recurring rules, goals,
/// debts) — no new schema, no raw SQL — so the dataset passes the same
/// validation production writes go through.
class DemoSeeder {
  /// Creates the seeder for the given database (usually the demo sandbox).
  new(this._db);

  final AppDatabase _db;

  /// Settings key marking a database as demo-seeded.
  static const String seededKey = 'demo.seeded';

  /// Seeds the database unless [seededKey] is already set.
  ///
  /// Safe to call on every demo-mode entry: the second and later calls
  /// are no-ops.
  Future<void> seedIfNeeded() async {
    final flag = await _db.settingsDao.getValue(seededKey);
    if (flag == 'true') {
      return;
    }
    await seed();
  }

  /// Writes the full deterministic dataset.
  ///
  /// Runs inside one database transaction, so a failure leaves no
  /// partial demo data behind. Intended for a fresh database; call
  /// [seedIfNeeded] when re-entry must be idempotent.
  Future<void> seed() async {
    final rng = Random(demoRandomSeed);
    await _db.transaction(() async {
      // Standard category pack first — the demo transactions reference
      // it by name.
      await SeedService(_db).seedDefaultsIfNeeded();

      final accounts = await _createAccounts();
      final categories = await _categoryIds();

      await _seedBills(accounts, categories, rng);
      await _seedTransactions(accounts, categories, rng);
      await _seedBudgets(categories);
      await _seedGoals(accounts);
      await _seedDebts();

      // The demo world is fully set up: entering demo mode lands on the
      // dashboard instead of the setup wizard.
      final setup = SetupSettings(_db.settingsDao);
      await setup.setSetupComplete();
      await setup.setDefaultCurrency('PHP');
      await setup.setMonthStartDay(1);

      await _db.settingsDao.setValue(seededKey, 'true');
    });
  }

  /// Creates the four demo accounts; returns name → id.
  Future<Map<String, String>> _createAccounts() async {
    final dao = _db.accountsDao;
    final ids = <String, String>{};
    ids[DemoAccounts.cash] = await dao.createAccount(
      name: DemoAccounts.cash,
      type: AccountType.cash,
      currencyCode: 'PHP',
      openingBalanceMinor: 2500000,
      openingDate: demoDataStartDate,
    );
    ids[DemoAccounts.checking] = await dao.createAccount(
      name: DemoAccounts.checking,
      type: AccountType.bank,
      currencyCode: 'PHP',
      openingBalanceMinor: 18500000,
      openingDate: demoDataStartDate,
      sortOrder: 1,
    );
    ids[DemoAccounts.savings] = await dao.createAccount(
      name: DemoAccounts.savings,
      type: AccountType.bank,
      currencyCode: 'PHP',
      openingBalanceMinor: 32000000,
      openingDate: demoDataStartDate,
      sortOrder: 2,
    );
    ids[DemoAccounts.creditCard] = await dao.createAccount(
      name: DemoAccounts.creditCard,
      type: AccountType.creditCard,
      currencyCode: 'PHP',
      creditLimitMinor: 15000000,
      billingDay: 15,
      dueDay: 5,
      openingDate: demoDataStartDate,
      sortOrder: 3,
    );
    return ids;
  }

  /// Maps `'kind/name'` → category id for the seeded default pack.
  Future<Map<String, String>> _categoryIds() async {
    final rows = await _db.select(_db.categories).get();
    return {for (final row in rows) '${row.kind.name}/${row.name}': row.id};
  }

  /// Creates the recurring bills and their April–September occurrences,
  /// linked to the rules so the recurring engine treats them as posted.
  Future<void> _seedBills(
    Map<String, String> accounts,
    Map<String, String> categories,
    Random rng,
  ) async {
    final service = RecurringService(_db);
    for (final bill in demoBills) {
      final ruleId = await service.createRule(
        RecurringRuleDraft(
          name: bill.name,
          type: TransactionType.expense,
          amountMinor: bill.amountMinor,
          currencyCode: 'PHP',
          accountId: accounts[bill.accountName]!,
          categoryId: categories['expense/${bill.categoryName}'],
          payee: bill.payee,
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2026, 4, bill.dayOfMonth),
          mode: bill.autoPost ? RecurringMode.autoPost : RecurringMode.askFirst,
          isSubscription: bill.isSubscription,
        ),
      );
      for (var month = 4; month <= 9; month++) {
        final date = DateTime(2026, month, bill.dayOfMonth);
        final amount = bill.amountJitterMinor == 0
            ? bill.amountMinor
            : bill.amountMinor +
                  rng.nextInt(bill.amountJitterMinor * 2 + 1) -
                  bill.amountJitterMinor;
        await _db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: amount,
          currencyCode: 'PHP',
          accountId: accounts[bill.accountName]!,
          categoryId: categories['expense/${bill.categoryName}'],
          payee: bill.payee,
          occurredAt: date,
          recurringRuleId: ruleId,
          dueDate: date,
        );
      }
    }
  }

  /// Seeds salary, day-to-day spending, and monthly transfers.
  Future<void> _seedTransactions(
    Map<String, String> accounts,
    Map<String, String> categories,
    Random rng,
  ) async {
    final dao = _db.transactionsDao;
    final transfers = TransferService(_db);

    for (var month = 4; month <= 9; month++) {
      // Salary: 15th and last day of the month.
      final lastDay = DateTime(2026, month + 1, 0).day;
      for (final day in [15, lastDay]) {
        await dao.createTransaction(
          type: TransactionType.income,
          amountMinor: 4500000,
          currencyCode: 'PHP',
          accountId: accounts[DemoAccounts.checking]!,
          categoryId: categories['income/Salary'],
          payee: 'Acme Corporation',
          occurredAt: DateTime(2026, month, day),
        );
      }

      // Monthly savings transfer + credit-card payoff.
      await transfers.createTransfer(
        TransferRequest(
          amountMinor: 2000000,
          fromAccountId: accounts[DemoAccounts.checking]!,
          toAccountId: accounts[DemoAccounts.savings]!,
          occurredAt: DateTime(2026, month, 16),
          note: 'Monthly savings',
        ),
      );
      await transfers.createTransfer(
        TransferRequest(
          amountMinor: 1500000,
          fromAccountId: accounts[DemoAccounts.checking]!,
          toAccountId: accounts[DemoAccounts.creditCard]!,
          occurredAt: DateTime(2026, month, 28),
          note: 'Credit card payment',
        ),
      );
    }

    // Day-to-day spending across the whole window.
    var day = demoDataStartDate;
    while (!day.isAfter(demoReferenceDate)) {
      for (final template in demoExpenseTemplates) {
        if (rng.nextDouble() >= template.monthlyFrequency / 30) {
          continue;
        }
        final payee = template.payees[rng.nextInt(template.payees.length)];
        await dao.createTransaction(
          type: template.isIncome
              ? TransactionType.income
              : TransactionType.expense,
          amountMinor: demoAmountInRange(
            rng,
            template.minMinor,
            template.maxMinor,
          ),
          currencyCode: 'PHP',
          accountId: accounts[template.accountName]!,
          categoryId:
              categories['${template.isIncome ? 'income' : 'expense'}/${template.categoryName}'],
          payee: payee,
          occurredAt: DateTime(day.year, day.month, day.day),
        );
      }
      day = day.add(const Duration(days: 1));
    }
  }

  /// Creates the demo budgets, anchored on September 2026.
  Future<void> _seedBudgets(Map<String, String> categories) async {
    final service = BudgetService(_db);
    for (final budget in demoBudgets) {
      await service.createBudget(
        BudgetDraft(
          name: budget.name,
          scope: budget.allocations.isEmpty
              ? BudgetScope.overall
              : BudgetScope.group,
          amountMinor: budget.amountMinor,
          currencyCode: 'PHP',
          periodType: BudgetPeriodType.monthly,
          anchorStartDate: DateTime(2026, 9),
          monthStartDay: 1,
          rolloverEnabled: budget.rolloverEnabled,
          alertThresholds: budget.alertThresholds,
          allocations: [
            for (final allocation in budget.allocations)
              BudgetAllocationDraft(
                categoryId: categories['expense/${allocation.categoryName}']!,
                allocatedMinor: allocation.allocatedMinor,
              ),
          ],
        ),
      );
    }
  }

  /// Creates the emergency-fund goal with six monthly contributions.
  Future<void> _seedGoals(Map<String, String> accounts) async {
    final service = GoalsService(_db);
    final goalId = await service.createGoal(
      GoalDraft(
        name: 'Emergency fund',
        targetAmountMinor: 20000000,
        currencyCode: 'PHP',
        linkedAccountId: accounts[DemoAccounts.savings],
      ),
    );
    for (var month = 4; month <= 9; month++) {
      await service.addContribution(
        ContributionDraft(
          goalId: goalId,
          amountMinor: 1000000,
          date: DateTime(2026, month, 17),
          note: 'Monthly contribution',
        ),
      );
    }
  }

  /// Creates one lent debt with a partial payment.
  Future<void> _seedDebts() async {
    final service = DebtsService(_db);
    final debtId = await service.createDebt(
      DebtDraft(
        direction: DebtDirection.lent,
        counterparty: 'Juan Dela Cruz',
        amountMinor: 800000,
        currencyCode: 'PHP',
        date: DateTime(2026, 7, 15),
        dueDate: DateTime(2026, 10, 15),
      ),
    );
    await service.addPayment(
      PaymentDraft(
        debtId: debtId,
        amountMinor: 300000,
        date: DateTime(2026, 8, 20),
      ),
    );
  }
}
