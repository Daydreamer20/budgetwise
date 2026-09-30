import 'package:budgetwise/core/money/money.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deterministic pseudo-random generator (LCG) for property-style tests.
int _lcg(int seed) => (seed * 1103515245 + 12345) & 0x7fffffff;

/// Sample of [count] amounts in [code] with minor units in ±1,000,000.
List<Money> _sample(String code, int count) {
  final amounts = <Money>[];
  var seed = 42;
  for (var i = 0; i < count; i++) {
    seed = _lcg(seed);
    amounts.add(
      Money(minorUnits: seed % 2000001 - 1000000, currencyCode: code),
    );
  }
  return amounts;
}

void main() {
  group('Money', () {
    group('construction', () {
      test('stores minor units and currency code', () {
        const money = Money(minorUnits: 1050, currencyCode: 'USD');
        expect(money.minorUnits, 1050);
        expect(money.currencyCode, 'USD');
      });

      test('const constructor canonicalizes', () {
        expect(
          identical(
            const Money(minorUnits: 1, currencyCode: 'USD'),
            const Money(minorUnits: 1, currencyCode: 'USD'),
          ),
          isTrue,
        );
      });

      test('Money.zero', () {
        final zero = Money.zero('EUR');
        expect(zero.minorUnits, 0);
        expect(zero.currencyCode, 'EUR');
        expect(zero.isZero, isTrue);
      });
    });

    group('fromMajorUnits', () {
      test('parses a basic decimal string', () {
        expect(
          Money.fromMajorUnits('10.50', 'USD'),
          const Money(minorUnits: 1050, currencyCode: 'USD'),
        );
      });

      test('parses without fraction', () {
        expect(Money.fromMajorUnits('7', 'USD').minorUnits, 700);
      });

      test('rounds half-up', () {
        expect(Money.fromMajorUnits('10.005', 'USD').minorUnits, 1001);
        expect(Money.fromMajorUnits('10.015', 'USD').minorUnits, 1002);
      });

      test('rounds down below half', () {
        expect(Money.fromMajorUnits('10.004', 'USD').minorUnits, 1000);
        expect(Money.fromMajorUnits('10.002', 'USD').minorUnits, 1000);
      });

      test('carries on round-up overflow', () {
        expect(Money.fromMajorUnits('10.999', 'USD').minorUnits, 1100);
        expect(Money.fromMajorUnits('9.995', 'USD').minorUnits, 1000);
      });

      test('parses negatives', () {
        expect(Money.fromMajorUnits('-10.50', 'USD').minorUnits, -1050);
        expect(Money.fromMajorUnits('-10.005', 'USD').minorUnits, -1001);
      });

      test('zero-decimal currency rounds to whole units', () {
        expect(Money.fromMajorUnits('10.5', 'JPY').minorUnits, 11);
        expect(Money.fromMajorUnits('10.4', 'JPY').minorUnits, 10);
        expect(Money.fromMajorUnits('10', 'JPY').minorUnits, 10);
      });

      test('parses zero', () {
        expect(Money.fromMajorUnits('0', 'USD').isZero, isTrue);
        expect(Money.fromMajorUnits('0.00', 'USD').isZero, isTrue);
        expect(Money.fromMajorUnits('-0.001', 'USD').isZero, isTrue);
      });

      test('parses large values exactly', () {
        expect(
          Money.fromMajorUnits('999999999999.99', 'USD').minorUnits,
          99999999999999,
        );
      });

      test('tolerates leading/trailing dot and plus sign', () {
        expect(Money.fromMajorUnits('.5', 'USD').minorUnits, 50);
        expect(Money.fromMajorUnits('5.', 'USD').minorUnits, 500);
        expect(Money.fromMajorUnits('+5.5', 'USD').minorUnits, 550);
      });

      test('throws ArgumentError for unknown currency', () {
        expect(() => Money.fromMajorUnits('1.00', 'XXX'), throwsArgumentError);
      });

      test('throws FormatException for malformed input', () {
        expect(() => Money.fromMajorUnits('', 'USD'), throwsFormatException);
        expect(() => Money.fromMajorUnits('.', 'USD'), throwsFormatException);
        expect(() => Money.fromMajorUnits('abc', 'USD'), throwsFormatException);
        expect(
          () => Money.fromMajorUnits('1.2.3', 'USD'),
          throwsFormatException,
        );
        expect(
          () => Money.fromMajorUnits('1,00', 'USD'),
          throwsFormatException,
        );
      });
    });

    group('arithmetic', () {
      test('adds amounts', () {
        const a = Money(minorUnits: 1000, currencyCode: 'USD');
        const b = Money(minorUnits: 250, currencyCode: 'USD');
        expect(a + b, const Money(minorUnits: 1250, currencyCode: 'USD'));
      });

      test('addition is commutative (property)', () {
        final amounts = _sample('USD', 50);
        for (var i = 0; i < amounts.length - 1; i++) {
          expect(amounts[i] + amounts[i + 1], amounts[i + 1] + amounts[i]);
        }
      });

      test('subtracting an added amount restores the original (property)', () {
        final amounts = _sample('EUR', 50);
        for (var i = 0; i < amounts.length - 1; i++) {
          expect((amounts[i] + amounts[i + 1]) - amounts[i + 1], amounts[i]);
        }
      });

      test('addition rejects mixed currencies', () {
        const usd = Money(minorUnits: 100, currencyCode: 'USD');
        const eur = Money(minorUnits: 100, currencyCode: 'EUR');
        expect(() => usd + eur, throwsArgumentError);
        expect(() => usd - eur, throwsArgumentError);
        expect(() => usd.compareTo(eur), throwsArgumentError);
        expect(() => usd < eur, throwsArgumentError);
      });

      test('subtracts amounts', () {
        const a = Money(minorUnits: 1000, currencyCode: 'USD');
        const b = Money(minorUnits: 250, currencyCode: 'USD');
        expect(a - b, const Money(minorUnits: 750, currencyCode: 'USD'));
        expect(b - a, const Money(minorUnits: -750, currencyCode: 'USD'));
      });

      test('negates', () {
        const a = Money(minorUnits: 1000, currencyCode: 'USD');
        expect(-a, const Money(minorUnits: -1000, currencyCode: 'USD'));
        final negated = -a;
        expect(-negated, a);
      });

      test('abs', () {
        expect(
          const Money(minorUnits: -1000, currencyCode: 'USD').abs(),
          const Money(minorUnits: 1000, currencyCode: 'USD'),
        );
        expect(
          const Money(minorUnits: 1000, currencyCode: 'USD').abs().minorUnits,
          1000,
        );
      });

      test('scales by an integer factor', () {
        const a = Money(minorUnits: 1000, currencyCode: 'USD');
        expect(a * 3, const Money(minorUnits: 3000, currencyCode: 'USD'));
        expect(a * 0, Money.zero('USD'));
        expect(a * -2, const Money(minorUnits: -2000, currencyCode: 'USD'));
      });

      test('scaling equals repeated addition (property)', () {
        final amounts = _sample('USD', 20);
        for (final a in amounts) {
          expect(a * 3, a + a + a);
        }
      });

      test('large values stay exact (beyond double precision)', () {
        // 2^53 + 1: exactly representable as int, not as double.
        // Intentional: this test pins int64 exactness on the native VM
        // targets (Android/iOS). The app does not target the web.
        // ignore: avoid_js_rounded_ints
        const bigUnits = 9007199254740993;

        const big = Money(minorUnits: bigUnits, currencyCode: 'USD');
        final incremented =
            big + const Money(minorUnits: 1, currencyCode: 'USD');
        expect(incremented.minorUnits, bigUnits + 1);
        expect((big * 2).minorUnits, bigUnits * 2);
      });
    });

    group('comparison', () {
      test('compareTo orders amounts', () {
        const small = Money(minorUnits: 100, currencyCode: 'USD');
        const large = Money(minorUnits: 200, currencyCode: 'USD');
        expect(small.compareTo(large), lessThan(0));
        expect(large.compareTo(small), greaterThan(0));
        expect(small.compareTo(small), 0);
      });

      test('comparison operators', () {
        const small = Money(minorUnits: 100, currencyCode: 'USD');
        const large = Money(minorUnits: 200, currencyCode: 'USD');
        expect(small < large, isTrue);
        expect(large > small, isTrue);
        expect(small <= small, isTrue);
        expect(large >= large, isTrue);
        expect(large < small, isFalse);
      });

      test('sign predicates', () {
        expect(Money.zero('USD').isZero, isTrue);
        expect(
          const Money(minorUnits: 1, currencyCode: 'USD').isPositive,
          isTrue,
        );
        expect(
          const Money(minorUnits: -1, currencyCode: 'USD').isNegative,
          isTrue,
        );
        expect(Money.zero('USD').isPositive, isFalse);
        expect(Money.zero('USD').isNegative, isFalse);
      });
    });

    group('equality', () {
      test('equal amounts are equal', () {
        expect(
          const Money(minorUnits: 100, currencyCode: 'USD'),
          const Money(minorUnits: 100, currencyCode: 'USD'),
        );
      });

      test('different amounts or currencies are not equal', () {
        const a = Money(minorUnits: 100, currencyCode: 'USD');
        expect(a == const Money(minorUnits: 200, currencyCode: 'USD'), isFalse);
        expect(a == const Money(minorUnits: 100, currencyCode: 'EUR'), isFalse);
        // Documents that == safely returns false for unrelated types.
        // ignore: unrelated_type_equality_checks
        expect(a == 'not money', isFalse);
      });

      test('hashCode is consistent with equality', () {
        const a = Money(minorUnits: 100, currencyCode: 'USD');
        const b = Money(minorUnits: 100, currencyCode: 'USD');
        expect(a.hashCode, b.hashCode);
      });
    });

    group('string conversion', () {
      test('toMajorUnitsString renders canonical decimals', () {
        expect(
          const Money(
            minorUnits: 1050,
            currencyCode: 'USD',
          ).toMajorUnitsString(),
          '10.50',
        );
        expect(
          const Money(
            minorUnits: -325,
            currencyCode: 'USD',
          ).toMajorUnitsString(),
          '-3.25',
        );
        expect(Money.zero('USD').toMajorUnitsString(), '0.00');
        expect(
          const Money(
            minorUnits: 1000,
            currencyCode: 'JPY',
          ).toMajorUnitsString(),
          '1000',
        );
      });

      test('parse/format round-trip (property)', () {
        const cases = ['10.50', '-3.25', '0.00', '1000000.99', '0.01'];
        for (final s in cases) {
          expect(Money.fromMajorUnits(s, 'USD').toMajorUnitsString(), s);
        }
        for (final s in ['1000', '-25', '0']) {
          expect(Money.fromMajorUnits(s, 'JPY').toMajorUnitsString(), s);
        }
      });

      test('toString is readable', () {
        expect(
          const Money(minorUnits: 1050, currencyCode: 'USD').toString(),
          'USD 10.50',
        );
      });
    });
  });
}
