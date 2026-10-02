import 'package:budgetwise/features/ai/domain/receipt_extraction.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fixture receipt: OCR text plus the expected extracted fields.
class _ReceiptFixture {
  const new({
    required this.name,
    required this.ocrText,
    this.amountMinor,
    this.currencyCode,
    this.date,
    this.merchant,
  });

  final String name;
  final String ocrText;
  final int? amountMinor;
  final String? currencyCode;
  final DateTime? date;
  final String? merchant;
}

/// The fixture corpus for the receipt-extraction heuristics.
///
/// Varied on purpose: PH (`₱`, dd/mm/yyyy) and US (`$`, mm/dd/yyyy)
/// receipts, subtotal-vs-total, tip lines, tendered/change lines, missing
/// totals, two totals on one scan, ISO and named dates, decimal-comma
/// amounts, and noisy header lines. The accuracy measured here is the
/// number recorded in CONTEXT.md.
final List<_ReceiptFixture> _corpus = [
  _ReceiptFixture(
    name: 'jollibee',
    ocrText: '''
JOLLIBEE SM NORTH EDSA
OFFICIAL RECEIPT
OR# 123456  10/02/2026  12:30 PM
VAT REG TIN: 123-456-789
--------------------------------
Chickenjoy w/ Rice      P 189.00
Jolly Spaghetti         P  99.00
Coke                    P  60.00
SUBTOTAL                P 348.00
VAT 12%                 P  37.29
TOTAL                   P 348.00
CASH                    P 500.00
CHANGE                  P 152.00''',
    amountMinor: 34800,
    date: DateTime(2026, 2, 10), // PH day-first: 10/02 = 10 Feb
    merchant: 'JOLLIBEE SM NORTH EDSA',
  ),
  _ReceiptFixture(
    name: 'whole-foods',
    ocrText: r'''
WHOLE FOODS MARKET
10/15/2026
Bananas              $1.20
Milk                 $4.50
SUBTOTAL             $5.70
TAX                  $0.46
TOTAL                $6.16''',
    amountMinor: 616,
    currencyCode: 'USD',
    date: DateTime(2026, 10, 15), // 15 > 12 forces month-first
    merchant: 'WHOLE FOODS MARKET',
  ),
  _ReceiptFixture(
    name: 'missing-total',
    ocrText: '''
SARI-SARI STORE
10/03/2026
Bread    P 25.00
Eggs     P 36.00''',
    date: DateTime(2026, 3, 10),
    merchant: 'SARI-SARI STORE',
  ),
  _ReceiptFixture(
    name: 'two-totals',
    ocrText: r'''
COFFEE BEAN
10/01/2026
Latte        $4.50
TOTAL        $4.50
------------------
CROISSANT    $2.50
TOTAL        $2.50''',
    // Ties resolve to the LAST total line (receipt bottom).
    amountMinor: 250,
    currencyCode: 'USD',
    date: DateTime(2026, 1, 10),
    merchant: 'COFFEE BEAN',
  ),
  _ReceiptFixture(
    name: 'amount-due',
    ocrText: '''
MERALCO
Billing Date: 2026-09-15
Previous Balance   ₱ 1,250.00
Current Charges    ₱ 2,340.50
AMOUNT DUE         ₱ 3,590.50''',
    amountMinor: 359050,
    currencyCode: 'PHP',
    date: DateTime(2026, 9, 15),
    merchant: 'MERALCO',
  ),
  _ReceiptFixture(
    name: 'tip-line',
    ocrText: r'''
THE COFFEE SHOP
10/20/2026
Espresso          $3.00
Subtotal          $3.00
Tip               $1.00
Total             $4.00''',
    amountMinor: 400,
    currencyCode: 'USD',
    date: DateTime(2026, 10, 20),
    merchant: 'THE COFFEE SHOP',
  ),
  _ReceiptFixture(
    name: 'balance',
    ocrText: '''
PETRON GAS STATION
02/10/2026
Fuel 20L        ₱1,240.00
BALANCE         ₱1,240.00''',
    amountMinor: 124000,
    currencyCode: 'PHP',
    date: DateTime(2026, 10, 2), // ambiguous: PH day-first wins
    merchant: 'PETRON GAS STATION',
  ),
  _ReceiptFixture(
    name: 'grand-total',
    ocrText: '''
SM SUPERMARKET
OR No. 998877
Date: 15-03-2026
Groceries       ₱2,345.75
GRAND TOTAL     ₱2,345.75''',
    amountMinor: 234575,
    currencyCode: 'PHP',
    date: DateTime(2026, 3, 15),
    merchant: 'SM SUPERMARKET',
  ),
  _ReceiptFixture(
    name: 'euro-dots',
    ocrText: '''
LIDL
01.05.2026
Milk        €1.20
Bread       €2.10
TOTAL       €3.30''',
    amountMinor: 330,
    currencyCode: 'EUR',
    date: DateTime(2026, 5),
    merchant: 'LIDL',
  ),
  _ReceiptFixture(
    name: 'named-date',
    ocrText: '''
NATIONAL BOOK STORE
02 Oct 2026
Notebook       ₱85.00
Pen            ₱35.00
TOTAL          ₱120.00''',
    amountMinor: 12000,
    currencyCode: 'PHP',
    date: DateTime(2026, 10, 2),
    merchant: 'NATIONAL BOOK STORE',
  ),
  _ReceiptFixture(
    name: 'us-named-date',
    ocrText: r'''
TARGET
Oct 5, 2026
Notebook      $3.50
TOTAL         $3.50''',
    amountMinor: 350,
    currencyCode: 'USD',
    date: DateTime(2026, 10, 5),
    merchant: 'TARGET',
  ),
  _ReceiptFixture(
    name: 'tendered-change',
    ocrText: '''
OFFICIAL RECEIPT
MANG INASAL - TRINOMA
OR#445566 10/04/2026
Chicken Inasal   ₱149.00
TOTAL            ₱149.00
TENDERED         ₱200.00
CHANGE           ₱51.00''',
    amountMinor: 14900,
    currencyCode: 'PHP',
    date: DateTime(2026, 4, 10),
    merchant: 'MANG INASAL - TRINOMA',
  ),
  _ReceiptFixture(
    name: 'iso-currency-code',
    ocrText: '''
GRAB
10/06/2026
Ride fare   PHP 250.00
TOTAL       PHP 250.00''',
    amountMinor: 25000,
    currencyCode: 'PHP',
    date: DateTime(2026, 6, 10),
    merchant: 'GRAB',
  ),
  _ReceiptFixture(
    name: 'discount-vat',
    ocrText: '''
WATSONS
10/07/2026
Vitamins      ₱899.00
Discount      -₱50.00
Sub Total     ₱899.00
VAT           ₱96.32
TOTAL         ₱849.00''',
    amountMinor: 84900,
    currencyCode: 'PHP',
    date: DateTime(2026, 7, 10),
    merchant: 'WATSONS',
  ),
  _ReceiptFixture(
    name: 'decimal-comma',
    ocrText: '''
CARREFOUR
01/02/2026
Pain        €1,20
Lait        €2,10
TOTAL       €3,30''',
    amountMinor: 330,
    currencyCode: 'EUR',
    date: DateTime(2026, 2),
    merchant: 'CARREFOUR',
  ),
];

void main() {
  group('receipt extraction corpus', () {
    for (final fixture in _corpus) {
      test('extracts ${fixture.name}', () {
        final result = extractReceipt(fixture.ocrText);
        expect(
          result.amountMinor,
          fixture.amountMinor,
          reason: '${fixture.name}: amount',
        );
        expect(
          result.currencyCode,
          fixture.currencyCode,
          reason: '${fixture.name}: currency',
        );
        expect(result.date, fixture.date, reason: '${fixture.name}: date');
        expect(
          result.merchant,
          fixture.merchant,
          reason: '${fixture.name}: merchant',
        );
      });
    }

    test('reports corpus accuracy', () {
      var correct = 0;
      var total = 0;
      for (final fixture in _corpus) {
        final result = extractReceipt(fixture.ocrText);
        final fields = <bool>[
          result.amountMinor == fixture.amountMinor,
          result.currencyCode == fixture.currencyCode,
          result.date == fixture.date,
          result.merchant == fixture.merchant,
        ];
        correct += fields.where((f) => f).length;
        total += fields.length;
      }
      // The corpus defines the contract: every expected field must
      // extract. The measured accuracy is recorded in CONTEXT.md.
      expect(correct, total, reason: 'corpus accuracy $correct/$total');
    });
  });

  group('receipt extraction edge cases', () {
    test('empty text extracts nothing', () {
      final result = extractReceipt('');
      expect(result.amountMinor, isNull);
      expect(result.currencyCode, isNull);
      expect(result.date, isNull);
      expect(result.merchant, isNull);
    });

    test('impossible dates are rejected', () {
      expect(extractReceiptDate('TOTAL 100\n32/13/2026'), isNull);
    });

    test('subtotal alone is not a total', () {
      expect(extractReceiptAmount('SUBTOTAL 348.00\nVAT 37.29'), isNull);
    });

    test('two-digit years are 2000-based', () {
      expect(
        extractReceiptDate('TOTAL 100\nDate: 15-03-26'),
        DateTime(2026, 3, 15),
      );
    });

    test('thousands separators with spaces are stripped', () {
      expect(extractReceiptAmount('TOTAL ₱1 234 567.89'), 123456789);
    });

    test('subtotal keyword inside "gross subtotal" line is excluded', () {
      expect(
        extractReceiptAmount('Gross Subtotal 100.00\nTOTAL 120.00'),
        12000,
      );
    });
  });
}
