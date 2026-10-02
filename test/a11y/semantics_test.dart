import 'package:budgetwise/core/database/database_providers.dart';
import 'package:budgetwise/features/settings/presentation/appearance_screen.dart';
import 'package:budgetwise/features/transactions/presentation/amount_keypad.dart';
import 'package:budgetwise/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/database/test_database.dart';

void main() {
  group('interactive-element semantics', () {
    testWidgets('keypad icon keys expose tooltip labels', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AmountKeypadWidget(
              onDigit: (_) {},
              onBackspace: () {},
              onClear: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The two icon-only keys announce their purpose; digit keys
      // announce their own text and need no tooltip.
      expect(find.byTooltip('Backspace'), findsOneWidget);
      expect(find.byTooltip('Clear'), findsOneWidget);
      expect(
        tester.getSemantics(find.byTooltip('Backspace')).label,
        'Backspace',
      );
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('keypad digit keys remain tappable with text labels', (
      tester,
    ) async {
      var tapped = -1;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AmountKeypadWidget(
              onDigit: (d) => tapped = d,
              onBackspace: () {},
              onClear: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('keypad-digit-7')));
      expect(tapped, 7);
    });

    testWidgets('appearance seed swatches expose labels', (tester) async {
      final db = openTestDatabase();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: AppearanceScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // All 12 swatches are labeled tap targets.
        expect(find.byTooltip('App color 1'), findsOneWidget);
        expect(find.byTooltip('App color 12'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });

    testWidgets('color-blind-safe toggle row is labeled', (tester) async {
      final db = openTestDatabase();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: AppearanceScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Color-blind-safe charts'), findsOneWidget);
        expect(find.byKey(const Key('colorBlindChartsSwitch')), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await db.close();
      }
    });
  });
}
