import 'package:budgetwise/core/money/currency.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Currencies', () {
    test('codes are 3 uppercase letters', () {
      final codePattern = RegExp(r'^[A-Z]{3}$');
      for (final currency in Currencies.all) {
        expect(currency.code, matches(codePattern));
      }
    });

    test('codes are unique', () {
      final codes = Currencies.all.map((c) => c.code).toList();
      expect(codes.toSet(), hasLength(codes.length));
    });

    test('fraction digits are 0 or 2', () {
      for (final currency in Currencies.all) {
        expect(currency.fractionDigits, isIn([0, 2]));
      }
    });

    test('zero-decimal currencies use 0 fraction digits', () {
      for (final code in ['JPY', 'KRW', 'VND', 'HUF', 'CLP']) {
        expect(Currencies.of(code)?.fractionDigits, 0);
      }
      expect(Currencies.of('USD')?.fractionDigits, 2);
    });

    test('of returns the currency or null', () {
      expect(Currencies.of('USD')?.name, 'US Dollar');
      expect(Currencies.of('EUR')?.symbol, '€');
      expect(Currencies.of('XXX'), isNull);
      expect(Currencies.of('usd'), isNull);
    });

    test('isSupported', () {
      expect(Currencies.isSupported('USD'), isTrue);
      expect(Currencies.isSupported('JPY'), isTrue);
      expect(Currencies.isSupported('XXX'), isFalse);
      expect(Currencies.isSupported(''), isFalse);
    });

    test('every currency has a non-empty symbol and name', () {
      for (final currency in Currencies.all) {
        expect(currency.symbol, isNotEmpty);
        expect(currency.name, isNotEmpty);
      }
    });
  });
}
