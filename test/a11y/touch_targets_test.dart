import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/recurring_rules.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/recurring/data/recurring_service.dart';
import 'package:budgetwise/features/recurring/presentation/upcoming_bills_screen.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/settings/presentation/appearance_screen.dart';
import 'package:budgetwise/features/setup/data/setup_settings.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../core/database/test_database.dart';

/// Asserts the first widget matching [finder] has a tap target of at
/// least 48x48 logical pixels.
///
/// `tester.getSize` resolves through composite widgets to the first
/// render box, which for Material buttons includes the padded tap-target
/// area — so this measures the effective touch target, not just the
/// visible widget.
void _expectMinTapTarget(WidgetTester tester, Finder finder, String name) {
  expect(finder, findsWidgets, reason: '$name: widget not found');
  final size = tester.getSize(finder.first);
  expect(
    size.width,
    greaterThanOrEqualTo(48),
    reason: '$name: width ${size.width} < 48',
  );
  expect(
    size.height,
    greaterThanOrEqualTo(48),
    reason: '$name: height ${size.height} < 48',
  );
}

Widget _l10nApp(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

Future<AppDatabase> _seedAccount(AppDatabase db) async {
  await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
    openingBalanceMinor: 100000,
    openingDate: dateOnly(DateTime.now()),
  );
  return db;
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('minimum 48dp tap targets', () {
    testWidgets('quick-add sheet: keypad keys, type switcher, save', (
      tester,
    ) async {
      final db = await _seedAccount(openTestDatabase());
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: _l10nApp(const QuickAddSheet()),
          ),
        );
        await tester.pumpAndSettle();

        _expectMinTapTarget(
          tester,
          find.byKey(const Key('keypad-digit-5')),
          'keypad digit key',
        );
        _expectMinTapTarget(
          tester,
          find.byKey(const Key('keypad-backspace')),
          'keypad backspace key',
        );
        _expectMinTapTarget(
          tester,
          find.byWidgetPredicate((w) => w is SegmentedButton),
          'type switcher',
        );
        _expectMinTapTarget(
          tester,
          find.byKey(const Key('quickAddSave')),
          'save button',
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('transactions screen: FAB and month chevrons', (tester) async {
      final db = openTestDatabase();
      try {
        await db.accountsDao.createAccount(
          name: 'Cash',
          type: AccountType.cash,
          currencyCode: 'PHP',
          openingBalanceMinor: 100000,
          openingDate: dateOnly(DateTime.now()),
        );
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const TransactionsScreen(),
            ),
          ],
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp.router(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        _expectMinTapTarget(
          tester,
          find.byType(FloatingActionButton),
          'add-transaction FAB',
        );
        _expectMinTapTarget(
          tester,
          find.byKey(const Key('monthPrevious')),
          'previous-month chevron',
        );
        _expectMinTapTarget(
          tester,
          find.byKey(const Key('monthNext')),
          'next-month chevron',
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('reports screen: period preset chips', (tester) async {
      final db = openTestDatabase();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              reportCurrenciesProvider.overrideWithValue(
                const AsyncValue.data(['PHP']),
              ),
              donutViewProvider.overrideWithValue(const AsyncValue.data(null)),
              incomeExpenseBarsViewProvider.overrideWithValue(
                const AsyncValue.data(null),
              ),
              dailySpendViewProvider.overrideWithValue(
                const AsyncValue.data(null),
              ),
              budgetOverlayViewProvider.overrideWithValue(
                const AsyncValue.data(null),
              ),
              netWorthTrendViewProvider.overrideWithValue(
                const AsyncValue.data(null),
              ),
              privacyModeProvider.overrideWithValue(
                const AsyncValue.data(false),
              ),
              // Pin the color-blind toggle so chart cards never touch the
              // real database (see reports_golden_test.dart).
              colorBlindSafeChartsProvider.overrideWithValue(
                const AsyncValue.data(false),
              ),
            ],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: ReportsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        _expectMinTapTarget(
          tester,
          find.byKey(const Key('reportPeriodChip-thisMonth')),
          'period preset chip',
        );
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('appearance screen: seed swatches', (tester) async {
      final db = openTestDatabase();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: _l10nApp(const AppearanceScreen()),
          ),
        );
        await tester.pumpAndSettle();

        _expectMinTapTarget(
          tester,
          find.byKey(const Key('seedColor-ff0b6e4f')),
          'seed color swatch',
        );
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('bills screen: mark-paid button', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final db = openTestDatabase();
      try {
        final accountId = await db.accountsDao.createAccount(
          name: 'Checking',
          type: AccountType.bank,
          currencyCode: 'PHP',
          openingBalanceMinor: 100000,
          openingDate: dateOnly(DateTime.now()),
        );
        final ruleId = await RecurringService(db).createRule(
          RecurringRuleDraft(
            name: 'Gym',
            type: TransactionType.expense,
            amountMinor: 150000,
            currencyCode: 'PHP',
            accountId: accountId,
            frequency: RecurrenceFrequency.weekly,
            startDate: dateOnly(DateTime.now()),
            mode: RecurringMode.askFirst,
          ),
        );
        await SetupSettings(db.settingsDao).setSetupComplete();
        final router = GoRouter(
          initialLocation: '/bills',
          routes: [
            GoRoute(
              path: '/bills',
              builder: (context, state) => const UpcomingBillsScreen(),
            ),
            GoRoute(
              path: '/subscriptions',
              builder: (context, state) => const Text('subscriptions'),
            ),
          ],
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp.router(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final today = dateOnly(DateTime.now());
        final button = find.byKey(
          Key('markPaid-$ruleId-${today.year}-${today.month}-${today.day}'),
        );
        await tester.scrollUntilVisible(button, 300);
        _expectMinTapTarget(tester, button, 'mark-paid button');
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
