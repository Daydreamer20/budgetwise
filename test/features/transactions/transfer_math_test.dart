import 'package:budgetwise/features/transactions/domain/transfer_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isValidExchangeRate', () {
    test('accepts positive decimals', () {
      expect(isValidExchangeRate('58.5'), isTrue);
      expect(isValidExchangeRate('0.017'), isTrue);
      expect(isValidExchangeRate('2'), isTrue);
      expect(isValidExchangeRate(' 1.5 '), isTrue);
    });

    test('rejects zero', () {
      expect(isValidExchangeRate('0'), isFalse);
      expect(isValidExchangeRate('0.00'), isFalse);
    });

    test('rejects malformed input', () {
      expect(isValidExchangeRate(''), isFalse);
      expect(isValidExchangeRate('abc'), isFalse);
      expect(isValidExchangeRate('-1.5'), isFalse);
      expect(isValidExchangeRate('1,5'), isFalse);
      expect(isValidExchangeRate('1.5x'), isFalse);
    });
  });
}
