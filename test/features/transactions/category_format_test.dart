import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/seed/category_seeds.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/transactions/presentation/category_format.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a minimal [Category] with the given stored icon/color strings.
Category _category({String? icon, String? color}) => Category(
  id: 'cat-1',
  name: 'Test',
  kind: CategoryKind.expense,
  icon: icon,
  color: color,
  isArchived: false,
  sortOrder: 0,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  group('categoryIconData', () {
    test('every seed icon codepoint resolves to its Material icon', () {
      void checkSeeds(List<CategorySeed> seeds) {
        for (final seed in seeds) {
          final icon = categoryIconData(
            _category(icon: seed.iconCodePoint.toString()),
          );
          expect(
            icon.codePoint,
            seed.iconCodePoint,
            reason: 'seed icon for ${seed.name}',
          );
          checkSeeds(seed.children);
        }
      }

      checkSeeds(defaultCategoryPack);
    });

    test('falls back when the icon is missing or malformed', () {
      expect(
        categoryIconData(_category()).codePoint,
        Icons.label_outline.codePoint,
      );
      expect(
        categoryIconData(_category(icon: 'not-a-number')).codePoint,
        Icons.label_outline.codePoint,
      );
      expect(
        categoryIconData(_category(icon: '1')).codePoint,
        Icons.label_outline.codePoint,
      );
    });
  });

  group('categoryAvatarColor', () {
    test('parses #RRGGBB colors', () {
      expect(
        categoryAvatarColor(_category(color: '#0B6E4F')),
        const Color(0xFF0B6E4F),
      );
    });

    test('returns null when the color is missing or malformed', () {
      expect(categoryAvatarColor(_category()), isNull);
      expect(categoryAvatarColor(_category(color: 'nope')), isNull);
    });
  });

  group('transactionTypeLabel', () {
    test('labels every transaction type', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        transactionTypeLabel(TransactionType.expense, l10n),
        l10n.txExpense,
      );
      expect(transactionTypeLabel(TransactionType.income, l10n), l10n.txIncome);
      expect(
        transactionTypeLabel(TransactionType.transfer, l10n),
        l10n.txTransfer,
      );
    });
  });
}
