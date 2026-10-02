import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/goals/presentation/goal_detail_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/database/test_database.dart';

/// Seeds a goal with 55 contributions (distinct notes/dates, newest last)
/// and pumps its detail screen.
///
/// The contribution history stream is unbounded, so the screen caps the
/// rendered rows at 50 with a "show more" button instead of building every
/// row eagerly.
Future<AppDatabase> _pumpDetail(WidgetTester tester) async {
  final db = openTestDatabase();
  final goalId = await db.goalsDao.createGoal(
    name: 'Bike',
    targetAmountMinor: 1000000,
    currencyCode: 'PHP',
  );
  final base = DateTime(2026);
  await db.transaction(() async {
    for (var i = 0; i < 55; i++) {
      await db.goalsDao.addContribution(
        goalId: goalId,
        amountMinor: 1000,
        date: base.add(Duration(days: i)),
        note: 'note-$i',
      );
    }
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GoalDetailScreen(goalId: goalId),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  group('goal history pagination', () {
    testWidgets('history caps at 50 rows with a show-more button', (
      tester,
    ) async {
      final db = await _pumpDetail(tester);
      try {
        // Newest 50 visible (note-54 newest … note-5); oldest 5 capped.
        // Rows are built eagerly inside the detail ListView, so offstage
        // matching is enough to prove the cap.
        expect(find.text('note-54', skipOffstage: false), findsOneWidget);
        expect(find.text('note-5', skipOffstage: false), findsOneWidget);
        expect(find.text('note-4', skipOffstage: false), findsNothing);
        expect(find.text('note-0', skipOffstage: false), findsNothing);
        // The button is below the fold (built eagerly, offstage).
        expect(
          find.byKey(const Key('goalHistoryShowMore'), skipOffstage: false),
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
          find.byKey(const Key('goalHistoryShowMore')),
          500,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('goalHistoryShowMore')));
        await tester.pumpAndSettle();

        expect(find.text('note-0', skipOffstage: false), findsOneWidget);
        expect(find.text('note-4', skipOffstage: false), findsOneWidget);
        expect(find.byKey(const Key('goalHistoryShowMore')), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
