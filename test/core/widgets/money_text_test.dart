import 'package:budgetwise/core/money/number_format_override.dart';
import 'package:budgetwise/core/widgets/money_text.dart';
import 'package:budgetwise/features/security/data/privacy_providers.dart';
import 'package:budgetwise/features/settings/data/app_settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoneyText', () {
    testWidgets('renders the formatted amount when privacy is off', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(minorUnits: 123456, currencyCode: 'USD'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'$1,234.56'), findsOneWidget);
    });

    testWidgets('renders the mask when privacy is on', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(true)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(minorUnits: 123456, currencyCode: 'USD'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('•••'), findsOneWidget);
      expect(find.text(r'$1,234.56'), findsNothing);
    });

    testWidgets('signed=false renders the absolute value', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(
                minorUnits: -5000,
                currencyCode: 'USD',
                signed: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'$50.00'), findsOneWidget);
    });

    testWidgets('signed=true keeps the negative sign', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(minorUnits: -5000, currencyCode: 'USD'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'-$50.00'), findsOneWidget);
    });

    testWidgets('compact renders the compact form', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(
                minorUnits: 1234567,
                currencyCode: 'USD',
                compact: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('12.3K'), findsOneWidget);
    });

    testWidgets('applies the number-format override from settings', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(false)),
            numberFormatOptionProvider.overrideWith(
              (ref) => Stream.value(NumberFormatOption.europeanStyle),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(minorUnits: 123456, currencyCode: 'USD'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'$1.234,56'), findsOneWidget);
    });

    testWidgets('followLocale keeps the locale separators', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privacyModeProvider.overrideWith((ref) => Stream.value(false)),
            numberFormatOptionProvider.overrideWith(
              (ref) => Stream.value(NumberFormatOption.followLocale),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MoneyText(minorUnits: 123456, currencyCode: 'USD'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'$1,234.56'), findsOneWidget);
    });
  });
}
