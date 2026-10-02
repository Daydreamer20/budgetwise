import 'package:budgetwise/core/theme/app_spacing.dart';
import 'package:budgetwise/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme', () {
    test('light() builds a light color scheme from the seed', () {
      final theme = AppTheme.light();

      expect(theme.colorScheme.brightness, Brightness.light);
    });

    test('dark() builds a dark color scheme from the seed', () {
      final theme = AppTheme.dark();

      expect(theme.colorScheme.brightness, Brightness.dark);
    });

    test('light() honors a provided dynamic color scheme', () {
      final dynamicScheme = ColorScheme.fromSeed(seedColor: Colors.purple);

      final theme = AppTheme.light(dynamicScheme);

      expect(theme.colorScheme, dynamicScheme);
    });

    test('dark() honors a provided dynamic color scheme', () {
      final dynamicScheme = ColorScheme.fromSeed(
        seedColor: Colors.purple,
        brightness: Brightness.dark,
      );

      final theme = AppTheme.dark(dynamicScheme);

      expect(theme.colorScheme, dynamicScheme);
    });

    test('light() uses a custom seed color when provided', () {
      final theme = AppTheme.light(null, const Color(0xFF1565C0));

      expect(
        theme.colorScheme,
        ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
      );
    });

    test('dark() uses a custom seed color when provided', () {
      final theme = AppTheme.dark(null, const Color(0xFFC62828));

      expect(
        theme.colorScheme,
        ColorScheme.fromSeed(
          seedColor: const Color(0xFFC62828),
          brightness: Brightness.dark,
        ),
      );
    });

    test('dynamic scheme wins over the seed color when both are given', () {
      final dynamicScheme = ColorScheme.fromSeed(seedColor: Colors.purple);

      final theme = AppTheme.light(dynamicScheme, const Color(0xFF1565C0));

      expect(theme.colorScheme, dynamicScheme);
    });

    testWidgets('pumps a themed app without errors', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const Scaffold(body: Text('BudgetWise')),
        ),
      );

      expect(find.text('BudgetWise'), findsOneWidget);
    });
  });

  group('AppSpacing', () {
    test('tokens follow a 4pt grid and increase in size', () {
      const values = [
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xxl,
      ];

      for (final value in values) {
        expect(value % 4, 0, reason: 'spacing $value breaks the 4pt grid');
      }
      for (var i = 1; i < values.length; i++) {
        expect(values[i], greaterThan(values[i - 1]));
      }
    });
  });
}
