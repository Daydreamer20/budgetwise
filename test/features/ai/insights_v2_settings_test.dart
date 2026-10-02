import 'package:budgetwise/core/database/app_database.dart';
import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/ai/data/ai_settings.dart';
import 'package:budgetwise/features/settings/presentation/settings_screen.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/test_database.dart';

Future<AppDatabase> _pumpSettings(WidgetTester tester) async {
  final db = openTestDatabase();
  final router = GoRouter(
    initialLocation: '/settings',
    routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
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
  return db;
}

Future<void> _closeDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
  await db.close();
}

void main() {
  group('smart insights settings flag', () {
    testWidgets('switch toggles the flag and persists', (tester) async {
      final db = await _pumpSettings(tester);
      try {
        final settings = AiSettings(db.settingsDao);
        final row = find.byKey(const Key('settingsInsightsV2Switch'));
        await tester.scrollUntilVisible(row, 200);
        await tester.pumpAndSettle();
        expect(row, findsOneWidget);
        expect(await settings.isInsightsV2Enabled(), isTrue);

        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(await settings.isInsightsV2Enabled(), isFalse);

        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(await settings.isInsightsV2Enabled(), isTrue);
      } finally {
        await _closeDatabase(tester, db);
      }
    });

    testWidgets('subtitle states the offline guarantee', (tester) async {
      final db = await _pumpSettings(tester);
      try {
        final row = find.byKey(const Key('settingsInsightsV2Switch'));
        await tester.scrollUntilVisible(row, 200);
        await tester.pumpAndSettle();
        expect(find.textContaining('Fully offline'), findsOneWidget);
      } finally {
        await _closeDatabase(tester, db);
      }
    });
  });
}
