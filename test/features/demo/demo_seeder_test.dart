import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/money/currency.dart';
import 'package:budgetwise/features/demo/data/demo_seeder.dart';
import 'package:budgetwise/features/demo/domain/demo_seed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Canonical projection of a seeded database: every business field that
/// must be identical across seeds, sorted. UUIDs and `createdAt`
/// timestamps are deliberately excluded (random per run).
Future<List<String>> _canonical(AppDatabase db) async {
  final lines = <String>[];

  final accounts = await db.select(db.accounts).get();
  final accountName = {for (final a in accounts) a.id: a.name};
  for (final a in accounts) {
    lines.add(
      'account|${a.name}|${a.type.name}|${a.currencyCode}|'
      '${a.openingBalanceMinor}|${a.openingDate.toIso8601String()}|'
      '${a.creditLimitMinor}',
    );
  }

  final categories = await db.select(db.categories).get();
  final categoryName = {for (final c in categories) c.id: c.name};
  final categoryLines =
      categories
          .map(
            (c) =>
                'category|${c.kind.name}|'
                '${c.parentId == null ? '' : categoryName[c.parentId]}|'
                '${c.name}',
          )
          .toList()
        ..sort();
  lines.addAll(categoryLines);

  final txs = await db.select(db.transactions).get();
  final txLines =
      txs
          .map(
            (t) =>
                'tx|${t.type.name}|${t.amountMinor}|${t.currencyCode}|'
                '${accountName[t.accountId]}|'
                '${t.toAccountId == null ? '' : accountName[t.toAccountId]}|'
                '${t.categoryId == null ? '' : categoryName[t.categoryId]}|'
                '${t.payee}|${t.note}|${t.occurredAt.toIso8601String()}|'
                '${t.recurringRuleId != null}|${t.dueDate?.toIso8601String()}|'
                '${t.transferFeeMinor}',
          )
          .toList()
        ..sort();
  lines.addAll(txLines);

  final budgets = await db.budgetsDao.getBudgets();
  for (final b in budgets) {
    final allocations = await db.budgetsDao.getAllocations(b.id);
    final allocLines = [
      for (final a in allocations)
        '${categoryName[a.categoryId]}:${a.allocatedMinor}',
    ]..sort();
    lines.add(
      'budget|${b.name}|${b.scope.name}|${b.amountMinor}|${b.currencyCode}|'
      '${b.periodType.name}|${b.anchorStartDate.toIso8601String()}|'
      '${b.monthStartDay}|${b.rolloverEnabled}|${allocLines.join(',')}',
    );
  }

  final rules = await db.recurringRulesDao.getRules();
  final ruleLines =
      rules
          .map(
            (r) =>
                'rule|${r.name}|${r.type.name}|${r.amountMinor}|'
                '${r.currencyCode}|${accountName[r.accountId]}|'
                '${r.categoryId == null ? '' : categoryName[r.categoryId]}|'
                '${r.frequency.name}|${r.mode.name}|${r.isSubscription}|'
                '${r.startDate.toIso8601String()}',
          )
          .toList()
        ..sort();
  lines.addAll(ruleLines);

  final goals = await db.goalsDao.getGoals();
  for (final g in goals) {
    lines.add('goal|${g.name}|${g.targetAmountMinor}|${g.currencyCode}');
    final contributions = await db.goalsDao.getContributions(g.id);
    final contribLines =
        contributions
            .map(
              (c) =>
                  'contrib|${g.name}|${c.amountMinor}|'
                  '${c.date.toIso8601String()}|${c.note}',
            )
            .toList()
          ..sort();
    lines.addAll(contribLines);
  }

  final debts = await db.debtsDao.getDebts();
  for (final d in debts) {
    lines.add(
      'debt|${d.counterparty}|${d.direction.name}|${d.amountMinor}|'
      '${d.currencyCode}|${d.date.toIso8601String()}|'
      '${d.dueDate?.toIso8601String()}',
    );
    final payments = await db.debtsDao.getPayments(d.id);
    final paymentLines =
        payments
            .map(
              (p) =>
                  'pay|${d.counterparty}|${p.amountMinor}|'
                  '${p.date.toIso8601String()}',
            )
            .toList()
          ..sort();
    lines.addAll(paymentLines);
  }

  lines.sort();
  return lines;
}

void main() {
  group('DemoSeeder', () {
    test('seed() twice produces identical datasets', () async {
      final db1 = openTestDatabase();
      final db2 = openTestDatabase();
      try {
        await DemoSeeder(db1).seed();
        await DemoSeeder(db2).seed();

        final first = await _canonical(db1);
        final second = await _canonical(db2);

        expect(first, isNotEmpty);
        expect(second, first);
      } finally {
        await db1.close();
        await db2.close();
      }
    });

    test('dataset has the expected shape and six-month span', () async {
      final db = openTestDatabase();
      try {
        await DemoSeeder(db).seed();

        final accounts = await db.select(db.accounts).get();
        expect(
          accounts.map((a) => a.name),
          containsAll([
            DemoAccounts.cash,
            DemoAccounts.checking,
            DemoAccounts.savings,
            DemoAccounts.creditCard,
          ]),
        );

        final txs = await db.select(db.transactions).get();
        expect(txs.length, greaterThan(300));
        for (final t in txs) {
          expect(
            t.occurredAt.isBefore(demoDataStartDate),
            isFalse,
            reason: 'transaction before the demo window: $t',
          );
          expect(
            t.occurredAt.isAfter(demoReferenceDate),
            isFalse,
            reason: 'transaction after the demo window: $t',
          );
          expect(t.currencyCode, 'PHP');
        }
        // Income and expenses both exist; salary is seeded twice a month.
        final income = txs.where(
          (t) => t.type.name == 'income' && t.payee == 'Acme Corporation',
        );
        expect(income.length, 12);

        expect((await db.budgetsDao.getBudgets()).length, 3);
        expect((await db.recurringRulesDao.getRules()).length, 5);

        final goals = await db.goalsDao.getGoals();
        expect(goals.length, 1);
        expect((await db.goalsDao.getContributions(goals.single.id)).length, 6);

        final debts = await db.debtsDao.getDebts();
        expect(debts.length, 1);
        expect((await db.debtsDao.getPayments(debts.single.id)).length, 1);
      } finally {
        await db.close();
      }
    });

    test('every row passes DAO-level validation', () async {
      final db = openTestDatabase();
      try {
        await DemoSeeder(db).seed();

        // Foreign keys resolve through the DAOs.
        for (final t in await db.select(db.transactions).get()) {
          expect(
            await db.accountsDao.getAccount(t.accountId),
            isNotNull,
            reason: 'transaction ${t.id} has a dangling account',
          );
          if (t.toAccountId != null) {
            expect(
              await db.accountsDao.getAccount(t.toAccountId!),
              isNotNull,
              reason: 'transaction ${t.id} has a dangling toAccount',
            );
          }
          if (t.categoryId != null) {
            expect(
              await db.categoriesDao.getCategory(t.categoryId!),
              isNotNull,
              reason: 'transaction ${t.id} has a dangling category',
            );
          }
          expect(t.amountMinor, greaterThanOrEqualTo(0));
          expect(Currencies.isSupported(t.currencyCode), isTrue);
        }
        for (final b in await db.budgetsDao.getBudgets()) {
          final allocations = await db.budgetsDao.getAllocations(b.id);
          for (final a in allocations) {
            expect(
              await db.categoriesDao.getCategory(a.categoryId),
              isNotNull,
              reason: 'budget ${b.name} has a dangling allocation',
            );
          }
        }
        for (final r in await db.recurringRulesDao.getRules()) {
          expect(
            await db.accountsDao.getAccount(r.accountId),
            isNotNull,
            reason: 'rule ${r.name} has a dangling account',
          );
          if (r.categoryId != null) {
            expect(
              await db.categoriesDao.getCategory(r.categoryId!),
              isNotNull,
              reason: 'rule ${r.name} has a dangling category',
            );
          }
        }
        for (final g in await db.goalsDao.getGoals()) {
          for (final c in await db.goalsDao.getContributions(g.id)) {
            expect(c.amountMinor, greaterThan(0));
          }
        }
        for (final d in await db.debtsDao.getDebts()) {
          for (final p in await db.debtsDao.getPayments(d.id)) {
            expect(p.amountMinor, greaterThan(0));
          }
        }

        // Bill occurrences are linked to their rules (engine watermark).
        final rules = await db.recurringRulesDao.getRules();
        final txs = await db.select(db.transactions).get();
        for (final r in rules) {
          final posted = txs.where((t) => t.recurringRuleId == r.id);
          expect(posted.length, 6, reason: 'rule ${r.name}');
          for (final p in posted) {
            expect(p.dueDate, isNotNull);
          }
        }
      } finally {
        await db.close();
      }
    });

    test('seedIfNeeded is idempotent', () async {
      final db = openTestDatabase();
      try {
        await DemoSeeder(db).seedIfNeeded();
        final firstCount = (await db.select(db.transactions).get()).length;
        await DemoSeeder(db).seedIfNeeded();
        expect((await db.select(db.transactions).get()).length, firstCount);
        expect(await db.settingsDao.getValue(DemoSeeder.seededKey), 'true');
      } finally {
        await db.close();
      }
    });
  });
}
