import 'package:budgetwise/core/widgets/skeleton_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SkeletonBox', () {
    testWidgets('renders a shimmer box and advances the animation', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SkeletonBox(width: 120, height: 16)),
        ),
      );
      expect(find.byType(SkeletonBox), findsOneWidget);
      // The repeating animation must not throw across frames.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(SkeletonBox), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('composite skeletons', () {
    testWidgets('DashboardSkeleton renders card and rows', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: DashboardSkeleton())),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(DashboardSkeleton), findsOneWidget);
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BudgetsListSkeleton renders rows', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: BudgetsListSkeleton())),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(BudgetsListSkeleton), findsOneWidget);
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ChartSkeleton renders title and chart shapes', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ChartSkeleton())),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ChartSkeleton), findsOneWidget);
      expect(find.byType(SkeletonBox), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
