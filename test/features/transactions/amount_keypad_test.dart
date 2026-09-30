import 'package:budgetwise/features/transactions/domain/amount_keypad.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AmountKeypad', () {
    test('accumulates digits with an implicit decimal point', () {
      var keypad = const AmountKeypad(fractionDigits: 2);
      expect(keypad.minorUnits, 0);
      expect(keypad.digits, '');

      keypad = keypad.addDigit(1).addDigit(2).addDigit(3).addDigit(4);
      expect(keypad.digits, '1234');
      // $12.34 as integer minor units — never a double.
      expect(keypad.minorUnits, 1234);
    });

    test('zero fraction digits (e.g. JPY) keep whole units', () {
      var keypad = const AmountKeypad(fractionDigits: 0);
      keypad = keypad.addDigit(5).addDigit(0).addDigit(0);
      expect(keypad.digits, '500');
      expect(keypad.minorUnits, 500);
    });

    test('three fraction digits shift the point further right', () {
      var keypad = const AmountKeypad(fractionDigits: 3);
      keypad = keypad.addDigit(1).addDigit(2).addDigit(5);
      expect(keypad.minorUnits, 125);
    });

    test('leading zeros do not change the value', () {
      var keypad = const AmountKeypad(fractionDigits: 2);
      keypad = keypad.addDigit(0).addDigit(0).addDigit(5);
      expect(keypad.digits, '005');
      expect(keypad.minorUnits, 5);
    });

    test('backspace removes the last digit', () {
      var keypad = const AmountKeypad(fractionDigits: 2, digits: '123');
      keypad = keypad.backspace();
      expect(keypad.digits, '12');
      expect(keypad.minorUnits, 12);

      keypad = keypad.backspace().backspace();
      expect(keypad.digits, '');
      expect(keypad.minorUnits, 0);

      // Backspacing an empty entry is a no-op.
      expect(keypad.backspace().digits, '');
    });

    test('clear resets the entry', () {
      const keypad = AmountKeypad(fractionDigits: 2, digits: '999');
      final cleared = keypad.clear();
      expect(cleared.digits, '');
      expect(cleared.minorUnits, 0);
    });

    test('caps input at maxDigits', () {
      var keypad = const AmountKeypad(fractionDigits: 2);
      for (var i = 0; i < AmountKeypad.maxDigits + 8; i++) {
        keypad = keypad.addDigit(9);
      }
      expect(keypad.digits.length, AmountKeypad.maxDigits);
      expect(keypad.digits, '999999999999');
      expect(keypad.minorUnits, 999999999999);
    });

    test('rejects digits outside 0-9', () {
      const keypad = AmountKeypad(fractionDigits: 2);
      expect(() => keypad.addDigit(-1), throwsArgumentError);
      expect(() => keypad.addDigit(10), throwsArgumentError);
    });

    test('fromMinorUnits round-trips for edit prefill', () {
      final keypad = AmountKeypad.fromMinorUnits(12345, fractionDigits: 2);
      expect(keypad.digits, '12345');
      expect(keypad.minorUnits, 12345);

      final edited = keypad.backspace().addDigit(6);
      expect(edited.minorUnits, 12346);
    });

    test('fromMinorUnits rejects negative amounts', () {
      expect(
        () => AmountKeypad.fromMinorUnits(-1, fractionDigits: 2),
        throwsArgumentError,
      );
    });

    test('is immutable: operations return new instances', () {
      const keypad = AmountKeypad(fractionDigits: 2, digits: '5');
      final next = keypad.addDigit(0);
      expect(keypad.digits, '5');
      expect(next.digits, '50');
    });
  });
}
