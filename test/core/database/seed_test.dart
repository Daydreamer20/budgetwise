import 'package:budgetwise/core/database/seed/account_seeds.dart';
import 'package:budgetwise/core/database/seed/category_seeds.dart';
import 'package:budgetwise/core/database/seed/seed_service.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

/// Expected Appendix A structure: parent name -> child names, expense first.
const Map<String, List<String>> expectedExpenseParents = <String, List<String>>{
  'Food & Dining': <String>['Groceries', 'Restaurants', 'Coffee'],
  'Transport': <String>['Fuel', 'Public Transit', 'Taxi', 'Parking'],
  'Housing': <String>['Rent/Mortgage', 'Utilities', 'Maintenance'],
  'Shopping': <String>['Clothing', 'Electronics', 'Home'],
  'Health': <String>['Pharmacy', 'Doctor', 'Fitness'],
  'Entertainment': <String>['Streaming', 'Games', 'Events'],
  'Education': <String>[],
  'Travel': <String>['Flights', 'Hotels'],
  'Personal Care': <String>[],
  'Kids & Family': <String>[],
  'Pets': <String>[],
  'Gifts & Donations': <String>[],
  'Insurance': <String>[],
  'Taxes & Fees': <String>[],
  'Subscriptions': <String>[],
  'Other': <String>[],
};

/// Expected Appendix A income categories, in order.
const List<String> expectedIncomeParents = <String>[
  'Salary',
  'Freelance',
  'Business',
  'Investments',
  'Gifts',
  'Refunds',
  'Other',
];

void main() {
  group('defaultCategoryPack', () {
    test('every seed entry is well-formed', () {
      for (final seed in defaultCategoryPack) {
        expect(seed.name, isNotEmpty);
        expect(seed.iconCodePoint, greaterThan(0));
        // Opaque ARGB.
        expect(seed.colorValue & 0xFF000000, 0xFF000000);
        for (final child in seed.children) {
          expect(child.name, isNotEmpty);
          expect(child.kind, seed.kind);
          expect(child.iconCodePoint, greaterThan(0));
          expect(child.children, isEmpty);
        }
      }
    });

    test('pack has 16 expense and 7 income parents', () {
      final expense = defaultCategoryPack.where(
        (s) => s.kind == CategoryKind.expense,
      );
      final income = defaultCategoryPack.where(
        (s) => s.kind == CategoryKind.income,
      );
      expect(expense.length, 16);
      expect(income.length, 7);
    });
  });

  group('SeedService', () {
    test('seeds the full pack exactly once', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final service = SeedService(db);

      await service.seedDefaultsIfNeeded();
      final first = await db.select(db.categories).get();
      final expectedCount = defaultCategoryPack.fold<int>(
        0,
        (sum, s) => sum + 1 + s.children.length,
      );
      expect(first.length, expectedCount);

      await service.seedDefaultsIfNeeded();
      final second = await db.select(db.categories).get();
      expect(second.length, expectedCount);

      final meta = await (db.select(
        db.appMeta,
      )..where((m) => m.id.equals(1))).getSingle();
      expect(meta.seededDefaults, isTrue);
    });

    test('seeded categories match the Appendix A structure', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await SeedService(db).seedDefaultsIfNeeded();

      final all = await db.select(db.categories).get();
      final parents = all.where((c) => c.parentId == null).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      // Positional checks: "Other" exists in both kinds, so names alone
      // cannot disambiguate them.
      final expectedNames = <String>[
        ...expectedExpenseParents.keys,
        ...expectedIncomeParents,
      ];
      expect(parents.length, expectedNames.length);
      for (var i = 0; i < parents.length; i++) {
        expect(parents[i].name, expectedNames[i]);
        expect(
          parents[i].kind,
          i < expectedExpenseParents.length
              ? CategoryKind.expense
              : CategoryKind.income,
        );
      }

      var parentIndex = 0;
      for (final entry in expectedExpenseParents.entries) {
        final parent = parents[parentIndex];
        final children = all.where((c) => c.parentId == parent.id).toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        expect(children.map((c) => c.name).toList(), entry.value);
        for (final child in children) {
          expect(child.kind, CategoryKind.expense);
        }
        parentIndex++;
      }

      // Income parents have no children.
      for (var i = 0; i < expectedIncomeParents.length; i++) {
        final parent = parents[expectedExpenseParents.length + i];
        expect(all.where((c) => c.parentId == parent.id), isEmpty);
      }
    });

    test('seeded categories store icon codepoints and hex colors', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await SeedService(db).seedDefaultsIfNeeded();

      final food = await (db.select(
        db.categories,
      )..where((c) => c.name.equals('Food & Dining'))).getSingle();
      expect(food.icon, Icons.restaurant.codePoint.toString());
      expect(food.color, '#E65100');

      final salary = await (db.select(
        db.categories,
      )..where((c) => c.name.equals('Salary'))).getSingle();
      expect(salary.icon, Icons.payments.codePoint.toString());
      expect(salary.color, '#2E7D32');
    });

    test('createCashAccount inserts the default cash account', () async {
      final db = openTestDatabase();
      addTearDown(db.close);

      final id = await SeedService(db).createCashAccount(currencyCode: 'PHP');
      final account = await (db.select(
        db.accounts,
      )..where((a) => a.id.equals(id))).getSingle();
      expect(account.name, 'Cash');
      expect(account.type, AccountType.cash);
      expect(account.currencyCode, 'PHP');
      expect(account.openingBalanceMinor, 0);
    });

    test('defaultCashAccount describes the wizard seed', () {
      final seed = defaultCashAccount(currencyCode: 'USD');
      expect(seed.name, 'Cash');
      expect(seed.type, AccountType.cash);
      expect(seed.currencyCode, 'USD');
      expect(seed.openingBalanceMinor, 0);
    });
  });
}
