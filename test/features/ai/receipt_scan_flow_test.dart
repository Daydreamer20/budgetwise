import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/ai/data/ai_providers.dart';
import 'package:budgetwise/features/ai/data/fake_receipt_scanner.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// A Whole-Foods-style receipt OCR text: $6.16 total, 2026-10-15.
const String _wholeFoodsOcr = r'''
WHOLE FOODS MARKET
10/15/2026
Bananas              $1.20
Milk                 $4.50
SUBTOTAL             $5.70
TAX                  $0.46
TOTAL                $6.16''';

Future<void> _seedCash(AppDatabase db) async {
  await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
}

Future<({AppDatabase db, FakeReceiptScanner scanner})> _pumpHost(
  WidgetTester tester, {
  FakeReceiptScanner? scanner,
  bool scanEnabled = true,
}) async {
  final db = openTestDatabase();
  await _seedCash(db);
  final fake = scanner ?? FakeReceiptScanner();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        receiptScannerProvider.overrideWithValue(fake),
        receiptScanEnabledProvider.overrideWith(
          (ref) => Stream.value(scanEnabled),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('openSheetButton'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const QuickAddSheet(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (db: db, scanner: fake);
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('openSheetButton')));
  await tester.pumpAndSettle();
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

/// Runs a scan through the source dialog, picking [sourceKey].
Future<void> _runScan(WidgetTester tester, Key sourceKey) async {
  await tester.tap(find.byKey(const Key('quickAddScanReceipt')));
  await tester.pumpAndSettle();
  expect(find.byKey(sourceKey), findsOneWidget);
  await tester.tap(find.byKey(sourceKey));
  await tester.pump();
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  group('receipt scan flow', () {
    testWidgets('successful scan prefills and never auto-saves', (
      tester,
    ) async {
      final env = await _pumpHost(
        tester,
        scanner: FakeReceiptScanner(
          result: const ReceiptScanResult(ocrText: _wholeFoodsOcr),
        ),
      );
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceGallery'));

        // The fake saw the gallery choice.
        expect(env.scanner.scannedSources, [ReceiptImageSource.gallery]);
        // Amount, date, and payee are prefilled…
        expect(find.text(r'$6.16'), findsOneWidget);
        expect(find.text('10/15/2026'), findsOneWidget);
        expect(find.text('WHOLE FOODS MARKET'), findsOneWidget);
        // …the review notice is shown…
        expect(find.byKey(const Key('receiptScanNotice')), findsOneWidget);
        expect(find.byKey(const Key('quickAddError')), findsNothing);
        // …and nothing was saved: the user must still tap Save.
        final rows = await env.db.select(env.db.transactions).get();
        expect(rows, isEmpty);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('camera choice is routed to the scanner', (tester) async {
      final env = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceCamera'));
        expect(env.scanner.scannedSources, [ReceiptImageSource.camera]);
        // Empty OCR text degrades to a message, not a crash.
        expect(find.textContaining("Couldn't read any text"), findsOneWidget);
        expect(find.byKey(const Key('receiptScanNotice')), findsNothing);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('dismissing the source dialog does nothing', (tester) async {
      final env = await _pumpHost(tester);
      try {
        await _openSheet(tester);
        await tester.tap(find.byKey(const Key('quickAddScanReceipt')));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(10, 10)); // dismiss the dialog
        await tester.pumpAndSettle();
        expect(env.scanner.scannedSources, isEmpty);
        expect(find.byKey(const Key('receiptScanNotice')), findsNothing);
        expect(find.byKey(const Key('quickAddError')), findsNothing);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('permission denial shows a message, manual flow unchanged', (
      tester,
    ) async {
      final env = await _pumpHost(
        tester,
        scanner: FakeReceiptScanner(
          failure: ReceiptScanFailure.permissionDenied,
        ),
      );
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceCamera'));
        expect(find.textContaining('permission was denied'), findsOneWidget);
        // Nothing prefilled: the manual flow is untouched.
        expect(find.text(r'$6.16'), findsNothing);
        expect(find.text('WHOLE FOODS MARKET'), findsNothing);
        expect(find.byKey(const Key('receiptScanNotice')), findsNothing);
        final rows = await env.db.select(env.db.transactions).get();
        expect(rows, isEmpty);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('OCR failure shows a message', (tester) async {
      final env = await _pumpHost(
        tester,
        scanner: FakeReceiptScanner(failure: ReceiptScanFailure.ocrFailed),
      );
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceGallery'));
        expect(find.textContaining('went wrong while reading'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('unavailable scanner shows a message', (tester) async {
      final env = await _pumpHost(
        tester,
        scanner: FakeReceiptScanner(failure: ReceiptScanFailure.unavailable),
      );
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceGallery'));
        expect(find.textContaining("can't capture or read"), findsOneWidget);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('picker cancellation does nothing', (tester) async {
      final env = await _pumpHost(
        tester,
        scanner: FakeReceiptScanner(failure: ReceiptScanFailure.cancelled),
      );
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceGallery'));
        expect(env.scanner.scannedSources, [ReceiptImageSource.gallery]);
        expect(find.byKey(const Key('quickAddError')), findsNothing);
        expect(find.byKey(const Key('receiptScanNotice')), findsNothing);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('notice dismisses', (tester) async {
      final env = await _pumpHost(
        tester,
        scanner: FakeReceiptScanner(
          result: const ReceiptScanResult(ocrText: _wholeFoodsOcr),
        ),
      );
      try {
        await _openSheet(tester);
        await _runScan(tester, const Key('receiptSourceGallery'));
        expect(find.byKey(const Key('receiptScanNotice')), findsOneWidget);
        await tester.tap(find.byKey(const Key('receiptScanNoticeDismiss')));
        await tester.pump();
        expect(find.byKey(const Key('receiptScanNotice')), findsNothing);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('scan button is hidden when the flag is off', (tester) async {
      final env = await _pumpHost(tester, scanEnabled: false);
      try {
        await _openSheet(tester);
        expect(find.byKey(const Key('quickAddScanReceipt')), findsNothing);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });

    testWidgets('scan button is hidden in edit mode', (tester) async {
      final env = await _pumpHost(tester);
      try {
        await env.db.transactionsDao.createTransaction(
          type: TransactionType.expense,
          amountMinor: 100,
          currencyCode: 'USD',
          accountId: (await env.db.accountsDao.getAccounts()).first.id,
          occurredAt: DateTime(2026, 10),
        );
        final tx = (await env.db.transactionsDao.getTransactions()).first;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(env.db),
              receiptScannerProvider.overrideWithValue(env.scanner),
              receiptScanEnabledProvider.overrideWith(
                (ref) => Stream.value(true),
              ),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    key: const Key('openSheetButton'),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => QuickAddSheet(transaction: tx),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _openSheet(tester);
        expect(find.byKey(const Key('quickAddScanReceipt')), findsNothing);
      } finally {
        await _closeDatabase(tester, env.db);
      }
    });
  });
}
