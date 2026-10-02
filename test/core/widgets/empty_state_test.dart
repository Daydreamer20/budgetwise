import 'package:budgetwise/core/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EmptyState', () {
    testWidgets('renders icon, title, and body', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyState(
              icon: Icons.savings_outlined,
              title: 'No goals yet',
              body: 'Create your first savings goal.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.savings_outlined), findsOneWidget);
      expect(find.text('No goals yet'), findsOneWidget);
      expect(find.text('Create your first savings goal.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('CTA button fires onAction', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyState(
              icon: Icons.savings_outlined,
              title: 'No goals yet',
              body: 'Create your first savings goal.',
              actionLabel: 'New goal',
              actionKey: const Key('cta'),
              onAction: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cta')));
      expect(tapped, isTrue);
    });

    testWidgets('no CTA without actionLabel and onAction', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyState(
              icon: Icons.archive_outlined,
              title: 'No archived goals',
              body: 'Archived goals appear here.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FilledButton), findsNothing);
    });
  });
}
