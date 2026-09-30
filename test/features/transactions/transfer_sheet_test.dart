import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/features/accounts/domain/account_balance.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds a USD and a PHP cash account.
Future<({String usdId, String phpId})> _seedUsdAndPhp(AppDatabase db) async {
  final usdId = await db.accountsDao.createAccount(
    name: 'USD Cash',
    type: AccountType.cash,
    currencyCode: 'USD',
  );
  final phpId = await db.accountsDao.createAccount(
    name: 'PHP Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
  );
  return (usdId: usdId, phpId: phpId);
}

Future<AppDatabase> _pumpHost(WidgetTester tester) async {
  final db = openTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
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
  return db;
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('openSheetButton')));
  await tester.pumpAndSettle();
}

Future<void> _enterDigits(WidgetTester tester, String digits) async {
  for (final char in digits.split('')) {
    await tester.tap(find.byKey(Key('keypad-digit-$char')));
    await tester.pump();
  }
}

Future<void> _selectType(WidgetTester tester, String label) async {
  final segment = find.text(label);
  await tester.ensureVisible(segment);
  await tester.pumpAndSettle();
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

Future<void> _pickFromAccount(WidgetTester tester, String name) async {
  final row = find.byKey(const Key('quickAddAccountRow'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SimpleDialogOption, name));
  await tester.pumpAndSettle();
}

Future<void> _pickToAccount(WidgetTester tester, String accountId) async {
  final row = find.byKey(const Key('quickAddToAccountRow'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('account-option-$accountId')));
  await tester.pumpAndSettle();
}

/// Enters text and lets the field's post-frame callbacks settle (two
/// pumps), otherwise popping the sheet on save can hang fake-async cleanup.
Future<void> _enterSheetText(WidgetTester tester, Key key, String text) async {
  final field = find.byKey(key);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
  await tester.pump();
  await tester.pump();
}

Future<void> _tapSave(WidgetTester tester) async {
  final save = find.byKey(const Key('quickAddSave'));
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('QuickAddSheet transfers', () {
    testWidgets('cross-currency transfer with rate and fee', (tester) async {
      final db = await _pumpHost(tester);
      try {
        final seeds = await _seedUsdAndPhp(db);
        await _openSheet(tester);

        await _enterDigits(tester, '10000');
        await _selectType(tester, 'Transfer');
        // 'PHP Cash' sorts before 'USD Cash', so pick the source explicitly.
        await _pickFromAccount(tester, 'USD Cash');
        await _pickToAccount(tester, seeds.phpId);

        // Rate field appears only across currencies.
        expect(find.byKey(const Key('quickAddRateField')), findsOneWidget);
        await _enterSheetText(tester, const Key('quickAddRateField'), '58.5');
        // Converted preview uses the exact balance math.
        expect(find.textContaining('Receives'), findsOneWidget);

        await _enterSheetText(tester, const Key('quickAddFeeField'), '2.50');
        await _tapSave(tester);

        final rows = await db.select(db.transactions).get();
        expect(rows, hasLength(1));
        final row = rows.single;
        expect(row.type, TransactionType.transfer);
        expect(row.accountId, seeds.usdId);
        expect(row.toAccountId, seeds.phpId);
        expect(row.amountMinor, 10000);
        expect(row.currencyCode, 'USD');
        expect(row.exchangeRate, '58.5');
        expect(row.transferFeeMinor, 250);

        final accounts = await db.select(db.accounts).get();
        final usd = accounts.firstWhere((a) => a.id == seeds.usdId);
        final php = accounts.firstWhere((a) => a.id == seeds.phpId);
        expect(AccountBalance.of(usd, rows).minorUnits, -(10000 + 250));
        expect(AccountBalance.of(php, rows).minorUnits, 585000);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('invalid rate blocks the save', (tester) async {
      final db = await _pumpHost(tester);
      try {
        final seeds = await _seedUsdAndPhp(db);
        await _openSheet(tester);

        await _enterDigits(tester, '10000');
        await _selectType(tester, 'Transfer');
        await _pickFromAccount(tester, 'USD Cash');
        await _pickToAccount(tester, seeds.phpId);
        await _enterSheetText(
          tester,
          const Key('quickAddRateField'),
          'not-a-rate',
        );
        await _tapSave(tester);

        expect(find.text('Enter a valid exchange rate'), findsOneWidget);
        expect(await db.select(db.transactions).get(), isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('missing rate blocks a cross-currency save', (tester) async {
      final db = await _pumpHost(tester);
      try {
        final seeds = await _seedUsdAndPhp(db);
        await _openSheet(tester);

        await _enterDigits(tester, '10000');
        await _selectType(tester, 'Transfer');
        await _pickFromAccount(tester, 'USD Cash');
        await _pickToAccount(tester, seeds.phpId);
        await _tapSave(tester);

        expect(find.text('Enter the exchange rate'), findsOneWidget);
        expect(await db.select(db.transactions).get(), isEmpty);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('same-currency transfer shows no rate field', (tester) async {
      final db = await _pumpHost(tester);
      try {
        final firstId = await db.accountsDao.createAccount(
          name: 'Wallet',
          type: AccountType.cash,
          currencyCode: 'USD',
        );
        final secondId = await db.accountsDao.createAccount(
          name: 'Savings',
          type: AccountType.bank,
          currencyCode: 'USD',
        );
        await _openSheet(tester);

        await _enterDigits(tester, '5000');
        await _selectType(tester, 'Transfer');
        await _pickFromAccount(tester, 'Wallet');
        await _pickToAccount(tester, secondId);

        expect(find.byKey(const Key('quickAddRateField')), findsNothing);
        expect(find.byKey(const Key('quickAddFeeField')), findsOneWidget);
        await _tapSave(tester);

        final rows = await db.select(db.transactions).get();
        expect(rows, hasLength(1));
        final row = rows.single;
        expect(row.type, TransactionType.transfer);
        expect(row.accountId, firstId);
        expect(row.toAccountId, secondId);
        expect(row.amountMinor, 5000);
        expect(row.exchangeRate, isNull);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
