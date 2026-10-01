import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/daos/reports_dao.dart';
import 'package:budgetwise/core/database/tables/accounts.dart';
import 'package:budgetwise/core/database/tables/categories.dart';
import 'package:budgetwise/core/database/tables/transactions.dart';
import 'package:budgetwise/core/money/money.dart';
import 'package:budgetwise/core/money/money_format.dart';
import 'package:budgetwise/core/utils/periods.dart';
import 'package:budgetwise/features/accounts/data/accounts_providers.dart';
import 'package:budgetwise/features/calendar/data/calendar_providers.dart';
import 'package:budgetwise/features/calendar/domain/calendar_heat.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_day_sheet.dart';
import 'package:budgetwise/features/calendar/presentation/calendar_screen.dart';
import 'package:budgetwise/features/reports/data/reports_providers.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/transactions/data/transactions_providers.dart';
import 'package:budgetwise/features/transactions/presentation/transaction_detail_sheet.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

final DatePeriod _september2026 = customPeriod(
  DateTime(2026, 9),
  DateTime(2026, 9, 30),
);

final _account = Account(
  id: 'a-cash',
  name: 'Cash',
  type: AccountType.cash,
  currencyCode: 'PHP',
  openingBalanceMinor: 0,
  openingDate: DateTime(2026),
  isArchived: false,
  sortOrder: 0,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

final _food = Category(
  id: 'c-food',
  name: 'Food',
  kind: CategoryKind.expense,
  isArchived: false,
  sortOrder: 0,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Transaction _tx({
  required String id,
  required TransactionType type,
  required int amountMinor,
  required DateTime occurredAt,
  String? payee,
}) => Transaction(
  id: id,
  type: type,
  amountMinor: amountMinor,
  currencyCode: 'PHP',
  accountId: 'a-cash',
  categoryId: 'c-food',
  payee: payee,
  occurredAt: occurredAt,
  createdAt: occurredAt,
  updatedAt: occurredAt,
);

DayTotal _dayTotal(int day, int total, int count) => DayTotal(
  day: DateTime(2026, 9, day),
  currencyCode: 'PHP',
  totalMinor: total,
  count: count,
);

/// The September 2026 fixture: spend on the 5th (2 expenses), income on
/// the 6th, a transfer on the 7th.
CalendarMonthView _septemberFixture() => buildCalendarMonthView(
  month: _september2026,
  currencyCode: 'PHP',
  expenseByDay: [_dayTotal(5, 10000, 2)],
  incomeByDay: [_dayTotal(6, 100000, 1)],
  transferByDay: [_dayTotal(7, 5000, 1)],
);

CalendarMonthView _emptyFixture() => buildCalendarMonthView(
  month: _september2026,
  currencyCode: 'PHP',
  expenseByDay: const [],
  incomeByDay: const [],
  transferByDay: const [],
);

/// Pumps [CalendarScreen] with the month-view provider overridden by a
/// fixture.
///
/// [month] fixes the anchored month (null = the real current month);
/// [dayTransactions] overrides the day sheet's transaction stream per
/// day; [monthView] null means the provider yields null (no currency has
/// data), which renders the same empty state as an empty month.
Future<void> _pumpCalendar(
  WidgetTester tester, {
  required CalendarMonthView? monthView,
  DatePeriod? month,
  Map<DateTime, List<Transaction>> dayTransactions = const {},
}) async {
  final overrides = [
    if (month != null) calendarMonthProvider.overrideWithValue(month),
    calendarMonthViewProvider.overrideWithValue(AsyncValue.data(monthView)),
    reportCurrenciesProvider.overrideWithValue(const AsyncValue.data(['PHP'])),
    reportsMonthStartDayProvider.overrideWithValue(1),
    accountsStreamProvider.overrideWithValue(AsyncValue.data([_account])),
    categoriesStreamProvider(CategoryKind.expense)
        .overrideWithValue(AsyncValue.data([_food])),
    categoriesStreamProvider(CategoryKind.income)
        .overrideWithValue(const AsyncValue.data([])),
    // MoneyText reads the privacy flag; pin it off so fixture amounts
    // render normally without touching the database.
    privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
  ];
  for (final entry in dayTransactions.entries) {
    overrides.add(
      calendarDayTransactionsProvider(entry.key)
          .overrideWithValue(AsyncValue.data(entry.value)),
    );
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: CalendarScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('CalendarScreen', () {
    testWidgets('renders the month grid with day cells from fixtures', (
      tester,
    ) async {
      await _pumpCalendar(
        tester,
        month: _september2026,
        monthView: _septemberFixture(),
      );

      expect(find.text('September 2026'), findsOneWidget);
      // Tappable cells for days with and without transactions.
      expect(find.byKey(const Key('calDay-2026-09-05')), findsOneWidget);
      expect(find.byKey(const Key('calDay-2026-09-15')), findsOneWidget);
      // September 1 2026 is a Tuesday: the grid starts Monday Aug 31 and
      // that filler cell is inert (no day key).
      expect(find.byKey(const Key('calDay-2026-08-31')), findsNothing);
      expect(find.text('31'), findsOneWidget); // the filler label
    });

    testWidgets('tap a day opens the day sheet with its transactions', (
      tester,
    ) async {
      final day = DateTime(2026, 9, 5);
      final tx1 = _tx(
        id: 't-1',
        type: TransactionType.expense,
        amountMinor: 6000,
        occurredAt: day,
        payee: 'Jollibee',
      );
      final tx2 = _tx(
        id: 't-2',
        type: TransactionType.expense,
        amountMinor: 4000,
        occurredAt: day,
        payee: 'McDo',
      );
      await _pumpCalendar(
        tester,
        month: _september2026,
        monthView: _septemberFixture(),
        dayTransactions: {
          day: [tx1, tx2],
        },
      );

      await tester.tap(find.byKey(const Key('calDay-2026-09-05')));
      await tester.pumpAndSettle();

      expect(find.byType(CalendarDaySheet), findsOneWidget);
      expect(find.byKey(const Key('txTile-t-1')), findsOneWidget);
      expect(find.byKey(const Key('txTile-t-2')), findsOneWidget);
      // Day totals: 10000 expenses in PHP, no income.
      final expectedExpense = formatMoney(
        const Money(minorUnits: 10000, currencyCode: 'PHP'),
        locale: 'en',
      );
      expect(find.text(expectedExpense), findsOneWidget);
    });

    testWidgets('tap-through on a sheet row opens the detail sheet', (
      tester,
    ) async {
      final day = DateTime(2026, 9, 5);
      final tx1 = _tx(
        id: 't-1',
        type: TransactionType.expense,
        amountMinor: 6000,
        occurredAt: day,
        payee: 'Jollibee',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarMonthProvider.overrideWithValue(_september2026),
            calendarMonthViewProvider.overrideWithValue(
              AsyncValue.data(_septemberFixture()),
            ),
            reportCurrenciesProvider.overrideWithValue(
              const AsyncValue.data(['PHP']),
            ),
            reportsMonthStartDayProvider.overrideWithValue(1),
            accountsStreamProvider.overrideWithValue(
              AsyncValue.data([_account]),
            ),
            categoriesStreamProvider(CategoryKind.expense)
                .overrideWithValue(AsyncValue.data([_food])),
            categoriesStreamProvider(CategoryKind.income)
                .overrideWithValue(const AsyncValue.data([])),
            calendarDayTransactionsProvider(day)
                .overrideWithValue(AsyncValue.data([tx1])),
            // MoneyText reads the privacy flag; pin it off so fixture
            // amounts render normally without touching the database.
            privacyModeProvider.overrideWithValue(const AsyncValue.data(false)),
            transactionStreamProvider('t-1')
                .overrideWithValue(AsyncValue.data(tx1)),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: CalendarScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('calDay-2026-09-05')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('txTile-t-1')));
      await tester.pumpAndSettle();

      expect(find.byType(TransactionDetailSheet), findsOneWidget);
    });

    testWidgets('month navigation changes the shown month', (tester) async {
      await _pumpCalendar(tester, monthView: _septemberFixture());

      final now = DateTime.now();
      final current = monthlyPeriod(now);
      final previous = previousMonthlyPeriod(current);
      final currentLabel = DateFormat.yMMMM('en').format(current.start);
      final previousLabel = DateFormat.yMMMM('en').format(previous.start);

      expect(find.text(currentLabel), findsOneWidget);
      // The next chevron is disabled on the current month.
      final nextButton = tester.widget<IconButton>(
        find.byKey(const Key('calNextMonth')),
      );
      expect(nextButton.onPressed, isNull);

      await tester.tap(find.byKey(const Key('calPrevMonth')));
      await tester.pumpAndSettle();

      expect(find.text(previousLabel), findsOneWidget);
      expect(find.text(currentLabel), findsNothing);
      // After stepping back, the next chevron re-enables.
      await tester.tap(find.byKey(const Key('calNextMonth')));
      await tester.pumpAndSettle();
      expect(find.text(currentLabel), findsOneWidget);
    });

    testWidgets('empty month shows the empty state, not the grid', (
      tester,
    ) async {
      await _pumpCalendar(
        tester,
        month: _september2026,
        monthView: _emptyFixture(),
      );

      expect(find.text('No transactions this month'), findsOneWidget);
      expect(find.byKey(const Key('calEmptyAdd')), findsOneWidget);
      expect(find.byKey(const Key('calDay-2026-09-05')), findsNothing);
    });

    testWidgets('null view (no currency data) shows the empty state', (
      tester,
    ) async {
      await _pumpCalendar(tester, month: _september2026, monthView: null);

      expect(find.text('No transactions this month'), findsOneWidget);
      expect(find.byKey(const Key('calDay-2026-09-05')), findsNothing);
    });
  });
}
