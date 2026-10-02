import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/budgets.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/budgets/budgets_screen.dart';
import 'package:budgetwise/features/dashboard/dashboard_screen.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/reports/reports_screen.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:budgetwise/features/transactions/presentation/quick_add_sheet.dart';
import 'package:budgetwise/features/transactions/transactions_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../core/database/test_database.dart';

/// Pumps [app] with the text scaler forced to 200% of the user's setting.
///
/// Uses the Flutter 3.47 `textScaler` API (`textScaleFactor` is
/// deprecated). WidgetsApp never introduces its own MediaQuery, so the
/// wrapper below the test binding's View propagates to the whole app.
Future<void> _pumpAt200Percent(WidgetTester tester, Widget app) async {
  final data = MediaQueryData.fromView(tester.view)
      .copyWith(textScaler: const TextScaler.linear(2));
  await tester.pumpWidget(MediaQuery(data: data, child: app));
  await tester.pumpAndSettle();
}

/// Fails when any Flutter error — e.g. a RenderFlex overflow — was
/// reported while pumping at 200% text scale.
void _expectNoRenderErrors(WidgetTester tester, String screen) {
  final errors = <Object>[];
  Object? error;
  do {
    error = tester.takeException();
    if (error != null) errors.add(error);
  } while (error != null);
  expect(errors, isEmpty, reason: '$screen overflowed at 200% text scale');
}

/// Verifies the forced text scaler actually reached the app: a probe text
/// rendered at 200% must be twice as tall as at 100%.
Future<void> _verifyScalerApplies(WidgetTester tester) async {
  const probe = Text('probe', key: Key('scalerProbe'));
  await tester.pumpWidget(
    const MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(2)),
      child: MaterialApp(home: Scaffold(body: probe)),
    ),
  );
  await tester.pumpAndSettle();
  final scaledHeight = tester.getSize(find.byKey(const Key('scalerProbe')));
  await tester.pumpWidget(
    const MediaQuery(
      data: MediaQueryData(),
      child: MaterialApp(home: Scaffold(body: probe)),
    ),
  );
  await tester.pumpAndSettle();
  final baseHeight = tester.getSize(find.byKey(const Key('scalerProbe')));
  expect(scaledHeight.height, closeTo(baseHeight.height * 2, 0.5));
}

Future<AppDatabase> _seedLedger(AppDatabase db) async {
  final accountId = await db.accountsDao.createAccount(
    name: 'Cash',
    type: AccountType.cash,
    currencyCode: 'PHP',
    openingBalanceMinor: 100000,
    openingDate: dateOnly(DateTime.now()),
  );
  final categoryId = await db.categoriesDao.createCategory(
    name: 'Groceries',
    kind: CategoryKind.expense,
  );
  final today = dateOnly(DateTime.now());
  await db.transactionsDao.createTransaction(
    type: TransactionType.income,
    amountMinor: 500000,
    currencyCode: 'PHP',
    accountId: accountId,
    occurredAt: today,
  );
  await db.transactionsDao.createTransaction(
    type: TransactionType.expense,
    amountMinor: 12500,
    currencyCode: 'PHP',
    accountId: accountId,
    categoryId: categoryId,
    payee: 'Jollibee',
    occurredAt: today,
  );
  return db;
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

Widget _routerApp(AppDatabase db, Widget screen) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [GoRoute(path: '/', builder: (context, state) => screen)],
  );
  return ProviderScope(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
    child: MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  group('200% text scale', () {
    testWidgets('the forced scaler reaches the app', (tester) async {
      await _verifyScalerApplies(tester);
    });

    testWidgets('dashboard has no overflow at 200%', (tester) async {
      final db = await _seedLedger(openTestDatabase());
      try {
        await _pumpAt200Percent(
          tester,
          _routerApp(db, const DashboardScreen()),
        );
        _expectNoRenderErrors(tester, 'dashboard');
        // Critical content stays reachable: scroll the "see all" link
        // into view (proves the lazy list can reach it at 200%).
        await tester.scrollUntilVisible(
          find.byKey(const Key('dashSeeAll')),
          400,
          scrollable: find.byType(Scrollable).first,
        );
        _expectNoRenderErrors(tester, 'dashboard after scroll');
        expect(find.byKey(const Key('dashSeeAll')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('transactions list has no overflow at 200%', (tester) async {
      final db = await _seedLedger(openTestDatabase());
      try {
        await _pumpAt200Percent(
          tester,
          _routerApp(db, const TransactionsScreen()),
        );
        _expectNoRenderErrors(tester, 'transactions');
        expect(find.byKey(const Key('monthLabel')), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('loadOlderButton')),
          400,
          scrollable: find.byType(Scrollable).first,
        );
        _expectNoRenderErrors(tester, 'transactions after scroll');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('budgets screen has no overflow at 200%', (tester) async {
      final db = await _seedLedger(openTestDatabase());
      try {
        await db.budgetsDao.createBudget(
          name: 'Groceries',
          scope: BudgetScope.overall,
          amountMinor: 2000000,
          currencyCode: 'PHP',
          periodType: BudgetPeriodType.monthly,
          anchorStartDate: dateOnly(DateTime.now()),
        );
        await _pumpAt200Percent(tester, _routerApp(db, const BudgetsScreen()));
        _expectNoRenderErrors(tester, 'budgets');
        expect(find.byKey(const Key('budgetsTitle')), findsOneWidget);
        expect(find.byKey(const Key('addBudgetButton')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('reports screen has no overflow at 200%', (tester) async {
      final db = openTestDatabase();
      try {
        await _pumpAt200Percent(
          tester,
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
        _expectNoRenderErrors(tester, 'reports');
        // The period chips and the calendar entry stay reachable.
        await tester.scrollUntilVisible(
          find.byKey(const Key('reportPeriodChip-thisMonth')),
          400,
          scrollable: find.byType(Scrollable).first,
        );
        _expectNoRenderErrors(tester, 'reports after scroll');
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('quick-add sheet has no overflow at 200%', (tester) async {
      final db = await _seedLedger(openTestDatabase());
      try {
        await _pumpAt200Percent(
          tester,
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(body: QuickAddSheet()),
            ),
          ),
        );
        _expectNoRenderErrors(tester, 'quick-add');
        // The save button stays reachable at the bottom of the sheet.
        await tester.scrollUntilVisible(
          find.byKey(const Key('quickAddSave')),
          400,
          scrollable: find
              .descendant(
                of: find.byType(QuickAddSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        _expectNoRenderErrors(tester, 'quick-add after scroll');
        expect(find.byKey(const Key('quickAddSave')), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
