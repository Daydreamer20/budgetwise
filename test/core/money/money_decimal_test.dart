import 'package:budgetwise/core/money/money_decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseMinorUnits', () {
    test('parses whole and decimal amounts', () {
      expect(parseMinorUnits('3', 2), 300);
      expect(parseMinorUnits('2.50', 2), 250);
      expect(parseMinorUnits('0.05', 2), 5);
      expect(parseMinorUnits('  12.34  ', 2), 1234);
      expect(parseMinorUnits('+7.5', 2), 750);
    });

    test('pads missing fraction digits with zeros', () {
      expect(parseMinorUnits('2.5', 2), 250);
      expect(parseMinorUnits('2', 3), 2000);
    });

    test('handles zero fraction digits', () {
      expect(parseMinorUnits('100', 0), 100);
      expect(parseMinorUnits('0', 0), 0);
    });

    test('handles three fraction digits (e.g. BHD)', () {
      expect(parseMinorUnits('1.234', 3), 1234);
      expect(parseMinorUnits('1.2', 3), 1200);
    });

    test('rejects too many fraction digits', () {
      expect(() => parseMinorUnits('1.234', 2), throwsFormatException);
    });

    test('rejects negatives and non-decimals', () {
      expect(() => parseMinorUnits('-1.00', 2), throwsFormatException);
      expect(() => parseMinorUnits('abc', 2), throwsFormatException);
      expect(() => parseMinorUnits('1,000.00', 2), throwsFormatException);
      expect(() => parseMinorUnits('', 2), throwsFormatException);
      expect(() => parseMinorUnits('1.2.3', 2), throwsFormatException);
    });

    test('is exact where double would not be', () {
      // 0.1 + 0.2 != 0.3 in binary floating point; the parser must not care.
      expect(parseMinorUnits('0.10', 2) + parseMinorUnits('0.20', 2), 30);
      expect(parseMinorUnits('19.99', 2), 1999);
    });
  });

  group('formatMinorUnits', () {
    test('formats with fraction digits', () {
      expect(formatMinorUnits(250, 2), '2.50');
      expect(formatMinorUnits(5, 2), '0.05');
      expect(formatMinorUnits(300, 2), '3.00');
    });

    test('formats zero fraction digits', () {
      expect(formatMinorUnits(100, 0), '100');
    });

    test('round-trips through parseMinorUnits', () {
      for (final minor in [0, 1, 99, 100, 1234, 1000000]) {
        expect(parseMinorUnits(formatMinorUnits(minor, 2), 2), minor);
      }
      for (final minor in [0, 7, 1234]) {
        expect(parseMinorUnits(formatMinorUnits(minor, 3), 3), minor);
      }
    });

    test('rejects negative fraction digits', () {
      expect(() => formatMinorUnits(100, -1), throwsArgumentError);
    });
  });
}
