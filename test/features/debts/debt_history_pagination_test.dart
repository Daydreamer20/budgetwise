import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/database/tables/debts.dart';
import 'package:budgetwise/features/debts/presentation/debt_detail_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds a debt with 55 payments (distinct notes/dates, newest last) and
/// pumps its detail screen.
///
/// The payment history stream is unbounded, so the screen caps the
/// rendered rows at 50 with a "show more" button instead of building every
/// row eagerly.
Future<AppDatabase> _pumpDetail(WidgetTester tester) async {
  final db = openTestDatabase();
  final debtId = await db.debtsDao.createDebt(
    direction: DebtDirection.lent,
    counterparty: 'Juan',
    amountMinor: 100000,
    currencyCode: 'PHP',
    date: DateTime(2026),
  );
  final base = DateTime(2026, 1, 2);
  await db.transaction(() async {
    for (var i = 0; i < 55; i++) {
      await db.debtsDao.addPayment(
        debtId: debtId,
        amountMinor: 1000,
        date: base.add(Duration(days: i)),
        note: 'paynote-$i',
      );
    }
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DebtDetailScreen(debtId: debtId),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  group('debt history pagination', () {
    testWidgets('history caps at 50 rows with a show-more button', (
      tester,
    ) async {
      final db = await _pumpDetail(tester);
      try {
        // Newest 50 visible (paynote-54 newest … paynote-5); oldest 5
        // capped. Rows are built eagerly inside the detail ListView, so
        // offstage matching is enough to prove the cap.
        expect(find.text('paynote-54', skipOffstage: false), findsOneWidget);
        expect(find.text('paynote-5', skipOffstage: false), findsOneWidget);
        expect(find.text('paynote-4', skipOffstage: false), findsNothing);
        expect(find.text('paynote-0', skipOffstage: false), findsNothing);
        // The button is below the fold (built eagerly, offstage).
        expect(
          find.byKey(const Key('debtHistoryShowMore'), skipOffstage: false),
          findsOneWidget,
        );
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('show-more reveals the remaining rows', (tester) async {
      final db = await _pumpDetail(tester);
      try {
        await tester.scrollUntilVisible(
          find.byKey(const Key('debtHistoryShowMore')),
          500,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('debtHistoryShowMore')));
        await tester.pumpAndSettle();

        expect(find.text('paynote-0', skipOffstage: false), findsOneWidget);
        expect(find.text('paynote-4', skipOffstage: false), findsOneWidget);
        expect(find.byKey(const Key('debtHistoryShowMore')), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
