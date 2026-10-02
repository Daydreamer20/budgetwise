import 'package:budgetwise/core/database/seed/category_seeds.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/features/ai/domain/auto_categorizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeCategorizationKey', () {
    test('lowercases and strips punctuation and whitespace', () {
      expect(
        normalizeCategorizationKey('7-Eleven, SM Megamall!'),
        '7elevensmmegamall',
      );
      expect(normalizeCategorizationKey('  Starbucks  '), 'starbucks');
      expect(normalizeCategorizationKey("McDonald's"), 'mcdonalds');
    });

    test('blank input normalizes to empty', () {
      expect(normalizeCategorizationKey(''), isEmpty);
      expect(normalizeCategorizationKey(' - ! '), isEmpty);
    });
  });

  group('transactionCategorizationKey', () {
    test('prefers the payee, falls back to the note', () {
      expect(
        transactionCategorizationKey(payee: 'Starbucks', note: 'Coffee'),
        'starbucks',
      );
      expect(
        transactionCategorizationKey(payee: '  ', note: 'Meralco bill'),
        'meralcobill',
      );
    });

    test('empty when both are blank', () {
      expect(transactionCategorizationKey(), isEmpty);
      expect(transactionCategorizationKey(payee: ' ', note: ''), isEmpty);
    });
  });

  group('keyword rules (D5)', () {
    test('every rule keyword is already normalized', () {
      for (final rule in keywordCategoryRules) {
        expect(
          normalizeCategorizationKey(rule.keyword),
          rule.keyword,
          reason: 'rule keyword "${rule.keyword}" is not normalized',
        );
        expect(rule.keyword, isNotEmpty);
      }
    });

    test('every rule names a real seed category of the matching kind', () {
      final seedsByName = <String, CategorySeed>{
        for (final seed in defaultCategoryPack) seed.name: seed,
        for (final seed in defaultCategoryPack)
          for (final child in seed.children) child.name: child,
      };
      for (final rule in keywordCategoryRules) {
        final seed = seedsByName[rule.categoryName];
        expect(seed, isNotNull, reason: 'no seed named "${rule.categoryName}"');
        expect(seed!.kind, rule.kind);
      }
    });

    test('PH merchant fixtures hit the expected categories', () {
      const expense = CategoryKind.expense;
      expect(
        suggestKeywordCategoryName('Starbucks SM Megamall', kind: expense),
        'Coffee',
      );
      expect(
        suggestKeywordCategoryName('Jollibee - Trinoma', kind: expense),
        'Restaurants',
      );
      expect(
        suggestKeywordCategoryName('MERALCO bill', kind: expense),
        'Utilities',
      );
      expect(
        suggestKeywordCategoryName('SM Supermarket', kind: expense),
        'Groceries',
      );
      expect(suggestKeywordCategoryName('Grab', kind: expense), 'Taxi');
      expect(
        suggestKeywordCategoryName('7-Eleven', kind: expense),
        'Groceries',
      );
      expect(
        suggestKeywordCategoryName('Petron station', kind: expense),
        'Fuel',
      );
      expect(
        suggestKeywordCategoryName('Watsons pharmacy', kind: expense),
        'Pharmacy',
      );
      expect(suggestKeywordCategoryName('Netflix', kind: expense), 'Streaming');
      expect(
        suggestKeywordCategoryName('Cebu Pacific Air', kind: expense),
        'Flights',
      );
      expect(
        suggestKeywordCategoryName('Agoda booking', kind: expense),
        'Hotels',
      );
      expect(
        suggestKeywordCategoryName('beep card load', kind: expense),
        'Public Transit',
      );
      expect(
        suggestKeywordCategoryName('Power Mac Center', kind: expense),
        'Electronics',
      );
    });

    test('income keywords only fire for income', () {
      expect(
        suggestKeywordCategoryName('Monthly salary', kind: CategoryKind.income),
        'Salary',
      );
      expect(
        suggestKeywordCategoryName('Upwork payout', kind: CategoryKind.income),
        'Freelance',
      );
      // An income keyword on an expense transaction suggests nothing.
      expect(
        suggestKeywordCategoryName(
          'Monthly salary',
          kind: CategoryKind.expense,
        ),
        isNull,
      );
      // And vice versa.
      expect(
        suggestKeywordCategoryName('Starbucks', kind: CategoryKind.income),
        isNull,
      );
    });

    test('priority: the more specific rule wins', () {
      // "grabfood" contains "grab", but food delivery is dining.
      expect(
        suggestKeywordCategoryName(
          'GrabFood delivery',
          kind: CategoryKind.expense,
        ),
        'Restaurants',
      );
    });

    test('unknown payees and blank text suggest nothing', () {
      expect(
        suggestKeywordCategoryName(
          'Random Tailor Shop',
          kind: CategoryKind.expense,
        ),
        isNull,
      );
      expect(
        suggestKeywordCategoryName('', kind: CategoryKind.expense),
        isNull,
      );
      expect(
        suggestKeywordCategoryName('   ', kind: CategoryKind.expense),
        isNull,
      );
    });
  });

  group('suggestLearnedCategoryId', () {
    test('threshold constant is 3', () {
      expect(autoCategorizationCorrectionThreshold, 3);
    });

    test('no suggestion below the threshold', () {
      expect(suggestLearnedCategoryId(<String, int>{}), isNull);
      expect(suggestLearnedCategoryId(<String, int>{'a': 2}), isNull);
      expect(suggestLearnedCategoryId(<String, int>{'a': 2, 'b': 2}), isNull);
    });

    test('suggests once the count reaches the threshold', () {
      expect(suggestLearnedCategoryId(<String, int>{'a': 3}), 'a');
      expect(suggestLearnedCategoryId(<String, int>{'a': 2, 'b': 5}), 'b');
    });

    test('the highest count wins; ties break deterministically', () {
      expect(suggestLearnedCategoryId(<String, int>{'b': 4, 'a': 4}), 'a');
    });

    test('threshold is configurable', () {
      expect(
        suggestLearnedCategoryId(<String, int>{'a': 2}, threshold: 2),
        'a',
      );
      // The default threshold is autoCategorizationCorrectionThreshold (3).
      expect(suggestLearnedCategoryId(<String, int>{'a': 2}), isNull);
    });
  });

  group('correction cap', () {
    test('cap constant is 100', () {
      expect(autoCategorizationCorrectionCap, 100);
    });
  });
}
