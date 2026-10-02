import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/core/tips/feature_tip_card.dart';
import 'package:budgetwise/core/tips/feature_tips.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../database/test_database.dart';

/// Pumps a [FeatureTipCard] for [FeatureTipId.budgets] on [db].
Future<void> pumpTipCard(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FeatureTipCard(
            tipId: FeatureTipId.budgets,
            icon: Icons.lightbulb_outlined,
            title: 'Tip title',
            body: 'Tip body.',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Unmounts the widget tree and closes [db] (the codebase's cleanup
/// pattern: unmount first so drift stream subscriptions cancel).
Future<void> closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(Container());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('FeatureTipCard', () {
    testWidgets('shows the tip while unseen', (tester) async {
      final db = openTestDatabase();
      try {
        await pumpTipCard(tester, db);
        expect(
          find.byKey(const Key('tipCard-tips.budgetsSeen')),
          findsOneWidget,
        );
        expect(find.text('Tip title'), findsOneWidget);
        expect(find.text('Tip body.'), findsOneWidget);
      } finally {
        await closeDatabase(tester, db);
      }
    });

    testWidgets('dismiss persists the seen flag and hides the card', (
      tester,
    ) async {
      final db = openTestDatabase();
      try {
        await pumpTipCard(tester, db);
        await tester.tap(find.byKey(const Key('tipDismiss-tips.budgetsSeen')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tipCard-tips.budgetsSeen')), findsNothing);
        expect(
          await FeatureTips(db.settingsDao).isSeen(FeatureTipId.budgets),
          isTrue,
        );
      } finally {
        await closeDatabase(tester, db);
      }
    });

    testWidgets('stays hidden once seen', (tester) async {
      final db = openTestDatabase();
      await FeatureTips(db.settingsDao).markSeen(FeatureTipId.budgets);
      try {
        await pumpTipCard(tester, db);
        expect(find.byKey(const Key('tipCard-tips.budgetsSeen')), findsNothing);
      } finally {
        await closeDatabase(tester, db);
      }
    });
  });
}
