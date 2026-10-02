import 'package:budgetwise/features/ai/domain/nl_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fixed reference clock: Friday, 2026-10-02.
final DateTime _now = DateTime(2026, 10, 2);

NlDraft _parse(String input) {
  final result = parseNlTransaction(input, now: _now);
  expect(result.ok, isTrue, reason: 'expected "$input" to parse');
  expect(result.raw, input);
  return result.draft!;
}

void _expectUnparseable(String input) {
  final result = parseNlTransaction(input, now: _now);
  expect(result.ok, isFalse, reason: 'expected "$input" to be unparseable');
  expect(result.draft, isNull);
  // The raw text is always preserved for manual entry.
  expect(result.raw, input);
}

void main() {
  group('amounts', () {
    test('plain decimal', () {
      expect(_parse('coffee 4.50').amountMinor, 450);
    });

    test('integer', () {
      expect(_parse('lunch 500').amountMinor, 50000);
    });

    test('thousands comma', () {
      expect(_parse('groceries 1,250').amountMinor, 125000);
    });

    test('european decimal comma and dot thousands', () {
      expect(_parse('groceries 1.250,00').amountMinor, 125000);
      expect(_parse('coffee 1,5').amountMinor, 150);
    });

    test('dot thousands', () {
      expect(_parse('groceries 1.250').amountMinor, 125000);
    });

    test('peso symbol', () {
      final draft = _parse('₱500');
      expect(draft.amountMinor, 50000);
      expect(draft.currencyCode, 'PHP');
    });

    test('dollar symbol', () {
      final draft = _parse(r'$12 lunch');
      expect(draft.amountMinor, 1200);
      expect(draft.currencyCode, 'USD');
    });

    test('currency word after the amount', () {
      final draft = _parse('500 pesos');
      expect(draft.amountMinor, 50000);
      expect(draft.currencyCode, 'PHP');
    });

    test('currency code before and after the amount', () {
      expect(_parse('usd 100').currencyCode, 'USD');
      expect(_parse('100 USD').currencyCode, 'USD');
      expect(_parse('usd 100').amountMinor, 10000);
    });

    test('k suffix multiplies by 1000', () {
      expect(_parse('salary 1.2k').amountMinor, 120000);
      expect(_parse('2K bonus').amountMinor, 200000);
    });

    test('zero-fraction currency honors its fraction digits', () {
      final draft = _parse('¥500');
      expect(draft.currencyCode, 'JPY');
      expect(draft.amountMinor, 500);
    });

    test('symbol beats a conflicting currency word', () {
      expect(_parse('₱500 dollars').currencyCode, 'PHP');
    });

    test('no currency hint leaves the code null', () {
      expect(_parse('coffee 4.50').currencyCode, isNull);
    });

    test('no amount is unparseable', () {
      _expectUnparseable('yesterday');
      _expectUnparseable('coffee at Starbucks');
    });

    test('blank input is unparseable', () {
      _expectUnparseable('');
      _expectUnparseable('   ');
    });

    test('two amounts are unparseable', () {
      _expectUnparseable('coffee 4.50 and cake 3.00');
      _expectUnparseable('500 500');
    });
  });

  group('dates', () {
    test('today / yesterday / tomorrow', () {
      expect(_parse('coffee 4.50 today').date, DateTime(2026, 10, 2));
      expect(_parse('coffee 4.50 yesterday').date, DateTime(2026, 10));
      expect(_parse('coffee 4.50 tomorrow').date, DateTime(2026, 10, 3));
    });

    test('no date words default to today', () {
      final draft = _parse('coffee 4.50');
      expect(draft.date, DateTime(2026, 10, 2));
      expect(draft.understood, isNot(contains(NlField.date)));
    });

    test('explicit date is marked understood', () {
      final draft = _parse('coffee 4.50 yesterday');
      expect(draft.understood, contains(NlField.date));
    });

    test('last Friday on a Friday is strictly in the past', () {
      expect(_parse('coffee 4.50 last Friday').date, DateTime(2026, 9, 25));
    });

    test('this Friday on a Friday is today', () {
      expect(_parse('coffee 4.50 this Friday').date, DateTime(2026, 10, 2));
    });

    test('bare Friday is past-biased including today', () {
      expect(_parse('coffee 4.50 Friday').date, DateTime(2026, 10, 2));
    });

    test('last Monday is the most recent past Monday', () {
      expect(_parse('coffee 4.50 last Monday').date, DateTime(2026, 9, 28));
    });

    test('this Monday is the upcoming Monday', () {
      expect(_parse('coffee 4.50 this Monday').date, DateTime(2026, 10, 5));
    });

    test('bare Monday is past-biased', () {
      expect(_parse('coffee 4.50 Monday').date, DateTime(2026, 9, 28));
    });

    test('weekday abbreviations work', () {
      expect(_parse('coffee 4.50 last fri').date, DateTime(2026, 9, 25));
      expect(_parse('coffee 4.50 tue').date, DateTime(2026, 9, 29));
    });

    test('on Oct 3 uses the current year', () {
      expect(_parse('coffee 4.50 on Oct 3').date, DateTime(2026, 10, 3));
      expect(_parse('coffee 4.50 Oct 3').date, DateTime(2026, 10, 3));
    });

    test('numeric dates default to day-first', () {
      // 3/10: both <= 12, day-first → Oct 3.
      expect(_parse('coffee 4.50 on 3/10').date, DateTime(2026, 10, 3));
      // 13/10: a > 12 forces day-first → Oct 13.
      expect(_parse('coffee 4.50 on 13/10').date, DateTime(2026, 10, 13));
      // 10/13: b > 12 forces month-first → Oct 13.
      expect(_parse('coffee 4.50 on 10/13').date, DateTime(2026, 10, 13));
    });

    test('N days/weeks ago', () {
      expect(_parse('coffee 4.50 3 days ago').date, DateTime(2026, 9, 29));
      expect(_parse('coffee 4.50 1 day ago').date, DateTime(2026, 10));
      expect(_parse('coffee 4.50 2 weeks ago').date, DateTime(2026, 9, 18));
    });

    test('date digits never read as the amount', () {
      // Only one amount token (4.50); the 3/10 digits were consumed.
      final draft = _parse('coffee 4.50 on 3/10');
      expect(draft.amountMinor, 450);
      expect(draft.date, DateTime(2026, 10, 3));
    });

    test('impossible dates fail the parse', () {
      _expectUnparseable('lunch 500 on Feb 30');
      _expectUnparseable('lunch 500 on 31/2');
    });
  });

  group('merchants', () {
    test('merchant after at', () {
      final draft = _parse('coffee 4.50 at Starbucks');
      expect(draft.merchant, 'Starbucks');
      expect(draft.note, 'coffee');
      expect(draft.understood, contains(NlField.merchant));
    });

    test('merchant after from', () {
      final draft = _parse('lunch 120 from Jollibee');
      expect(draft.merchant, 'Jollibee');
      expect(draft.note, 'lunch');
    });

    test('leading merchant when unambiguous', () {
      final draft = _parse('Starbucks coffee 4.50');
      expect(draft.merchant, 'Starbucks');
      expect(draft.note, 'coffee');
    });

    test('multi-word leading merchant', () {
      final draft = _parse('SM Supermarket 1250');
      expect(draft.merchant, 'SM Supermarket');
    });

    test('plain item words are not a merchant', () {
      final draft = _parse('coffee 4.50');
      expect(draft.merchant, isNull);
      expect(draft.note, 'coffee');
      expect(draft.understood, isNot(contains(NlField.merchant)));
    });

    test('dangling at is ignored', () {
      final draft = _parse('lunch 500 at');
      expect(draft.merchant, isNull);
      expect(draft.note, 'lunch');
    });

    test('merchant casing is preserved', () {
      expect(_parse('coffee 4.50 at sTaRbUcKs').merchant, 'sTaRbUcKs');
    });

    test('at before the amount works', () {
      final draft = _parse('coffee at Starbucks 4.50');
      expect(draft.merchant, 'Starbucks');
      expect(draft.amountMinor, 450);
    });
  });

  group('categories', () {
    test('keyword rules suggest from the merchant', () {
      expect(_parse('coffee 4.50 at Starbucks').categoryName, 'Coffee');
      expect(_parse('lunch 120 at Jollibee').categoryName, 'Restaurants');
      expect(_parse('fare 50 at Petron').categoryName, 'Fuel');
    });

    test('no keyword match leaves the category hint null', () {
      final draft = _parse('coffee 4.50 at UnknownPlace');
      expect(draft.categoryName, isNull);
      expect(draft.understood, isNot(contains(NlField.category)));
    });

    test('matched category is marked understood', () {
      final draft = _parse('coffee 4.50 at Starbucks');
      expect(draft.understood, contains(NlField.category));
    });
  });

  group('types', () {
    test('default is expense', () {
      final draft = _parse('coffee 4.50');
      expect(draft.type, NlTransactionType.expense);
      expect(draft.understood, isNot(contains(NlField.type)));
    });

    test('income hints flip the type', () {
      for (final input in [
        'got salary 50000',
        'salary 50000',
        'received 250 refund',
        'freelance payout 2000',
        'got paid 15000',
      ]) {
        final draft = _parse(input);
        expect(draft.type, NlTransactionType.income, reason: input);
        expect(draft.understood, contains(NlField.type));
      }
    });

    test('income hint keeps suggesting the salary category', () {
      final draft = _parse('salary 50000');
      expect(draft.type, NlTransactionType.income);
      expect(draft.categoryName, 'Salary');
      expect(draft.merchant, isNull);
    });

    test('income hint does not become the merchant', () {
      final draft = _parse('got salary 50000');
      expect(draft.merchant, isNull);
      expect(draft.note, isNull);
    });
  });

  group('full examples', () {
    test('the N3 example', () {
      final draft = _parse('coffee 4.50 at Starbucks yesterday');
      expect(draft.amountMinor, 450);
      expect(draft.date, DateTime(2026, 10));
      expect(draft.merchant, 'Starbucks');
      expect(draft.note, 'coffee');
      expect(draft.type, NlTransactionType.expense);
      expect(draft.categoryName, 'Coffee');
      expect(
        draft.understood,
        containsAll([
          NlField.amount,
          NlField.date,
          NlField.merchant,
          NlField.category,
        ]),
      );
    });

    test('amount only', () {
      final draft = _parse('500');
      expect(draft.amountMinor, 50000);
      expect(draft.date, DateTime(2026, 10, 2));
      expect(draft.merchant, isNull);
      expect(draft.note, isNull);
      expect(draft.type, NlTransactionType.expense);
    });

    test('income with merchant and date', () {
      final draft = _parse('received refund 250 from Shopee 2 days ago');
      expect(draft.amountMinor, 25000);
      expect(draft.type, NlTransactionType.income);
      expect(draft.merchant, 'Shopee');
      expect(draft.date, DateTime(2026, 9, 30));
    });

    test('noise words are stripped from the note', () {
      final draft = _parse('I bought the coffee for 4.50');
      expect(draft.amountMinor, 450);
      expect(draft.note, 'coffee');
    });
  });
}
