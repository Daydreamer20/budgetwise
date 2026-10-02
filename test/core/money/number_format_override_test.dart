import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NumberFormatOption.separators', () {
    test('followLocale resolves to null (intl decides)', () {
      expect(NumberFormatOption.followLocale.separators, isNull);
    });

    test('explicit styles pin their separator pairs', () {
      expect(NumberFormatOption.usStyle.separators?.decimal, '.');
      expect(NumberFormatOption.usStyle.separators?.group, ',');
      expect(NumberFormatOption.europeanStyle.separators?.decimal, ',');
      expect(NumberFormatOption.europeanStyle.separators?.group, '.');
      expect(NumberFormatOption.spaceStyle.separators?.decimal, ',');
      expect(NumberFormatOption.spaceStyle.separators?.group, ' ');
    });
  });

  group('formatMoney with explicit separators', () {
    const separators = NumberSeparators(decimal: '.', group: ',');
    const european = NumberSeparators(decimal: ',', group: '.');

    test('us style groups with commas under any locale', () {
      // de_DE places the symbol after the number; the separators are
      // still the explicit US pair.
      expect(
        formatMoney(
          const Money(minorUnits: 1234567, currencyCode: 'USD'),
          locale: 'de_DE',
          separators: separators,
        ),
        r'12,345.67 $',
      );
    });

    test('european style swaps separators', () {
      expect(
        formatMoney(
          const Money(minorUnits: 1234567, currencyCode: 'USD'),
          locale: 'en_US',
          separators: european,
        ),
        r'$12.345,67',
      );
    });

    test('symbol placement still follows the locale', () {
      // de_DE places the symbol after the number even with US separators.
      expect(
        formatMoney(
          const Money(minorUnits: 1234567, currencyCode: 'EUR'),
          locale: 'de_DE',
          separators: separators,
        ),
        '12,345.67 €',
      );
    });

    test('space-grouped style', () {
      expect(
        formatMoney(
          const Money(minorUnits: 123456789, currencyCode: 'USD'),
          locale: 'en_US',
          separators: const NumberSeparators(decimal: ',', group: ' '),
        ),
        r'$1 234 567,89',
      );
    });

    test('no grouping below one thousand', () {
      expect(
        formatMoney(
          const Money(minorUnits: 99999, currencyCode: 'USD'),
          separators: separators,
        ),
        r'$999.99',
      );
    });

    test('negatives keep the minus sign', () {
      expect(
        formatMoney(
          const Money(minorUnits: -1234567, currencyCode: 'USD'),
          separators: separators,
        ),
        r'-$12,345.67',
      );
    });

    test('zero-decimal currency has no fraction', () {
      expect(
        formatMoney(
          const Money(minorUnits: 100000, currencyCode: 'JPY'),
          separators: european,
        ),
        '¥100.000',
      );
    });

    test('matches intl grouping for large values', () {
      // The hand-rolled grouping must agree with intl's for the same
      // separators, including values beyond 2^53.
      const huge = Money(
        minorUnits: 9007199254740992 * 100 + 5,
        currencyCode: 'USD',
      );
      expect(
        formatMoney(huge, locale: 'en_US', separators: separators),
        formatMoney(huge, locale: 'en_US'),
      );
    });

    test('null separators keep the legacy behavior exactly', () {
      expect(
        formatMoney(
          const Money(minorUnits: 1234567, currencyCode: 'USD'),
          locale: 'en_US',
        ),
        r'$12,345.67',
      );
    });
  });
}
