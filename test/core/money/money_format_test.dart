import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatMoney', () {
    test('formats USD in en_US', () {
      expect(
        formatMoney(const Money(minorUnits: 1050, currencyCode: 'USD')),
        r'$10.50',
      );
    });

    test('formats zero', () {
      expect(formatMoney(Money.zero('USD')), r'$0.00');
    });

    test('formats negatives with the locale minus sign', () {
      expect(
        formatMoney(const Money(minorUnits: -1050, currencyCode: 'USD')),
        r'-$10.50',
      );
    });

    test('groups thousands', () {
      expect(
        formatMoney(const Money(minorUnits: 1234567, currencyCode: 'USD')),
        r'$12,345.67',
      );
    });

    test('zero-decimal currency has no fraction', () {
      expect(
        formatMoney(const Money(minorUnits: 1000, currencyCode: 'JPY')),
        '¥1,000',
      );
      expect(
        formatMoney(const Money(minorUnits: 100, currencyCode: 'JPY')),
        '¥100',
      );
    });

    test('follows de_DE conventions (suffix symbol, comma decimal)', () {
      expect(
        formatMoney(
          const Money(minorUnits: 1050, currencyCode: 'EUR'),
          locale: 'de_DE',
        ),
        '10,50 €',
      );
      expect(
        formatMoney(
          const Money(minorUnits: -1050, currencyCode: 'EUR'),
          locale: 'de_DE',
        ),
        '-10,50 €',
      );
    });

    test('falls back to the code for unknown currencies', () {
      expect(
        formatMoney(const Money(minorUnits: 1050, currencyCode: 'XXX')),
        'XXX10.50',
      );
    });

    test('renders huge values exactly (no double rounding)', () {
      // 2^53 + 1 cents: a double would render ...409.94 or ...410.00.
      // Intentional: pins int64 exactness on the native VM targets
      // (Android/iOS). The app does not target the web.
      // ignore: avoid_js_rounded_ints
      const huge = Money(minorUnits: 9007199254740993, currencyCode: 'USD');
      expect(formatMoney(huge), r'$90,071,992,547,409.93');
    });

    test('is deterministic and non-empty across samples (property)', () {
      final samples = [
        const Money(minorUnits: 0, currencyCode: 'USD'),
        const Money(minorUnits: 1, currencyCode: 'USD'),
        const Money(minorUnits: -99999999, currencyCode: 'USD'),
        const Money(minorUnits: 123456789, currencyCode: 'JPY'),
      ];
      for (final sample in samples) {
        final first = formatMoney(sample);
        expect(first, isNotEmpty);
        expect(formatMoney(sample), first);
      }
    });
  });
}
